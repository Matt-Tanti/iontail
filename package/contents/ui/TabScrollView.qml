import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A tab's scrolling area, with room after the end once it scrolls.
PlasmaComponents3.ScrollView {
    id: view

    readonly property Flickable flickable: contentItem as Flickable

    // A margin rather than a spacer: it doesn't change the content's height,
    // which decides whether there is a scrollbar. Held in a property, as a
    // second child would stop the ScrollView sizing its content.
    readonly property Binding margin: Binding {
        target: view.flickable
        property: "bottomMargin"
        value: view.flickable && view.flickable.contentHeight > view.flickable.height ? Kirigami.Units.largeSpacing * 2 : 0
    }
}
