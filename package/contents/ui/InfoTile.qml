import QtQuick
import org.kde.kirigami as Kirigami

// A tile: an ActionRow in the design's darker box, with the buttons given as
// its children.
Panel {
    id: tile

    property alias iconName: row.iconName
    property alias caption: row.caption
    property alias title: row.title
    property alias subtitle: row.subtitle
    property alias titleColor: row.titleColor
    property alias monospace: row.monospace
    default property alias buttons: row.data

    implicitHeight: row.implicitHeight + Kirigami.Units.smallSpacing * 2

    ActionRow {
        id: row
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        anchors.leftMargin: Kirigami.Units.largeSpacing
    }
}
