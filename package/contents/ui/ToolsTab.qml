pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// The tools: how this network lets Tailscale through, and Tailscale's own
// state on this device, with ways to update it and to ask its support for help.
PlasmaComponents3.ScrollView {
    id: tools

    required property Tailscale tailscale

    readonly property var status: tailscale.status
    readonly property var check: tailscale.netcheck
    // Shown: on the current tab, in a popup that is open.
    readonly property bool shown: visible && (Window.window?.visible ?? false)
    property string bugReportId: ""
    property string bugReportError: ""
    property bool makingBugReport: false
    // The web interface, at this device's tailnet address, if it has one here.
    readonly property string webInterface: {
        const self = status?.self;
        if (!(tailscale.prefs?.webClient ?? false) || !(status?.tun ?? true) || !self) {
            return "";
        }
        return self.ipv4 ? `http://${self.ipv4}:5252` : self.ipv6 ? `http://[${self.ipv6}]:5252` : "";
    }

    // The network check takes a few seconds, so it runs by itself only once.
    // A bug report ID marks a moment: an old one would point at the wrong one.
    onShownChanged: {
        if (shown) {
            tailscale.readLock();
            tailscale.readUpdatability();
            if (tailscale.netcheckTime === 0) {
                tailscale.checkNetwork();
            }
        } else {
            bugReportId = "";
            bugReportError = "";
        }
    }

    // Everything fits the width, so it only ever scrolls down.
    PlasmaComponents3.ScrollBar.horizontal.policy: PlasmaComponents3.ScrollBar.AlwaysOff
    contentWidth: availableWidth

    ColumnLayout {
        width: tools.availableWidth
        spacing: Kirigami.Units.smallSpacing

        // Inside the column: a second child of the ScrollView would unsize it.
        Clock {
            id: clock
            running: tools.shown
        }
        AgoText {
            id: checkedAgo
            kind: "checked"
            time: tools.tailscale.netcheckTime
            now: clock.now
        }

        SectionHeader {
            Layout.fillWidth: true
            text: i18nc("@title:group", "Network check")
            collapsible: false
        }

        ActionRow {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            titleBold: false
            title: tools.tailscale.checkingNetwork ? i18nc("@info", "Checking…")
                : tools.tailscale.netcheckTime === 0 ? i18nc("@info", "Not checked yet")
                : tools.check === null ? i18nc("@info", "The check failed")
                : checkedAgo.text
            wrapSubtitle: true
            subtitle: !tools.tailscale.checkingNetwork && tools.check === null ? tools.tailscale.netcheckError : ""

            PlasmaComponents3.Button {
                text: tools.tailscale.netcheckTime === 0 ? i18nc("@action:button", "Check") : i18nc("@action:button", "Run again")
                icon.name: "view-refresh"
                enabled: !tools.tailscale.checkingNetwork
                onClicked: tools.tailscale.checkNetwork()
            }
        }

        DetailPanel {
            Layout.fillWidth: true
            visible: tools.check !== null

            DetailRow {
                label: i18nc("@label", "UDP")
                value: tools.check?.udp ? i18nc("@info UDP", "Works") : i18nc("@info UDP", "Blocked, so traffic goes through relays")
            }
            DetailRow {
                label: i18nc("@label network address translation", "NAT")
                value: {
                    const hard = tools.check?.hardNat ?? null;
                    return hard === null ? i18nc("@info NAT", "Unknown")
                        : hard ? i18nc("@info NAT", "Hard, so direct connections are less likely") : i18nc("@info NAT", "Easy");
                }
            }
            DetailRow {
                label: i18nc("@label", "IPv6")
                value: tools.check?.ipv6 ? i18nc("@info IPv6", "Available") : i18nc("@info IPv6", "Not available")
            }
            DetailRow {
                label: i18nc("@label", "Nearest relay")
                value: {
                    const region = tools.check?.relayRegion ?? "";
                    if (region === "") {
                        return "";
                    }
                    const name = tools.tailscale.relayNames[region] ?? region;
                    return tools.check.relayLatency > 0
                        ? i18nc("@info relay · round trip", "%1 · %2 ms", name, tools.check.relayLatency) : name;
                }
            }
        }

        SectionHeader {
            Layout.fillWidth: true
            text: i18nc("@title:group", "Status")
            collapsible: false
        }

        ActionRow {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            readonly property string latest: tools.status?.latestVersion ?? ""

            caption: i18nc("@label", "Version")
            title: tools.status?.version ?? ""
            wrapSubtitle: true
            subtitle: tools.tailscale.updating ? i18nc("@info", "Updating…")
                : tools.status?.urgentUpdate ? i18nc("@info %1 is a version", "%1 fixes a security problem", latest)
                : latest !== "" && !tools.tailscale.canUpdateItself ? i18nc("@info %1 is a version", "%1 is out: update it with your system’s updates", latest)
                : ""

            PlasmaComponents3.Button {
                visible: parent.latest !== "" && tools.tailscale.canUpdateItself
                text: i18nc("@action:button %1 is a version", "Update to %1…", parent.latest)
                icon.name: "update-none"
                enabled: !tools.tailscale.busy
                onClicked: tools.tailscale.update()
            }
        }

        DetailPanel {
            Layout.fillWidth: true

            DetailRow {
                label: i18nc("@label", "Health")
                value: {
                    const count = tools.status?.health.length ?? 0;
                    return count === 0 ? i18nc("@info", "No warnings") : i18ncp("@info", "%1 warning, shown above", "%1 warnings, shown above", count);
                }
            }
            DetailRow {
                label: i18nc("@label", "Tailnet lock")
                value: tools.tailscale.lockEnabled === null ? "" : tools.tailscale.lockEnabled ? i18nc("@info", "On") : i18nc("@info", "Off")
            }
        }

        ActionRow {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            visible: tools.webInterface !== ""
            caption: i18nc("@label", "Web interface")
            title: tools.webInterface
            titleBold: false

            PlasmaComponents3.Button {
                text: i18nc("@action:button", "Open")
                icon.name: "internet-services"
                onClicked: Qt.openUrlExternally(tools.webInterface)
            }
        }

        ActionRow {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            caption: i18nc("@label", "Bug report")
            title: tools.bugReportId !== "" ? tools.bugReportId : i18nc("@info", "An ID for Tailscale’s support")
            titleBold: false
            titleMonospace: tools.bugReportId !== ""
            wrapSubtitle: true
            wrapTitle: true
            subtitle: tools.bugReportError !== "" ? tools.bugReportError
                : i18nc("@info", "It marks this moment in the logs this device sends Tailscale. Make one just after a problem.")

            CopyButton {
                visible: tools.bugReportId !== ""
                value: tools.bugReportId
                text: i18nc("@action:button", "Copy bug report ID")
            }
            PlasmaComponents3.Button {
                text: tools.makingBugReport ? i18nc("@action:button", "Making…")
                    : tools.bugReportId !== "" ? i18nc("@action:button", "Make another") : i18nc("@action:button", "Make ID")
                icon.name: "tools-report-bug"
                enabled: !tools.makingBugReport
                onClicked: {
                    tools.makingBugReport = true;
                    tools.tailscale.bugReport(report => {
                        tools.makingBugReport = false;
                        tools.bugReportId = report.id;
                        tools.bugReportError = report.error;
                    });
                }
            }
        }
    }
}
