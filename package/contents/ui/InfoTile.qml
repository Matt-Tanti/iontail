import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// One of the status tiles under the header: a caption, a value and one action.
Rectangle {
    id: tile

    property string caption
    property string title
    property string subtitle
    property color titleColor: Kirigami.Theme.textColor
    property string actionIcon
    property string actionText
    property bool actionVisible: true

    signal actionTriggered()

    implicitHeight: row.implicitHeight + Kirigami.Units.smallSpacing * 2
    radius: Kirigami.Units.cornerRadius
    color: "transparent"
    border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.2)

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
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
            }
        }

        PlasmaComponents3.ToolButton {
            id: actionButton
            visible: tile.actionVisible
            icon.name: tile.actionIcon
            text: tile.actionText
            display: QQC2.AbstractButton.IconOnly
            onClicked: tile.actionTriggered()

            PlasmaComponents3.ToolTip {
                text: actionButton.text
            }
        }
    }
}
