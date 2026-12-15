pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import "status.js" as Status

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
    readonly property var account: tailscale.currentAccount
    // Logging out takes this device off the tailnet, so it is asked first.
    property bool confirmingLogOut: false
    // Shown: on the current tab, in a popup that is open. A popup that closes
    // only hides its window, which leaves the tab `visible`.
    readonly property bool shown: visible && (Window.window?.visible ?? false)

    // A question left open would greet the next visit, or ask about another account.
    // Edits left open would greet the next visit too.
    onShownChanged: {
        confirmingLogOut = false;
        nameEditor.stop();
        routesEditor.stop();
    }
    onAccountChanged: confirmingLogOut = false
    // Advertised subnet routes not yet approved by an admin.
    readonly property var unapprovedRoutes: (prefs?.advertisedRoutes ?? []).filter(route => !(device?.allowedIps ?? []).includes(route))
    readonly property string awaitingApprovalText: i18nc("@info", "Waiting for approval in the admin console")
    readonly property string forwardingOffText: i18nc("@info", "IP forwarding is off, so other devices can’t route through this one")

    // Everything fits the width, so it only ever scrolls down.
    PlasmaComponents3.ScrollBar.horizontal.policy: PlasmaComponents3.ScrollBar.AlwaysOff
    contentWidth: availableWidth
    onVisibleChanged: {
        if (visible) {
            tailscale.readAccounts();
        }
    }

    ColumnLayout {
        width: thisDevice.availableWidth
        spacing: Kirigami.Units.smallSpacing

        // Inside the column: a second child of the ScrollView would unsize it.
        Clock {
            id: clock
            running: thisDevice.shown
        }

        InlineEditor {
            id: nameEditor
            caption: i18nc("@label", "Machine name")
            value: thisDevice.device?.name ?? ""
            editText: i18nc("@action:button", "Rename…")
            hint: i18nc("@info", "Sets the name this device gives Tailscale. A name set in the admin console takes precedence.")
            // What Tailscale accepts as a name: one DNS label.
            problem: /^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/.test(nameEditor.text) ? ""
                : i18nc("@info", "Use only letters, digits and hyphens, up to 63, not starting or ending with a hyphen.")
            busy: thisDevice.tailscale.busy
            onSaved: text => thisDevice.tailscale.rename(text, error => nameEditor.finish(error))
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
            visible: thisDevice.account !== null
            text: i18nc("@title:group", "Account")
            collapsible: false
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            visible: thisDevice.account !== null
            spacing: Kirigami.Units.largeSpacing

            Monogram {
                name: thisDevice.account?.name ?? ""
            }
            TitleSubtitle {
                Layout.fillWidth: true
                title: thisDevice.account?.label ?? ""
                subtitle: keyExpiry.sentence

                KeyExpiryText {
                    id: keyExpiry
                    keyExpiry: thisDevice.device?.keyExpiry?.getTime() ?? 0
                    expired: thisDevice.device?.expired ?? false
                    now: clock.now
                }
            }
            PlasmaComponents3.Button {
                id: switchButton
                text: i18nc("@action:button switch account", "Switch")
                icon.name: "system-switch-user"
                enabled: !thisDevice.tailscale.busy
                onClicked: accountMenu.openRelative()
            }
            PlasmaComponents3.Button {
                text: i18nc("@action:button", "Log out")
                icon.name: "system-log-out"
                enabled: !thisDevice.tailscale.busy
                onClicked: thisDevice.confirmingLogOut = true
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: thisDevice.confirmingLogOut
            type: Kirigami.MessageType.Warning
            text: i18nc("@info", "Log out of %1? This device leaves the tailnet, and its key stops working, until you log in again.",
                        thisDevice.account?.label ?? "")
            // A screen reader would otherwise hear nothing after Log out.
            onVisibleChanged: {
                if (visible) {
                    Accessible.announce(text);
                }
            }
            actions: [
                Kirigami.Action {
                    text: i18nc("@action:button", "Log out")
                    icon.name: "system-log-out"
                    enabled: !thisDevice.tailscale.busy
                    onTriggered: {
                        thisDevice.confirmingLogOut = false;
                        thisDevice.tailscale.logOut();
                    }
                },
                Kirigami.Action {
                    text: i18nc("@action:button", "Cancel")
                    onTriggered: thisDevice.confirmingLogOut = false
                }
            ]
        }

        // The other accounts, then a way to add one.
        PlasmaExtras.Menu {
            id: accountMenu
            visualParent: switchButton
            placement: PlasmaExtras.Menu.BottomPosedRightAlignedPopup

            PlasmaExtras.MenuItem {
                id: accountSeparator
                separator: true
                visible: thisDevice.tailscale.accounts.length > 1
            }
            PlasmaExtras.MenuItem {
                text: i18nc("@action:inmenu", "Add another account…")
                icon: "list-add-user"
                onClicked: thisDevice.tailscale.addAccount()
            }
        }

        // Built from the IDs, which change only when the accounts do.
        Instantiator {
            model: {
                const ids = thisDevice.tailscale.accounts.filter(other => !other.selected).map(other => other.id).join(" ");
                return ids === "" ? [] : ids.split(" ");
            }
            delegate: PlasmaExtras.MenuItem {
                required property string modelData
                text: thisDevice.tailscale.accounts.find(other => other.id === modelData)?.label ?? ""
                icon: "user-identity"
                onClicked: thisDevice.tailscale.switchAccount(modelData)
            }
            onObjectAdded: (index, object) => accountMenu.addMenuItem(object, accountSeparator)
            onObjectRemoved: (index, object) => accountMenu.removeMenuItem(object)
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
                    : isExitNode && on && thisDevice.tailscale.forwardingOff ? thisDevice.forwardingOffText
                    : awaitingApproval ? thisDevice.awaitingApprovalText
                    : modelData.subtitle
                on: thisDevice.prefs?.[modelData.key] ?? false
                busy: thisDevice.tailscale.busy || thisDevice.prefs === null || (usingExitNode && !on)
                onToggled: thisDevice.tailscale.setPref(modelData.flag, checked)
            }
        }

        InlineEditor {
            id: routesEditor
            caption: i18nc("@label", "Advertised subnet routes")
            value: (thisDevice.prefs?.advertisedRoutes ?? []).join(", ")
            shownValue: value !== "" ? value : i18nc("@info no subnet routes", "None")
            editText: i18nc("@action:button", "Edit…")
            hint: i18nc("@info", "Networks this device lets the tailnet reach, such as 192.168.1.0/24, separated by commas. Leave empty for none.")
            problem: {
                const parsed = Status.parseRoutes(routesEditor.text);
                if (parsed.invalid.length > 0) {
                    return i18ncp("@info %2 lists what isn't a route", "Not a route: %2", "Not routes: %2",
                                  parsed.invalid.length, parsed.invalid.join(", "));
                }
                return parsed.defaultRoute ? i18nc("@info", "To route all traffic, turn on Run as exit node instead.") : "";
            }
            busy: thisDevice.tailscale.busy || thisDevice.prefs === null
            readonly property bool forwardingOff: value !== "" && thisDevice.tailscale.forwardingOff
            note: forwardingOff ? thisDevice.forwardingOffText
                : thisDevice.unapprovedRoutes.length > 0
                    ? i18nc("@info status: routes", "%1: %2", thisDevice.awaitingApprovalText, thisDevice.unapprovedRoutes.join(", "))
                    : ""
            noteIsWarning: forwardingOff
            onSaved: text => thisDevice.tailscale.setAdvertisedRoutes(Status.parseRoutes(text).routes, error => routesEditor.finish(error))
        }
    }
}
