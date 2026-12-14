pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras

// Every other device in the tailnet, in Online and Offline sections that
// collapse and remember it. One device at a time shows its details.
PlasmaComponents3.ScrollView {
    id: devices

    required property Tailscale tailscale
    property string expandedId: ""
    // The device whose details should scroll into view once laid out.
    property string scrollToId: ""

    readonly property var peers: tailscale.status?.peers ?? []
    readonly property var sections: [
        {id: "online", title: i18nc("@title:group", "Online"), peers: peers.filter(peer => peer.online)},
        {id: "offline", title: i18nc("@title:group", "Offline"), peers: peers.filter(peer => !peer.online)},
    ].filter(section => section.peers.length > 0)
    readonly property var collapsed: Array.from(Plasmoid.configuration.collapsedSections)
    readonly property var rows: {
        const rows = [];
        for (const section of sections) {
            if (collapsed.includes(section.id)) {
                rows.push(toRow(section.id, null));
            } else {
                section.peers.forEach(peer => rows.push(toRow(section.id, peer)));
            }
        }
        return rows;
    }

    // Advanced only while the list is shown, for the "last seen" times.
    property real now: Date.now()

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
            exitNodeOption: peer?.exitNodeOption ?? false,
            exitNodeInUse: peer !== null && peer.id === tailscale.exitNode?.id,
        };
    }

    // Updates rows in place, so the list keeps its scroll position.
    function sync() {
        if (!rows.some(row => row.peerId === expandedId)) {
            expandedId = "";
        }
        rows.forEach((row, index) => index < rowModel.count ? rowModel.set(index, row) : rowModel.append(row));
        if (rowModel.count > rows.length) {
            rowModel.remove(rows.length, rowModel.count - rows.length);
        }
    }

    onRowsChanged: sync()
    Component.onCompleted: sync()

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
        section.delegate: Rectangle {
            id: header

            required property string section
            readonly property var info: devices.sections.find(group => group.id === section)
            readonly property bool collapsed: devices.collapsed.includes(section)

            width: list.width
            height: headerButton.implicitHeight
            // Opaque only while it stays at the top, so rows scroll under it.
            color: y <= list.contentY ? Kirigami.Theme.backgroundColor : "transparent"

            PlasmaComponents3.ItemDelegate {
                id: headerButton
                anchors.fill: parent
                icon.name: !header.collapsed ? "arrow-down" : (headerButton.mirrored ? "arrow-left" : "arrow-right")
                text: header.info ? i18nc("@title:group section name · number of devices", "%1 · %2", header.info.title, header.info.peers.length) : ""
                font.weight: Font.DemiBold
                Accessible.role: Accessible.Button
                Accessible.description: header.collapsed ? i18nc("@info:tooltip", "Collapsed") : i18nc("@info:tooltip", "Expanded")
                onClicked: devices.toggleSection(header.section)
            }
        }

        delegate: DeviceDelegate {
            id: deviceRow
            width: list.width
            now: devices.now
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
                }
            }
        }

        PlasmaExtras.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: list.count === 0
            iconName: "network-workgroup"
            text: i18n("No other devices in this tailnet")
        }
    }
}
