pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import "status.js" as Status

// The tools: files received and sent with Taildrop, how this network lets
// Tailscale through, and Tailscale's own state on this device, with ways to
// update it and to ask its support for help.
PlasmaComponents3.ScrollView {
    id: tools

    required property Tailscale tailscale
    required property DeviceActions deviceActions

    readonly property var status: tailscale.status
    readonly property var check: tailscale.netcheck
    // Shown: on the current tab, in a popup that is open.
    readonly property bool shown: visible && (Window.window?.visible ?? false)
    readonly property var waitingFiles: tailscale.waitingFiles
    // Where received files go: the user's Downloads folder.
    readonly property string downloads: decodeURIComponent(
        StandardPaths.writableLocation(StandardPaths.DownloadLocation).toString().replace(/^file:\/\//, ""))
    property bool savingFiles: false
    // What saving last reported, or "".
    property string saveReport: ""
    // The last files sent, from either tab, and how that went.
    readonly property var sendReport: deviceActions.lastSendReport
    // The devices that can take files now, as one string of IDs, which changes
    // only when they do, so the menu isn't rebuilt on every change.
    readonly property var receivers: (status?.peers ?? []).filter(Status.mayReceiveFiles)
    readonly property string receiverIds: receivers.map(peer => peer.id).join(" ")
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
            tailscale.readInbox();
            tailscale.readLock();
            tailscale.readUpdatability();
            if (tailscale.netcheckTime === 0) {
                tailscale.checkNetwork();
            }
        } else {
            bugReportId = "";
            bugReportError = "";
            saveReport = "";
            if (!(sendReport?.working ?? false)) {
                deviceActions.lastSend = null;
            }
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
            text: i18nc("@title:group", "Taildrop")
            collapsible: false
        }

        ActionRow {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            titleBold: false
            title: tools.tailscale.inboxNeedsOperator ? i18nc("@info", "Seeing received files needs permission")
                : tools.waitingFiles.length > 0 ? i18ncp("@info", "%1 file received", "%1 files received", tools.waitingFiles.length)
                : i18nc("@info", "No files waiting")
            wrapSubtitle: true
            subtitle: tools.savingFiles ? i18nc("@info", "Saving…") : tools.saveReport
            onSubtitleChanged: {
                if (subtitle !== "" && tools.shown) {
                    Accessible.announce(subtitle);
                }
            }

            PlasmaComponents3.Button {
                visible: tools.tailscale.inboxNeedsOperator
                text: i18nc("@action:button", "Grant permission…")
                icon.name: "dialog-password"
                onClicked: tools.tailscale.askInboxPermission()
            }

            PlasmaComponents3.Button {
                visible: tools.waitingFiles.length > 0
                text: i18nc("@action:button", "Save to Downloads")
                icon.name: "folder-download"
                enabled: !tools.savingFiles && !tools.tailscale.busy
                onClicked: {
                    tools.savingFiles = true;
                    tools.tailscale.saveFiles(tools.downloads, result => {
                        tools.savingFiles = false;
                        const saved = result.moved === result.total
                            ? i18ncp("@info", "Saved %1 file to Downloads.", "Saved %1 files to Downloads.", result.moved)
                            : i18nc("@info", "Saved %1 of %2 files to Downloads.", result.moved, result.total);
                        tools.saveReport = result.error === "" ? saved
                            : result.moved > 0 ? i18nc("@info what was saved, then what went wrong", "%1 %2", saved, result.error) : result.error;
                    });
                }
            }
        }

        DetailPanel {
            Layout.fillWidth: true
            visible: tools.waitingFiles.length > 0

            Repeater {
                model: tools.waitingFiles

                DetailRow {
                    required property var modelData
                    label: KCoreAddons.Format.formatByteSize(modelData.size)
                    value: modelData.name
                }
            }
        }

        ActionRow {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            titleBold: false
            title: tools.receivers.length > 0
                ? i18ncp("@info", "%1 device can receive files", "%1 devices can receive files", tools.receivers.length)
                : i18nc("@info", "No device can receive files now")
            wrapSubtitle: true
            subtitle: tools.sendReport ? i18nc("@info device: what happened", "%1: %2", tools.deviceActions.lastSend.name, tools.sendReport.report) : ""
            onSubtitleChanged: {
                if (subtitle !== "" && tools.shown) {
                    Accessible.announce(subtitle);
                }
            }

            PlasmaComponents3.Button {
                id: sendButton
                text: i18nc("@action:button", "Send files…")
                icon.name: "document-send"
                enabled: tools.receivers.length > 0 && !(tools.sendReport?.working ?? false)
                onClicked: receiverMenu.openRelative()
            }
        }

        PlasmaExtras.Menu {
            id: receiverMenu
            visualParent: sendButton
            placement: PlasmaExtras.Menu.BottomPosedRightAlignedPopup
        }

        Instantiator {
            model: tools.receiverIds === "" ? [] : tools.receiverIds.split(" ")
            delegate: PlasmaExtras.MenuItem {
                required property string modelData
                readonly property var peer: tools.receivers.find(other => other.id === modelData) ?? null

                text: peer?.name ?? ""
                icon: Status.deviceIcon(peer?.os ?? "")
                onClicked: tools.deviceActions.sendFilesTo(peer)
            }
            onObjectAdded: (index, object) => receiverMenu.addMenuItem(object)
            onObjectRemoved: (index, object) => receiverMenu.removeMenuItem(object)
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
