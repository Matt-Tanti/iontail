pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras
import "status.js" as Status

// Every other device in the tailnet, searchable, in Online and Offline sections.
// One device at a time shows its details.
ColumnLayout {
    id: devices

    required property Tailscale tailscale
    required property DeviceActions deviceActions
    property string expandedId: ""
    // The device whose details should scroll into view once laid out.
    property string scrollToId: ""

    readonly property var allPeers: tailscale.status?.peers ?? []
    readonly property string query: searchField.text.trim()
    readonly property var peers: allPeers.filter(peer => Status.matches(peer, query))
    readonly property var online: peers.filter(peer => peer.online)
    readonly property var offline: peers.filter(peer => !peer.online)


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

    // For the "last seen" times, only while the list is shown.
    Clock {
        id: clock
        running: devices.visible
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
            now: clock.now
            actionReport: devices.deviceActions.actions[peerId]?.report ?? ""
            actionWorking: devices.deviceActions.actions[peerId]?.working ?? false
            actionFailed: devices.deviceActions.actions[peerId]?.failed ?? false
            onPingRequested: devices.deviceActions.ping(peerId, address)
            onSendFilesRequested: devices.deviceActions.chooseFiles(peerId, host, name, taildropTarget)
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
