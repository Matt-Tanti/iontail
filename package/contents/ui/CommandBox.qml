import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A command that fixes something from a terminal, with a button that copies it.
Panel {
    id: box

    required property string command

    implicitWidth: row.implicitWidth + Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing
    implicitHeight: row.implicitHeight + Kirigami.Units.smallSpacing * 2

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        anchors.leftMargin: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: box.command
            textFormat: Text.PlainText
            font.family: Kirigami.Theme.fixedWidthFont.family
            wrapMode: Text.WrapAnywhere
        }
        CopyButton {
            value: box.command
            text: i18nc("@action:button", "Copy command")
            display: QQC2.AbstractButton.TextBesideIcon
        }
    }
}
