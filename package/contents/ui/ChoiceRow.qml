import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// One of several exclusive choices, such as an exit node: a radio mark, a name,
// a line under it and an optional badge. `checked` shows what is chosen now; a
// click only asks for the choice, which shows once Tailscale has made it.
PlasmaComponents3.ItemDelegate {
    id: choice

    property string subtitle
    property string badge

    checkable: false
    Accessible.role: Accessible.RadioButton
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.description: [subtitle, badge].filter(part => part !== "")
        .join(i18nc("@info:tooltip separator between parts of a description", ", "))

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        PlasmaComponents3.RadioIndicator {
            control: choice
        }
        TitleSubtitle {
            Layout.fillWidth: true
            title: choice.text
            subtitle: choice.subtitle
        }
        Badge {
            visible: choice.badge !== ""
            text: choice.badge
        }
    }
}
