import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// One of the status tiles under the header: a caption, a value, and the
// buttons given as its children.
Panel {
    id: tile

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

        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true

            PlasmaComponents3.Label {
                text: tile.caption
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: tile.title
                color: tile.titleColor
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: tile.subtitle
                font.family: tile.monospace ? Kirigami.Theme.fixedWidthFont.family : Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
            }
        }
    }
}
