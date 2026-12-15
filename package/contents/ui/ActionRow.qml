import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A name with a line under it, an optional icon before them, and the buttons
// given as children after them: the shape of the tiles, of an editable value
// and of a tool.
RowLayout {
    id: row

    property string iconName
    property string caption
    property string title
    property string subtitle
    property color titleColor: Kirigami.Theme.textColor
    property bool titleBold: true
    // For a title that may be long and must be read whole, such as a list.
    property bool wrapTitle: false
    // For a subtitle that is an address.
    property bool monospace: false
    // For a title that is a code or an ID.
    property bool titleMonospace: false
    // For a subtitle that is a sentence, read whole.
    property bool wrapSubtitle: false
    // For a subtitle that reports what just happened: screen readers say it.
    property bool announcesSubtitle: false

    Layout.fillWidth: true
    Layout.leftMargin: Kirigami.Units.smallSpacing
    spacing: Kirigami.Units.largeSpacing

    onSubtitleChanged: {
        if (announcesSubtitle && subtitle !== "" && visible && (Window.window?.visible ?? false)) {
            Accessible.announce(subtitle);
        }
    }

    Kirigami.Icon {
        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
        visible: row.iconName !== ""
        source: row.iconName
        color: Kirigami.Theme.highlightColor
    }
    TitleSubtitle {
        Layout.fillWidth: true
        caption: row.caption
        title: row.title
        subtitle: row.subtitle
        titleColor: row.titleColor
        titleBold: row.titleBold
        wrapTitle: row.wrapTitle
        monospace: row.monospace
        titleMonospace: row.titleMonospace
        wrapSubtitle: row.wrapSubtitle
    }
}
