import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A name with a smaller, grey line under it, as rows and tiles show them, and
// optionally a small grey caption over it.
ColumnLayout {
    id: lines

    property string caption
    property string title
    property string subtitle
    property color titleColor: Kirigami.Theme.textColor
    property bool titleBold: false
    // For a title that may be long and must be read whole, such as a list.
    property bool wrapTitle: false
    // For a subtitle that is an address.
    property bool monospace: false
    // For a title that is a code or an ID.
    property bool titleMonospace: false
    // For a subtitle that is a sentence, read whole.
    property bool wrapSubtitle: false

    spacing: 0

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        visible: text !== ""
        text: lines.caption
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        elide: Text.ElideRight
    }
    PlasmaComponents3.Label {
        Layout.fillWidth: true
        text: lines.title
        color: lines.titleColor
        font.weight: lines.titleBold ? Font.DemiBold : Font.Normal
        font.family: lines.titleMonospace ? Kirigami.Theme.fixedWidthFont.family : Kirigami.Theme.defaultFont.family
        elide: lines.wrapTitle ? Text.ElideNone : Text.ElideRight
        wrapMode: lines.wrapTitle ? Text.Wrap : Text.NoWrap
    }
    PlasmaComponents3.Label {
        Layout.fillWidth: true
        visible: text !== ""
        text: lines.subtitle
        font.family: lines.monospace ? Kirigami.Theme.fixedWidthFont.family : Kirigami.Theme.smallFont.family
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        color: Kirigami.Theme.disabledTextColor
        elide: lines.wrapSubtitle ? Text.ElideNone : Text.ElideRight
        wrapMode: lines.wrapSubtitle ? Text.Wrap : Text.NoWrap
    }
}
