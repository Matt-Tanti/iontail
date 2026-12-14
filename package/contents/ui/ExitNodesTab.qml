pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// Where internet traffic leaves the tailnet: the exit node in use, whether the
// local network stays reachable meanwhile, and the choice of exit node. All of
// it scrolls, so a small widget still shows every choice.
SectionedList {
    id: exitNodes

    required property Tailscale tailscale

    readonly property var exitNode: tailscale.exitNode
    readonly property bool automatic: tailscale.prefs?.automaticExitNode ?? false
    readonly property var options: tailscale.status?.exitNodeOptions ?? []

    // The model holds plain values, so a row can't outlive the node it shows.
    function toRow(node) {
        return {
            nodeId: node?.id ?? "",
            name: node?.name ?? "",
            address: node ? (node.ipv4 || node.ipv6) : "",
            online: node?.online ?? false,
            active: node?.active ?? false,
            direct: node?.direct ?? false,
            peerRelay: node?.peerRelay ?? false,
            relay: node?.relay ?? "",
            place: node?.place ?? "",
        };
    }

    onVisibleChanged: {
        if (visible) {
            tailscale.readSuggestion();
        }
    }

    sections: [
        {id: "exit-own", rows: options.map(toRow),
         title: i18nc("@title:group section name · number of exit nodes", "%1 · %2", i18nc("@title:group", "Your tailnet"), options.length)},
    ]
    blankRow: toRow(null)

    header: ColumnLayout {
        width: parent?.width ?? 0
        spacing: Kirigami.Units.smallSpacing

        InfoTile {
            Layout.fillWidth: true
            visible: exitNodes.exitNode !== null
            iconName: "globe-symbolic"
            title: i18nc("@info", "Traffic goes through %1", exitNodes.exitNode?.name ?? "")
            subtitle: current.line

            PlasmaComponents3.Button {
                text: i18nc("@action:button", "Stop using")
                enabled: !exitNodes.tailscale.busy
                onClicked: exitNodes.tailscale.stopExitNode()
            }

            ConnectionText {
                id: current
                online: exitNodes.exitNode?.online ?? false
                active: exitNodes.exitNode?.active ?? false
                direct: exitNodes.exitNode?.direct ?? false
                peerRelay: exitNodes.exitNode?.peerRelay ?? false
                relay: exitNodes.exitNode?.relay ?? ""
                place: exitNodes.exitNode?.place ?? ""
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: exitNodes.tailscale.exitNodeBlocked
            type: Kirigami.MessageType.Warning
            text: i18nc("@info", "No exit node is available to pick, so Tailscale blocks internet traffic. Choose an exit node, or None.")
        }

        SwitchRow {
            Layout.fillWidth: true
            text: i18nc("@option:check", "Allow local network access")
            subtitle: i18nc("@info", "Printers and devices on your LAN stay reachable")
            on: exitNodes.tailscale.prefs?.allowLanAccess ?? false
            busy: exitNodes.tailscale.busy || exitNodes.tailscale.prefs === null
            onToggled: exitNodes.tailscale.setAllowLanAccess(checked)
        }

        ChoiceRow {
            readonly property bool canPick: exitNodes.tailscale.suggestedExitNodeId !== ""

            Layout.fillWidth: true
            text: i18nc("@option:radio", "Automatic")
            subtitle: {
                if (exitNodes.automatic && exitNodes.exitNode) {
                    return i18nc("@info", "Tailscale picks the best exit node · now %1", exitNodes.exitNode.name);
                }
                return checked || canPick ? i18nc("@info", "Tailscale picks the best exit node")
                                          : i18nc("@info", "No exit node is available to pick");
            }
            checked: exitNodes.automatic
            // With nothing to pick, Tailscale would block internet traffic instead.
            enabled: !exitNodes.tailscale.busy && (checked || canPick)
            onClicked: {
                if (!checked) {
                    exitNodes.tailscale.useAutomaticExitNode();
                }
            }
        }

        ChoiceRow {
            Layout.fillWidth: true
            text: i18nc("@option:radio no exit node", "None")
            subtitle: i18nc("@info", "Use your own internet connection")
            checked: !exitNodes.automatic && exitNodes.exitNode === null
            enabled: !exitNodes.tailscale.busy
            onClicked: {
                if (!checked) {
                    exitNodes.tailscale.stopExitNode();
                }
            }
        }
    }

    delegate: ChoiceRow {
        id: option

        required property string nodeId
        required property string name
        required property string address
        required property bool online
        required property bool active
        required property bool direct
        required property bool peerRelay
        required property string relay
        required property string place

        // A collapsed section keeps one empty row so that its header stays.
        visible: nodeId !== ""
        height: nodeId !== "" ? implicitHeight : 0
        width: ListView.view.width
        text: name
        subtitle: path.line
        badge: nodeId !== "" && nodeId === exitNodes.tailscale.suggestedExitNodeId ? i18nc("@info the exit node Tailscale suggests", "Suggested") : ""
        checked: !exitNodes.automatic && nodeId === exitNodes.exitNode?.id
        // An offline exit node would block all internet traffic.
        enabled: !exitNodes.tailscale.busy && (online || checked)
        onClicked: {
            if (!checked) {
                exitNodes.tailscale.useExitNode(address);
            }
        }

        ConnectionText {
            id: path
            online: option.online
            active: option.active
            direct: option.direct
            peerRelay: option.peerRelay
            relay: option.relay
            place: option.place
        }
    }
}
