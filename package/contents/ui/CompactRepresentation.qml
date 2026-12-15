import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

// The panel and tray icon, and on the desktop, given the room, the design's
// small card. Middle-click turns Tailscale on or off, unless the settings say
// not to.
MouseArea {
    id: compact

    required property PlasmoidItem plasmoidItem
    required property Tailscale tailscale
    property bool wasExpanded: false
    readonly property bool showsSummary: Plasmoid.formFactor === PlasmaCore.Types.Planar
        && width >= Kirigami.Units.gridUnit * 11 && height >= summary.implicitHeight

    // A middle click the settings don't take is left to the panel.
    acceptedButtons: Plasmoid.configuration.middleClickToggles ? Qt.LeftButton | Qt.MiddleButton : Qt.LeftButton
    hoverEnabled: true

    onPressed: mouse => {
        if (mouse.button === Qt.LeftButton) {
            wasExpanded = plasmoidItem.expanded;
        }
    }
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
            if (tailscale.canToggle && Plasmoid.configuration.middleClickToggles) {
                tailscale.setRunning(!tailscale.running);
            }
        } else {
            plasmoidItem.expanded = !wasExpanded;
        }
    }

    StateIcon {
        anchors.fill: parent
        visible: !compact.showsSummary
        tailscale: compact.tailscale
        onColor: Kirigami.Theme.textColor
        active: compact.containsMouse
    }

    // Orange when something needs attention, blue while an exit node is in use,
    // if the settings say so.
    StatusDot {
        visible: !compact.showsSummary
            && (compact.tailscale.needsAttention || (compact.tailscale.exitNode !== null && Plasmoid.configuration.exitNodeDot))
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Math.round(Math.min(parent.width, parent.height) * 0.4)
        height: width
        color: compact.tailscale.needsAttention ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor
        border.width: 1
        border.color: Kirigami.Theme.backgroundColor
    }

    DesktopSummary {
        id: summary
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: compact.showsSummary
        tailscale: compact.tailscale
    }
}
