pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras

// This device: whose it is, its name and addresses, how it uses the network, and
// Tailscale itself. What it offers other devices is in the Sharing tab.
TabScrollView {
    id: thisDevice

    required property Tailscale tailscale

    readonly property var status: tailscale.status
    readonly property var device: status?.self ?? null
    readonly property var prefs: tailscale.prefs
    readonly property var check: tailscale.netcheck
    readonly property var account: tailscale.currentAccount
    // Logging out takes this device off the tailnet, so it is asked first.
    property bool confirmingLogOut: false

    property string bugReportId: ""
    property string bugReportError: ""
    property bool makingBugReport: false
    // The web interface, at this device's tailnet address, if it has one here.
    readonly property string webInterface: {
        if (!(prefs?.webClient ?? false) || !(status?.tun ?? true) || !device) {
            return "";
        }
        return device.ipv4 ? `http://${device.ipv4}:5252` : device.ipv6 ? `http://[${device.ipv6}]:5252` : "";
    }

    // Questions and edits left open would greet the next visit. A bug report ID
    // marks a moment: an old one would point at the wrong one.
    onShownChanged: {
        confirmingLogOut = false;
        nameEditor.stop();
        bugReportId = "";
        bugReportError = "";
        if (shown) {
            tailscale.readLock();
            tailscale.readUpdatability();
        }
    }
    onAccountChanged: confirmingLogOut = false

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
        AgoText {
            id: checkedAgo
            kind: "checked"
            time: thisDevice.tailscale.netcheckTime
            now: clock.now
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
            text: i18nc("@title:group", "Device")
            collapsible: false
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
            text: i18nc("@title:group", "Network")
            collapsible: false
        }

        PrefSwitchRow {
            tailscale: thisDevice.tailscale
            pref: "acceptDns"
            flag: "accept-dns"
            reportedAs: "CorpDNS"
            text: i18nc("@option:check", "Use Tailscale DNS")
            subtitle: i18nc("@info", "MagicDNS names and tailnet DNS settings")
        }
        PrefSwitchRow {
            tailscale: thisDevice.tailscale
            pref: "acceptRoutes"
            flag: "accept-routes"
            reportedAs: "RouteAll"
            text: i18nc("@option:check", "Use subnet routes")
            subtitle: i18nc("@info", "Reach networks other devices advertise")
        }

        ActionRow {
            title: i18nc("@label", "Network check")
            titleBold: false
            wrapSubtitle: true
            subtitle: thisDevice.tailscale.checkingNetwork ? i18nc("@info", "Checking…")
                : thisDevice.tailscale.netcheckTime === 0 ? i18nc("@info", "How this network lets Tailscale through")
                : thisDevice.check === null ? thisDevice.tailscale.netcheckError || i18nc("@info", "The check failed")
                : checkedAgo.text

            PlasmaComponents3.Button {
                text: thisDevice.tailscale.netcheckTime === 0 ? i18nc("@action:button", "Check") : i18nc("@action:button", "Run again")
                icon.name: "view-refresh"
                enabled: !thisDevice.tailscale.checkingNetwork
                onClicked: thisDevice.tailscale.checkNetwork()
            }
        }

        DetailPanel {
            Layout.fillWidth: true
            visible: thisDevice.check !== null

            DetailRow {
                label: i18nc("@label", "UDP")
                value: thisDevice.check?.udp ? i18nc("@info UDP", "Works") : i18nc("@info UDP", "Blocked, so traffic goes through relays")
            }
            DetailRow {
                label: i18nc("@label network address translation", "NAT")
                value: {
                    const hard = thisDevice.check?.hardNat ?? null;
                    return hard === null ? i18nc("@info NAT", "Unknown")
                        : hard ? i18nc("@info NAT", "Hard, so direct connections are less likely") : i18nc("@info NAT", "Easy");
                }
            }
            DetailRow {
                label: i18nc("@label", "IPv6")
                value: thisDevice.check?.ipv6 ? i18nc("@info IPv6", "Available") : i18nc("@info IPv6", "Not available")
            }
            DetailRow {
                label: i18nc("@label", "Nearest relay")
                value: {
                    const region = thisDevice.check?.relayRegion ?? "";
                    if (region === "") {
                        return "";
                    }
                    const name = thisDevice.tailscale.relayNames[region] ?? region;
                    return thisDevice.check.relayLatency > 0
                        ? i18nc("@info relay · round trip", "%1 · %2 ms", name, thisDevice.check.relayLatency) : name;
                }
            }
        }

        SectionHeader {
            Layout.fillWidth: true
            text: i18nc("@title:group", "Tailscale")
            collapsible: false
        }

        ActionRow {
            readonly property string latest: thisDevice.status?.latestVersion ?? ""

            caption: i18nc("@label", "Version")
            title: thisDevice.status?.version ?? ""
            wrapSubtitle: true
            subtitle: thisDevice.tailscale.updating ? i18nc("@info", "Updating…")
                : thisDevice.status?.urgentUpdate ? i18nc("@info %1 is a version", "%1 fixes a security problem", latest)
                : latest !== "" && !thisDevice.tailscale.canUpdateItself ? i18nc("@info %1 is a version", "%1 is out: update it with your system’s updates", latest)
                : ""

            PlasmaComponents3.Button {
                visible: parent.latest !== "" && thisDevice.tailscale.canUpdateItself
                text: i18nc("@action:button %1 is a version", "Update to %1…", parent.latest)
                icon.name: "update-none"
                enabled: !thisDevice.tailscale.busy
                onClicked: thisDevice.tailscale.update()
            }
        }

        PrefSwitchRow {
            tailscale: thisDevice.tailscale
            pref: "autoUpdate"
            flag: "auto-update"
            reportedAs: "AutoUpdate"
            text: i18nc("@option:check", "Update automatically")
            subtitle: i18nc("@info", "Install new versions as they come out")
        }
        PrefSwitchRow {
            tailscale: thisDevice.tailscale
            pref: "webClient"
            flag: "webclient"
            reportedAs: "RunWebClient"
            text: i18nc("@option:check", "Tailscale’s web interface")
            subtitle: i18nc("@info", "Manage this device from a browser on another device")
            actions: PlasmaComponents3.Button {
                visible: thisDevice.webInterface !== ""
                text: i18nc("@action:button", "Open")
                icon.name: "internet-services"
                onClicked: Qt.openUrlExternally(thisDevice.webInterface)
            }
        }

        ActionRow {
            visible: thisDevice.tailscale.lockEnabled !== null
            title: i18nc("@label", "Tailnet lock")
            titleBold: false

            PlasmaComponents3.Label {
                text: thisDevice.tailscale.lockEnabled ? i18nc("@info", "On") : i18nc("@info", "Off")
                color: Kirigami.Theme.disabledTextColor
            }
        }

        ActionRow {
            caption: thisDevice.bugReportId !== "" ? i18nc("@label", "Bug report") : ""
            title: thisDevice.bugReportId !== "" ? thisDevice.bugReportId : i18nc("@label", "Bug report")
            titleBold: false
            titleMonospace: thisDevice.bugReportId !== ""
            wrapSubtitle: true
            wrapTitle: true
            subtitle: thisDevice.bugReportError !== "" ? thisDevice.bugReportError
                : i18nc("@info", "An ID for Tailscale’s support. It marks this moment in the logs this device sends Tailscale, so make one just after a problem.")

            CopyButton {
                visible: thisDevice.bugReportId !== ""
                value: thisDevice.bugReportId
                text: i18nc("@action:button", "Copy bug report ID")
            }
            PlasmaComponents3.Button {
                text: thisDevice.makingBugReport ? i18nc("@action:button", "Making…")
                    : thisDevice.bugReportId !== "" ? i18nc("@action:button", "Make another") : i18nc("@action:button", "Make ID")
                icon.name: "tools-report-bug"
                enabled: !thisDevice.makingBugReport
                onClicked: {
                    thisDevice.makingBugReport = true;
                    thisDevice.tailscale.bugReport(report => {
                        thisDevice.makingBugReport = false;
                        thisDevice.bugReportId = report.id;
                        thisDevice.bugReportError = report.error;
                    });
                }
            }
        }
    }
}
