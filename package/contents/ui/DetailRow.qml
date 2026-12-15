import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// One fact about a device: a grey label, its value, and, given `copyText`, a
// button that copies the value. It hides itself when there is no value.
RowLayout {
    id: detail

    required property string label
    required property string value
    // The copy button's name, such as "Copy IPv4 address"; none when empty.
    property string copyText: ""
    property color valueColor: Kirigami.Theme.textColor
    // The value at the row's end, on one line, as a summary shows it.
    property bool trailing: false

    Layout.fillWidth: true
    Layout.minimumHeight: trailing ? 0 : copyButton.implicitHeight
    visible: value !== ""
    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents3.Label {
        Layout.preferredWidth: detail.trailing ? -1 : Kirigami.Units.gridUnit * 6
        text: detail.label
        color: Kirigami.Theme.disabledTextColor
        elide: Text.ElideRight
    }
    PlasmaComponents3.Label {
        Layout.fillWidth: true
        text: detail.value
        textFormat: Text.PlainText
        color: detail.valueColor
        horizontalAlignment: detail.trailing ? Text.AlignRight : Text.AlignLeft
        elide: detail.trailing ? Text.ElideRight : Text.ElideNone
        wrapMode: detail.trailing ? Text.NoWrap : Text.WrapAtWordBoundaryOrAnywhere
    }
    CopyButton {
        id: copyButton
        visible: detail.copyText !== ""
        value: detail.value
        text: detail.copyText
    }
}
