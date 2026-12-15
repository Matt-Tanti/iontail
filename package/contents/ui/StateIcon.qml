import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

// Iontail's icon in the colour of Tailscale's state: `onColor` while it runs,
// grey while it's off, and, where nothing else shows it, orange when something
// needs attention.
Kirigami.Icon {
    required property Tailscale tailscale
    property color onColor: Kirigami.Theme.highlightColor
    property bool showsAttention: false

    source: Plasmoid.icon
    isMask: true
    color: showsAttention && tailscale.needsAttention ? Kirigami.Theme.neutralTextColor
        : tailscale.running ? onColor : Kirigami.Theme.disabledTextColor
}
