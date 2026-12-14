import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

// The panel and tray icon. Middle-click turns Tailscale on or off.
MouseArea {
    id: compact

    required property PlasmoidItem plasmoidItem
    required property Tailscale tailscale
    property bool wasExpanded: false

    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    hoverEnabled: true

    onPressed: mouse => {
        if (mouse.button === Qt.LeftButton) {
            wasExpanded = plasmoidItem.expanded;
        }
    }
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
            if (tailscale.canToggle) {
                tailscale.setRunning(!tailscale.running);
            }
        } else {
            plasmoidItem.expanded = !wasExpanded;
        }
    }

    Kirigami.Icon {
        anchors.fill: parent
        source: Plasmoid.icon
        isMask: true
        color: compact.tailscale.running ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
        active: compact.containsMouse
    }

    // Orange when something needs attention, blue while an exit node is in use.
    Rectangle {
        visible: compact.tailscale.needsAttention || compact.tailscale.exitNode !== null
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Math.round(Math.min(parent.width, parent.height) * 0.4)
        height: width
        radius: width / 2
        color: compact.tailscale.needsAttention ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor
        border.width: 1
        border.color: Kirigami.Theme.backgroundColor
    }
}
