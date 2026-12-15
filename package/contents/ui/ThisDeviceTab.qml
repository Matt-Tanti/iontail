pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// This device: its name, its addresses, and the settings that change how it
// takes part in the tailnet. All of it scrolls.
PlasmaComponents3.ScrollView {
    id: thisDevice

    required property Tailscale tailscale

    readonly property var device: tailscale.status?.self ?? null
    readonly property var prefs: tailscale.prefs
    // Fixed, so that the switches are made once and only follow the settings.
    // `tailscale` names the setting as `tailscale debug prefs` reports it.
    readonly property var settings: [
        {key: "acceptDns", flag: "accept-dns", tailscale: "CorpDNS",
         text: i18nc("@option:check", "Use Tailscale DNS"), subtitle: i18nc("@info", "MagicDNS names and tailnet DNS settings")},
        {key: "acceptRoutes", flag: "accept-routes", tailscale: "RouteAll",
         text: i18nc("@option:check", "Use subnet routes"), subtitle: i18nc("@info", "Reach networks other devices advertise")},
        {key: "advertiseExitNode", flag: "advertise-exit-node", tailscale: "AdvertiseRoutes",
         text: i18nc("@option:check", "Run as exit node"), subtitle: i18nc("@info", "Offer this device’s internet connection")},
        {key: "ssh", flag: "ssh", tailscale: "RunSSH",
         text: i18nc("@option:check", "Tailscale SSH server"), subtitle: i18nc("@info", "Allow SSH access by tailnet policy")},
        {key: "shieldsUp", flag: "shields-up", tailscale: "ShieldsUp",
         text: i18nc("@option:check", "Block incoming connections"), subtitle: i18nc("@info", "Shields up")},
        {key: "autoUpdate", flag: "auto-update", tailscale: "AutoUpdate",
         text: i18nc("@option:check", "Update Tailscale automatically"), subtitle: i18nc("@info", "Install new versions as they come out")},
        {key: "webClient", flag: "webclient", tailscale: "RunWebClient",
         text: i18nc("@option:check", "Web interface"), subtitle: i18nc("@info", "Manage this device from a browser on port 5252")},
    ]
    property bool renaming: false
    // What Tailscale accepts as a name: one DNS label.
    readonly property bool nameValid: /^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/.test(nameField.text.trim())

    function startRenaming() {
        nameField.text = device?.name ?? "";
        renaming = true;
        nameField.forceActiveFocus();
        nameField.selectAll();
    }

    // Leaving the editor, by any way, gives focus back to the Rename… button: a
    // hidden field that kept it would still take typing, Enter and Escape.
    function stopRenaming() {
        renaming = false;
        renameButton.forceActiveFocus();
    }

    function saveName() {
        const name = nameField.text.trim();
        if (renaming && nameValid && name !== device?.name && !tailscale.busy) {
            tailscale.rename(name);
            stopRenaming();
        }
    }

    // Everything fits the width, so it only ever scrolls down.
    PlasmaComponents3.ScrollBar.horizontal.policy: PlasmaComponents3.ScrollBar.AlwaysOff
    contentWidth: availableWidth
    onVisibleChanged: {
        if (!visible && renaming) {
            stopRenaming();
        }
    }

    ColumnLayout {
        width: thisDevice.availableWidth
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.largeSpacing
            visible: !thisDevice.renaming

            TitleSubtitle {
                Layout.fillWidth: true
                caption: i18nc("@label", "Machine name")
                title: thisDevice.device?.name ?? ""
                titleBold: true
            }
            PlasmaComponents3.Button {
                id: renameButton
                text: i18nc("@action:button", "Rename…")
                enabled: !thisDevice.tailscale.busy
                onClicked: thisDevice.startRenaming()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            visible: thisDevice.renaming

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.TextField {
                    id: nameField
                    Layout.fillWidth: true
                    Accessible.name: i18nc("@label", "Machine name")
                    onAccepted: thisDevice.saveName()
                    Keys.onEscapePressed: event => {
                        if (thisDevice.renaming) {
                            thisDevice.stopRenaming();
                        } else {
                            event.accepted = false;
                        }
                    }
                }
                PlasmaComponents3.Button {
                    text: i18nc("@action:button", "Save")
                    enabled: thisDevice.renaming && thisDevice.nameValid && nameField.text.trim() !== thisDevice.device?.name
                        && !thisDevice.tailscale.busy
                    onClicked: thisDevice.saveName()
                }
                PlasmaComponents3.Button {
                    text: i18nc("@action:button", "Cancel")
                    onClicked: thisDevice.stopRenaming()
                }
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: thisDevice.nameValid || nameField.text.trim() === ""
                    ? i18nc("@info", "Sets the name this device gives Tailscale. A name set in the admin console takes precedence.")
                    : i18nc("@info", "Use only letters, digits and hyphens, up to 63, not starting or ending with a hyphen.")
                font: Kirigami.Theme.smallFont
                color: thisDevice.nameValid || nameField.text.trim() === "" ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.negativeTextColor
                wrapMode: Text.WordWrap
            }
        }

        DetailPanel {
            Layout.fillWidth: true

            AddressRows {
                ipv4: thisDevice.device?.ipv4 ?? ""
                ipv6: thisDevice.device?.ipv6 ?? ""
                dnsName: thisDevice.device?.dnsName ?? ""
            }
        }

        SectionHeader {
            Layout.fillWidth: true
            text: i18nc("@title:group", "Preferences")
            collapsible: false
        }

        Repeater {
            model: thisDevice.settings

            SwitchRow {
                required property var modelData
                readonly property bool isExitNode: modelData.key === "advertiseExitNode"
                // Tailscale refuses to offer an exit node while using one.
                readonly property bool usingExitNode: isExitNode && thisDevice.tailscale.exitNodeChoice.id !== ""
                // Offered, but not usable by others until an admin approves it.
                readonly property bool awaitingApproval: isExitNode && on && !(thisDevice.device?.exitNodeOption ?? false)

                Layout.fillWidth: true
                // A setting this version of Tailscale doesn't have.
                visible: thisDevice.prefs?.known.includes(modelData.tailscale) ?? true
                text: modelData.text
                subtitle: usingExitNode ? i18nc("@info", "Stop using an exit node first")
                    : awaitingApproval ? i18nc("@info", "Waiting for approval in the admin console")
                    : modelData.subtitle
                on: thisDevice.prefs?.[modelData.key] ?? false
                busy: thisDevice.tailscale.busy || thisDevice.prefs === null || (usingExitNode && !on)
                onToggled: thisDevice.tailscale.setPref(modelData.flag, checked)
            }
        }
    }
}
