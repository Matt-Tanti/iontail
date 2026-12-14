import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A small pill-shaped label, such as "Exit node". Filled when it marks the
// one in use, so that it doesn't rely on colour alone.
PlasmaComponents3.Label {
    id: badge

    property bool filled: false

    visible: text !== ""
    font: Kirigami.Theme.smallFont
    color: filled ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor
    leftPadding: Kirigami.Units.smallSpacing * 2
    rightPadding: Kirigami.Units.smallSpacing * 2
    topPadding: 1
    bottomPadding: 1
    background: Rectangle {
        radius: height / 2
        color: badge.filled ? Kirigami.Theme.highlightColor : "transparent"
        border.color: badge.filled ? Kirigami.Theme.highlightColor : badge.color
    }
}
