import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A tile: an optional icon, a caption, a value and a line under it, and the
// buttons given as its children.
Panel {
    id: tile

    property string iconName
    property string caption
    property string title
    property string subtitle
    property color titleColor: Kirigami.Theme.textColor
    // For a subtitle that is an address.
    property bool monospace: false
    default property alias buttons: row.data

    implicitHeight: row.implicitHeight + Kirigami.Units.smallSpacing * 2

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        anchors.leftMargin: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Icon {
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            visible: tile.iconName !== ""
            source: tile.iconName
            color: Kirigami.Theme.highlightColor
        }
        TitleSubtitle {
            Layout.fillWidth: true
            caption: tile.caption
            title: tile.title
            subtitle: tile.subtitle
            titleColor: tile.titleColor
            titleBold: true
            monospace: tile.monospace
        }
    }
}
