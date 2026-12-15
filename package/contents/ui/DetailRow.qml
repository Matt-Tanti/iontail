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

    Layout.fillWidth: true
    Layout.minimumHeight: copyButton.implicitHeight
    visible: value !== ""
    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents3.Label {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 6
        text: detail.label
        color: Kirigami.Theme.disabledTextColor
        elide: Text.ElideRight
    }
    PlasmaComponents3.Label {
        Layout.fillWidth: true
        text: detail.value
        textFormat: Text.PlainText
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
    }
    CopyButton {
        id: copyButton
        visible: detail.copyText !== ""
        value: detail.value
        text: detail.copyText
    }
}
