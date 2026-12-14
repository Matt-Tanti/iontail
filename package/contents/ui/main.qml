pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQuickControlsAddons

PlasmoidItem {
    id: root

    readonly property Tailscale tailscale: Tailscale {}

    function copy(text) {
        clipboard.content = text;
    }

    KQuickControlsAddons.Clipboard {
        id: clipboard
    }

    Plasmoid.icon: Qt.resolvedUrl("../icons/iontail.svg")
    Plasmoid.status: tailscale.needsAttention ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus

    toolTipMainText: tailscale.stateText
    toolTipSubText: {
        const lines = [];
        if (tailscale.exitNode !== null) {
            lines.push(i18n("Exit node: %1", tailscale.exitNode.name));
        }
        if (tailscale.selfIp !== "") {
            lines.push(i18n("This device: %1", tailscale.selfIp));
        }
        if (tailscale.canToggle) {
            lines.push(tailscale.running ? i18n("Middle-click to turn off") : i18n("Middle-click to turn on"));
        }
        return lines.join("\n");
    }

    switchWidth: Kirigami.Units.gridUnit * 14
    switchHeight: Kirigami.Units.gridUnit * 8

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
        tailscale: root.tailscale
    }

    fullRepresentation: FullRepresentation {
        plasmoidItem: root
        tailscale: root.tailscale
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: root.tailscale.running ? i18n("Turn Tailscale off") : i18n("Turn Tailscale on")
            icon.name: "system-shutdown"
            visible: root.tailscale.canToggle
            onTriggered: root.tailscale.setRunning(!root.tailscale.running)
        },
        PlasmaCore.Action {
            text: i18n("Copy this device’s IP")
            icon.name: "edit-copy"
            visible: root.tailscale.selfIp !== ""
            onTriggered: root.copy(root.tailscale.selfIp)
        },
        PlasmaCore.Action {
            isSeparator: true
        },
        PlasmaCore.Action {
            text: i18n("Admin console")
            icon.name: "internet-services"
            onTriggered: Qt.openUrlExternally(root.tailscale.adminConsole)
        }
    ]
}
