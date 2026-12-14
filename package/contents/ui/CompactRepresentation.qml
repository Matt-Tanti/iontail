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
}
