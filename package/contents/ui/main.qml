pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property Tailscale tailscale: Tailscale {}

    Plasmoid.icon: Qt.resolvedUrl("../icons/iontail.svg")

    toolTipMainText: tailscale.stateText

    switchWidth: Kirigami.Units.gridUnit * 14
    switchHeight: Kirigami.Units.gridUnit * 8

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
        tailscale: root.tailscale
    }

    fullRepresentation: FullRepresentation {
        tailscale: root.tailscale
    }
}
