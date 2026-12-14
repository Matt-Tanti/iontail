import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQuickControlsAddons

// Copies `value` and confirms it with a green checkmark for a moment. The
// confirmation is on the button itself: Plasma's style ties shown tooltips to hover.
IconButton {
    id: button

    required property string value
    property bool copied: false

    icon.name: copied ? "checkmark" : "edit-copy"
    icon.color: copied ? Kirigami.Theme.positiveTextColor : "transparent"
    toolTipText: copied ? i18nc("@info:tooltip", "Copied") : text
    onClicked: {
        clipboard.content = value;
        copied = true;
        reset.restart();
    }

    KQuickControlsAddons.Clipboard {
        id: clipboard
    }

    Timer {
        id: reset
        interval: Kirigami.Units.humanMoment
        onTriggered: button.copied = false
    }
}
