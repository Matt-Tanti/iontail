import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

// The panel and tray icon.
MouseArea {
    id: compact

    required property PlasmoidItem plasmoidItem
    required property Tailscale tailscale
    property bool wasExpanded: false

    hoverEnabled: true

    onPressed: wasExpanded = plasmoidItem.expanded
    onClicked: plasmoidItem.expanded = !wasExpanded

    Kirigami.Icon {
        anchors.fill: parent
        source: Plasmoid.icon
        isMask: true
        color: compact.tailscale.running ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
        active: compact.containsMouse
    }

    // Blue while an exit node is in use.
    Rectangle {
        visible: compact.tailscale.exitNode !== null
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Math.round(Math.min(parent.width, parent.height) * 0.4)
        height: width
        radius: width / 2
        color: Kirigami.Theme.highlightColor
        border.width: 1
        border.color: Kirigami.Theme.backgroundColor
    }
}
