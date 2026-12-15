import QtQuick
import org.kde.plasma.components as PlasmaComponents3

// A setting that is on or off: its name and a line under it, with a switch at
// the end; the whole row toggles it. The switch follows Tailscale, but keeps
// showing a change while Tailscale makes it.
PlasmaComponents3.SwitchDelegate {
    id: row

    property string subtitle
    // What Tailscale says now.
    property bool on: false
    // While a change is being made, or can't be.
    property bool busy: false

    enabled: !busy
    // Reachable with Tab, without taking focus from a search field on a click.
    focusPolicy: Qt.TabFocus
    Accessible.description: subtitle

    // Leaves room for the switch, as the default content does.
    contentItem: Item {
        implicitWidth: lines.implicitWidth + row.indicator.width + row.spacing
        implicitHeight: lines.implicitHeight

        TitleSubtitle {
            id: lines
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: row.mirrored ? row.indicator.width + row.spacing : 0
            anchors.rightMargin: row.mirrored ? 0 : row.indicator.width + row.spacing
            anchors.verticalCenter: parent.verticalCenter
            title: row.text
            subtitle: row.subtitle
        }
    }

    Binding {
        target: row
        property: "checked"
        value: row.on
        when: !row.busy
        restoreMode: Binding.RestoreNone
    }
}
