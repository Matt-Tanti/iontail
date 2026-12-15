import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A tab's scrolling area, with room after the end once it scrolls.
PlasmaComponents3.ScrollView {
    id: view

    readonly property Flickable flickable: contentItem as Flickable
    // On the current tab, in a popup that is open. A popup that closes only
    // hides its window, which leaves the tab `visible`.
    readonly property bool shown: visible && (Window.window?.visible ?? false)

    // Everything fits the width, so it only ever scrolls down.
    PlasmaComponents3.ScrollBar.horizontal.policy: PlasmaComponents3.ScrollBar.AlwaysOff

    // A margin rather than a spacer: it doesn't change the content's height,
    // which decides whether there is a scrollbar. Held in a property, as a
    // second child would stop the ScrollView sizing its content.
    readonly property Binding margin: Binding {
        target: view.flickable
        property: "bottomMargin"
        value: view.flickable && view.flickable.contentHeight > view.flickable.height ? Kirigami.Units.largeSpacing * 2 : 0
    }
}
