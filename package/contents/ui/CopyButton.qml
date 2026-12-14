import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQuickControlsAddons
import org.kde.plasma.components as PlasmaComponents3

// Copies `value` and confirms it with a checkmark for a moment. The confirmation
// is on the button itself: Plasma's style ties shown tooltips to hover.
PlasmaComponents3.ToolButton {
    id: button

    required property string value
    property bool copied: false

    icon.name: copied ? "checkmark" : "edit-copy"
    display: QQC2.AbstractButton.IconOnly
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

    PlasmaComponents3.ToolTip {
        text: button.copied ? i18nc("@info:tooltip", "Copied") : button.text
    }
}
