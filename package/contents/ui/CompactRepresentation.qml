import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

// The panel and tray icon, and on the desktop, given the room, a small card.
// Middle-click turns Tailscale on or off, unless the settings say not to.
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

    // Red or orange with a "!" when something wants a look; else, while
    // connected, green, or blue while an exit node is in use if the settings say so.
    StatusDot {
        id: dot

        readonly property bool marked: compact.tailscale.attention !== ""
        readonly property real iconSize: Math.min(parent.width, parent.height)

        visible: !compact.showsSummary && (marked || compact.tailscale.connected)
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        // Larger with a "!", which needs 11 px to show on small panels, and odd
        // so the "!" has a middle column.
        width: marked ? Math.max(Math.round(iconSize * 0.5), 10) | 1 : Math.round(iconSize * 0.4)
        height: width
        color: marked ? compact.tailscale.attentionColor
            : compact.tailscale.exitNode !== null && Plasmoid.configuration.exitNodeDot ? Kirigami.Theme.highlightColor
            : Kirigami.Theme.positiveTextColor
        border.width: 1
        border.color: Kirigami.Theme.backgroundColor

        // The "!", so a problem differs from the all-clear dot by shape too. Drawn
        // on whole pixels, which keeps it sharp where a font's "!" would blur; odd
        // lengths in an odd dot centre it exactly.
        Column {
            id: mark

            function odd(x) {
                return Math.max(1, 2 * Math.round((x - 1) / 2) + 1);
            }

            readonly property int stroke: odd(dot.width / 8)

            anchors.centerIn: parent
            visible: dot.marked
            spacing: odd(stroke / 2)

            Rectangle {
                width: mark.stroke
                height: mark.odd(dot.height * 0.6 - mark.stroke - mark.spacing)
                color: "white"
            }
            Rectangle {
                width: mark.stroke
                height: mark.stroke
                color: "white"
            }
        }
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
