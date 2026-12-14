import QtQuick
import org.kde.kirigami as Kirigami

// The arrow that says whether a group is open: down when it is, toward the end
// of the line when it isn't.
Kirigami.Icon {
    property bool expanded: false
    // Whether the control it belongs to runs right to left.
    property bool mirrored: false
    // For the control's Accessible.description.
    readonly property string stateText: expanded ? i18nc("@info:tooltip", "Expanded") : i18nc("@info:tooltip", "Collapsed")

    implicitWidth: Kirigami.Units.iconSizes.small
    implicitHeight: Kirigami.Units.iconSizes.small
    source: expanded ? "arrow-down" : (mirrored ? "arrow-left" : "arrow-right")
    color: Kirigami.Theme.disabledTextColor
}
