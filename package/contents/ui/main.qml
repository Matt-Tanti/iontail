pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid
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

    toolTipMainText: tailscale.stateText
    toolTipSubText: {
        const lines = [];
        if (tailscale.exitNode !== null) {
            lines.push(i18n("Exit node: %1", tailscale.exitNode.name));
        }
        if (tailscale.selfIp !== "") {
            lines.push(i18n("This device: %1", tailscale.selfIp));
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
}
