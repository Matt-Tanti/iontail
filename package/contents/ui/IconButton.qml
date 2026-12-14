import QtQuick
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3

// A button that shows only its icon. Its text is the tooltip and what screen
// readers say.
PlasmaComponents3.ToolButton {
    id: button

    // What the tooltip shows; the text, unless the button has news to give.
    property string toolTipText: text

    display: QQC2.AbstractButton.IconOnly

    PlasmaComponents3.ToolTip {
        text: button.toolTipText
    }
}
