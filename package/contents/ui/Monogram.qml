import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A circle with the first letter of a name, standing for an account; a person
// icon when there is no name.
Rectangle {
    id: monogram

    property string name
    // Whole characters, so that an emoji isn't cut in half.
    readonly property string letter: (Array.from(name.trim())[0] ?? "").toUpperCase()

    implicitWidth: Kirigami.Units.iconSizes.medium
    implicitHeight: implicitWidth
    radius: width / 2
    color: Kirigami.Theme.highlightColor
    Accessible.ignored: true

    PlasmaComponents3.Label {
        anchors.centerIn: parent
        visible: monogram.letter !== ""
        text: monogram.letter
        color: Kirigami.Theme.highlightedTextColor
        font.weight: Font.DemiBold
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: Kirigami.Units.iconSizes.small
        height: width
        visible: monogram.letter === ""
        source: "user-identity"
        color: Kirigami.Theme.highlightedTextColor
    }
}
