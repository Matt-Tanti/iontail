import QtQuick
import QtQuick.Layouts

// One of this device's Tailscale settings, as a switch. It hides itself when
// this version of Tailscale doesn't have the setting.
SwitchRow {
    required property Tailscale tailscale
    // The setting's name in `tailscale.prefs`, as a `tailscale set` flag, and as
    // `tailscale debug prefs` reports it.
    required property string pref
    required property string flag
    required property string reportedAs

    Layout.fillWidth: true
    visible: tailscale.prefs?.known.includes(reportedAs) ?? true
    on: tailscale.prefs?.[pref] ?? false
    busy: tailscale.busy || tailscale.prefs === null
    onToggled: tailscale.setPref(flag, checked)
}
