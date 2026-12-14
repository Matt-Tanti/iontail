pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// Choices under a heading that opens to show them, such as a country's cities:
// the heading has a short code, a name and a line under it.
ColumnLayout {
    id: group

    property string code
    property string title
    property string subtitle
    property bool expanded: false
    // [{key, title, subtitle, checked, enabled, current}]: `current` when choosing
    // it again would change nothing.
    property var choices: []

    signal toggled()
    signal chosen(string key)

    spacing: 0

    PlasmaComponents3.ItemDelegate {
        id: heading

        Layout.fillWidth: true
        text: group.title
        Accessible.role: Accessible.Button
        Accessible.description: [group.subtitle, arrow.stateText]
            .filter(part => part !== "").join(i18nc("@info:tooltip separator between parts of a description", ", "))
        onClicked: group.toggled()

        contentItem: RowLayout {
            spacing: Kirigami.Units.largeSpacing

            Badge {
                text: group.code
            }
            TitleSubtitle {
                Layout.fillWidth: true
                title: group.title
                subtitle: group.subtitle
            }
            ExpandArrow {
                id: arrow
                expanded: group.expanded
                mirrored: heading.mirrored
            }
        }
    }

    // By count, so that rows update in place, keeping focus and a click under way,
    // and are rebuilt only when the number of choices changes.
    Repeater {
        model: group.expanded ? group.choices.length : 0

        ChoiceRow {
            required property int index
            readonly property var choice: group.choices[index] ?? {}

            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.gridUnit * 2
            text: choice.title ?? ""
            subtitle: choice.subtitle ?? ""
            checked: choice.checked ?? false
            enabled: choice.enabled ?? false
            onClicked: {
                if (!(choice.current ?? true)) {
                    group.chosen(choice.key);
                }
            }
        }
    }
}
