import QtQuick
import org.kde.plasma.components as PlasmaComponents3

// Turns Tailscale on or off. It follows Tailscale, but keeps showing the
// request while it runs.
PlasmaComponents3.Switch {
    id: runningSwitch

    required property Tailscale tailscale

    enabled: tailscale.canToggle
    Accessible.name: i18n("Tailscale")
    onToggled: tailscale.setRunning(checked)

    Binding {
        target: runningSwitch
        property: "checked"
        value: runningSwitch.tailscale.running
        when: !runningSwitch.tailscale.busy
        restoreMode: Binding.RestoreNone
    }

    PlasmaComponents3.ToolTip {
        text: runningSwitch.checked ? i18n("Turn Tailscale off") : i18n("Turn Tailscale on")
    }
}
