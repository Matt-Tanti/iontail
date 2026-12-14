pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import "status.js" as Status

// Every other device in the tailnet, searchable, in Online and Offline sections
// that collapse and remember it. One device at a time shows its details.
ColumnLayout {
    id: devices

    required property Tailscale tailscale
    property string expandedId: ""
    // The device whose details should scroll into view once laid out.
    property string scrollToId: ""

    readonly property string query: searchField.text.trim()
    readonly property bool searching: query !== ""
    readonly property var peers: (tailscale.status?.peers ?? []).filter(peer => Status.matches(peer, query))
    readonly property var sections: [
        {id: "online", title: i18nc("@title:group", "Online"), peers: peers.filter(peer => peer.online)},
        {id: "offline", title: i18nc("@title:group", "Offline"), peers: peers.filter(peer => !peer.online)},
    ].filter(section => section.peers.length > 0)
    readonly property var collapsed: Array.from(Plasmoid.configuration.collapsedSections)
    readonly property var rows: {
        const rows = [];
        for (const section of sections) {
            // A search shows its matches in collapsed sections too.
            if (collapsed.includes(section.id) && !searching) {
                rows.push(toRow(section.id, null));
            } else {
                section.peers.forEach(peer => rows.push(toRow(section.id, peer)));
            }
        }
        return rows;
    }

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

    function toggleSection(id) {
        Plasmoid.configuration.collapsedSections = collapsed.includes(id)
            ? collapsed.filter(other => other !== id)
            : collapsed.concat(id);
        // Collapsing from the header stuck at the top would scroll that header out of view.
        Qt.callLater(() => {
            const first = rows.findIndex(row => row.section === id);
            const item = list.itemAtIndex(first);
            if (item && item.y < list.contentY) {
                list.positionViewAtIndex(first, ListView.Beginning);
            }
        });
    }

    // The model holds plain values, so a row can't outlive the peer it shows.
    function toRow(section, peer) {
        return {
            section: section,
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

    // Updates rows in place, so the list keeps its scroll position.
    function sync() {
        // Only once the device has gone: a search that hides it for a moment keeps it open.
        if (!(tailscale.status?.peers ?? []).some(peer => peer.id === expandedId)) {
            expandedId = "";
        }
        rows.forEach((row, index) => index < rowModel.count ? rowModel.set(index, row) : rowModel.append(row));
        if (rowModel.count > rows.length) {
            rowModel.remove(rows.length, rowModel.count - rows.length);
        }
    }

    onRowsChanged: sync()
    Component.onCompleted: sync()
    spacing: Kirigami.Units.smallSpacing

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

    PlasmaComponents3.ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true

        ListView {
            id: list

            model: ListModel {
                id: rowModel
            }

            // Inside the list: a second child would make the ScrollView wrap the list in a new, unsized one.
            Timer {
                interval: 60000
                repeat: true
                running: devices.visible
                triggeredOnStart: true
                onTriggered: devices.now = Date.now()
            }

            section.property: "section"
            section.labelPositioning: ViewSection.InlineLabels | ViewSection.CurrentLabelAtStart
            section.delegate: SectionHeader {
                id: header

                required property string section
                readonly property var info: devices.sections.find(group => group.id === section)

                width: list.width
                text: info ? i18nc("@title:group section name · number of devices", "%1 · %2", info.title, info.peers.length) : ""
                collapsed: devices.collapsed.includes(section) && !devices.searching
                stuck: y <= list.contentY
                // While searching, every section shows its matches. Ignoring the click, rather
                // than disabling the header, keeps the click from reaching the row underneath.
                onClicked: {
                    if (!devices.searching) {
                        devices.toggleSection(header.section);
                    }
                }
            }

            delegate: DeviceDelegate {
                id: deviceRow
                width: list.width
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
                // The details have their height only now, not when the row is clicked, and
                // the list measures its new length only on its next layout: force that first.
                onHeightChanged: {
                    if (peerId !== "" && peerId === devices.scrollToId) {
                        devices.scrollToId = "";
                        list.forceLayout();
                        list.positionViewAtIndex(deviceRow.index, ListView.Contain);
                        // Contain can leave the device's name under the section header stuck at the top.
                        const header = Kirigami.Units.gridUnit * 2;
                        if (deviceRow.y < list.contentY + header) {
                            list.contentY = Math.max(list.originY, deviceRow.y - header);
                        }
                    }
                }
            }

            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: list.count === 0
                iconName: devices.searching ? "edit-find" : "network-workgroup"
                text: devices.searching ? i18nc("@info", "No matching devices") : i18nc("@info", "No other devices in this tailnet")
            }
        }
    }
}
