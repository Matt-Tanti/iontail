import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A list section's header: its name in small grey capitals, with an arrow
// that collapses the section. Opaque while stuck to the top of its list, so
// that rows scroll under it.
Rectangle {
    id: header

    property string text
    property bool collapsed: false
    property bool stuck: false

    signal clicked()

    implicitHeight: button.implicitHeight
    color: stuck ? Kirigami.Theme.backgroundColor : "transparent"

    PlasmaComponents3.ItemDelegate {
        id: button

        anchors.fill: parent
        text: header.text
        Accessible.role: Accessible.Button
        Accessible.description: header.collapsed ? i18nc("@info:tooltip", "Collapsed") : i18nc("@info:tooltip", "Expanded")
        onClicked: header.clicked()

        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                source: !header.collapsed ? "arrow-down" : (button.mirrored ? "arrow-left" : "arrow-right")
                color: Kirigami.Theme.disabledTextColor
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: header.text
                color: Kirigami.Theme.disabledTextColor
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 0.5
                elide: Text.ElideRight
            }
        }
    }
}
