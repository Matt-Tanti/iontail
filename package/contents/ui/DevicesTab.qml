pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras
import "status.js" as Status

// Every other device in the tailnet, searchable, in Online and Offline sections.
// One device at a time shows its details.
ColumnLayout {
    id: devices

    required property Tailscale tailscale
    property string expandedId: ""
    // The device whose details should scroll into view once laid out.
    property string scrollToId: ""

    readonly property var allPeers: tailscale.status?.peers ?? []
    readonly property string query: searchField.text.trim()
    readonly property var peers: allPeers.filter(peer => Status.matches(peer, query))
    readonly property var online: peers.filter(peer => peer.online)
    readonly property var offline: peers.filter(peer => !peer.online)

    // Advanced only while the list is shown, for the "last seen" times.
    property real now: Date.now()

    // What the actions in a device's details last reported, by device: {working,
    // report, failed}. Kept here because the details are rebuilt whenever their
    // row moves, which would lose a result or allow a second send meanwhile.
    property var actions: ({})

    function setAction(id, working, report, failed) {
        actions = Object.assign({}, actions, {[id]: {working: working, report: report, failed: failed}});
    }

    function ping(id, address) {
        setAction(id, true, i18nc("@info", "Pinging…"), false);
        tailscale.ping(address, report => setAction(id, false, report || i18nc("@info", "No reply."), report === ""));
    }

    // Opens the file picker, or says why Taildrop won't take files to this device.
    // An unknown status (0) gets a try: Tailscale says what's wrong if anything is.
    function chooseFiles(id, host, name, taildropTarget) {
        const why = {
            4: i18nc("@info", "Taildrop is turned off for this tailnet."),
            5: i18nc("@info", "Files can be sent once the device is online."),
            7: i18nc("@info", "This device’s system can’t receive files."),
            9: i18nc("@info", "Taildrop only sends between devices of the same person, and not to or from tagged devices."),
        };
        if (taildropTarget !== 0 && taildropTarget !== 1) {
            setAction(id, false, why[taildropTarget] ?? i18nc("@info", "Taildrop can’t send files to this device right now."), true);
            return;
        }
        fileDialog.target = {id: id, host: host, name: name};
        fileDialog.open();
    }

    function sendFiles(id, host, urls) {
        const files = urls.map(url => url.toString());
        if (!files.every(url => url.startsWith("file:///"))) {
            setAction(id, false, i18nc("@info", "Only files on this computer can be sent."), true);
            return;
        }
        const paths = files.map(url => decodeURIComponent(url.slice("file://".length)));
        setAction(id, true, i18ncp("@info", "Sending %1 file…", "Sending %1 files…", paths.length), false);
        tailscale.sendFiles(paths, host,
            problem => setAction(id, false, problem || i18ncp("@info", "Sent %1 file.", "Sent %1 files.", paths.length), problem !== ""),
            () => sendFiles(id, host, urls));
    }

    // The model holds plain values, so a row can't outlive the peer it shows.
    function toRow(peer) {
        return {
            peerId: peer?.id ?? "",
            name: peer?.name ?? "",
            os: peer?.os ?? "",
            ipv4: peer?.ipv4 ?? "",
            ipv6: peer?.ipv6 ?? "",
            dnsName: peer?.dnsName ?? "",
            online: peer?.online ?? false,
            active: peer?.active ?? false,
            direct: peer?.direct ?? false,
            curAddr: peer?.curAddr ?? "",
            peerRelay: peer?.peerRelay ?? false,
            relay: peer?.relay ?? "",
            lastSeen: peer?.lastSeen?.getTime() ?? 0,
            tags: peer?.tags.join(", ") ?? "",
            owner: peer?.owner ?? "",
            keyExpiry: peer?.keyExpiry?.getTime() ?? 0,
            expired: peer?.expired ?? false,
            rxBytes: peer?.rxBytes ?? 0,
            txBytes: peer?.txBytes ?? 0,
            taildropTarget: peer?.taildropTarget ?? 0,
            exitNodeOption: peer?.exitNodeOption ?? false,
            exitNodeInUse: peer !== null && peer.id === tailscale.exitNode?.id,
        };
    }

    // Closes the details only once the device has gone: a search that hides it
    // for a moment keeps them open.
    onAllPeersChanged: {
        if (!allPeers.some(peer => peer.id === expandedId)) {
            expandedId = "";
        }
    }
    spacing: Kirigami.Units.smallSpacing

    Timer {
        interval: 60000
        repeat: true
        running: devices.visible
        triggeredOnStart: true
        onTriggered: devices.now = Date.now()
    }

    FileDialog {
        id: fileDialog

        // The device the files go to: {id, host, name}.
        property var target: ({})

        title: i18nc("@title:window", "Send Files to %1", target.name ?? "")
        fileMode: FileDialog.OpenFiles
        onAccepted: devices.sendFiles(target.id, target.host, selectedFiles)
    }

    PlasmaExtras.SearchField {
        id: searchField
        Layout.fillWidth: true
        placeholderText: i18nc("@info:placeholder", "Search name, IP, tag or owner")
        // The first Escape clears the search; the next one closes the popup as usual.
        Keys.onEscapePressed: event => {
            if (text !== "") {
                clear();
            } else {
                event.accepted = false;
            }
        }
    }

    SectionedList {
        id: list

        Layout.fillWidth: true
        Layout.fillHeight: true
        searching: devices.query !== ""
        sections: [
            {id: "online", rows: devices.online.map(devices.toRow),
             title: i18nc("@title:group section name · number of devices", "%1 · %2", i18nc("@title:group", "Online"), devices.online.length)},
            {id: "offline", rows: devices.offline.map(devices.toRow),
             title: i18nc("@title:group section name · number of devices", "%1 · %2", i18nc("@title:group", "Offline"), devices.offline.length)},
        ]
        blankRow: devices.toRow(null)
        placeholderIcon: searching ? "edit-find" : "network-workgroup"
        placeholderText: searching ? i18nc("@info", "No matching devices") : i18nc("@info", "No other devices in this tailnet")

        delegate: DeviceDelegate {
            id: deviceRow
            width: ListView.view.width
            now: devices.now
            actionReport: devices.actions[peerId]?.report ?? ""
            actionWorking: devices.actions[peerId]?.working ?? false
            actionFailed: devices.actions[peerId]?.failed ?? false
            onPingRequested: devices.ping(peerId, address)
            onSendFilesRequested: devices.chooseFiles(peerId, host, name, taildropTarget)
            expanded: peerId !== "" && peerId === devices.expandedId
            onToggled: {
                devices.expandedId = expanded ? "" : peerId;
                devices.scrollToId = devices.expandedId;
            }
            // The details have their height only now, not when the row is clicked.
            onHeightChanged: {
                if (peerId !== "" && peerId === devices.scrollToId) {
                    devices.scrollToId = "";
                    list.reveal(deviceRow, deviceRow.index);
                }
            }
        }
    }
}
