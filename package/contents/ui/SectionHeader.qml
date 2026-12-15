import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A section's header: its name in small grey capitals, with an arrow that
// collapses the section unless it can't be. Opaque while stuck to the top of
// its list, so that rows scroll under it.
Rectangle {
    id: header

    property string text
    property bool collapsed: false
    property bool collapsible: true
    property bool stuck: false

    signal clicked()

    implicitHeight: button.implicitHeight
    color: stuck ? Kirigami.Theme.backgroundColor : "transparent"

    PlasmaComponents3.ItemDelegate {
        id: button

        anchors.fill: parent
        text: header.text
        // Not disabled when it can't collapse: a disabled header would let a click
        // through to the row underneath, and dim its text. It just doesn't look or
        // act like a button.
        hoverEnabled: header.collapsible
        background.opacity: header.collapsible ? 1 : 0
        Accessible.role: header.collapsible ? Accessible.Button : Accessible.Heading
        Accessible.description: header.collapsible ? arrow.stateText : ""
        onClicked: {
            if (header.collapsible) {
                header.clicked();
            }
        }

        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            ExpandArrow {
                id: arrow
                visible: header.collapsible
                expanded: !header.collapsed
                mirrored: button.mirrored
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
