pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import "status.js" as Status

// The tools: files received and sent with Taildrop, what this device shares
// with the tailnet, how this network lets Tailscale through, and Tailscale's own state on this device, with ways to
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
    readonly property string downloads: Status.localPath(StandardPaths.writableLocation(StandardPaths.DownloadLocation))
    // Paths under the home folder read from "~".
    readonly property string home: Status.localPath(StandardPaths.writableLocation(StandardPaths.HomeLocation))
    // What sharing a folder last reported, or "".
    property string folderReport: ""
    // The folder picked to share, waiting for its share name; "" otherwise.
    property string folderToShare: ""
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
        // Shares can change from elsewhere: read them on every change meanwhile.
        tailscale.toolsShown = shown;
        if (shown) {
            tailscale.readSharing();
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
            folderReport = "";
            folderToShare = "";
            portEditor.stop();
            folderNameEditor.stop();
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
            text: i18nc("@title:group", "Sharing")
            collapsible: false
        }

        Repeater {
            model: tools.tailscale.serveShares

            ActionRow {
                id: serveRow

                required property var modelData

                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                title: modelData.url
                titleBold: false
                subtitle: modelData.funnel
                    ? i18nc("@info Funnel · what it serves", "Funnel · %1 · public on the internet", modelData.target)
                    : i18nc("@info Serve · what it serves", "Serve · %1 · tailnet only", modelData.target)

                CopyButton {
                    value: serveRow.modelData.url
                    text: i18nc("@action:button", "Copy address")
                    Accessible.description: serveRow.modelData.url
                }
                PlasmaComponents3.Button {
                    text: i18nc("@action:button", "Stop")
                    enabled: !tools.tailscale.busy
                    Accessible.description: serveRow.modelData.url
                    onClicked: tools.tailscale.stopServing(serveRow.modelData)
                }
            }
        }

        Repeater {
            model: tools.tailscale.driveShares

            ActionRow {
                id: driveRow

                required property var modelData

                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                title: Status.tildePath(modelData.path, tools.home)
                titleBold: false
                subtitle: i18nc("@info %1 is a share's name", "Taildrive share “%1”", modelData.name)

                PlasmaComponents3.Button {
                    text: i18nc("@action:button", "Stop")
                    enabled: !tools.tailscale.busy
                    Accessible.description: driveRow.subtitle
                    onClicked: tools.tailscale.unshareFolder(driveRow.modelData.name)
                }
            }
        }

        InlineEditor {
            id: portEditor
            caption: i18nc("@label", "Web server")
            value: ""
            shownValue: i18nc("@info", "Share one running on this computer")
            editText: i18nc("@action:button", "Share a port…")
            // Serve needs the tailnet to give this device HTTPS certificates.
            note: tools.status?.httpsCerts ?? true ? ""
                : i18nc("@info", "Sharing needs HTTPS certificates, which an admin turns on in the admin console’s DNS settings.")
            noteIsWarning: true
            hint: i18nc("@info", "Its port. The tailnet reaches it over HTTPS at this device’s name.")
            problem: /^\d{1,5}$/.test(portEditor.text) && Number(portEditor.text) >= 1 && Number(portEditor.text) <= 65535
                ? "" : i18nc("@info", "A port is a number from 1 to 65535.")
            busy: tools.tailscale.busy || !(tools.status?.httpsCerts ?? true)
            onSaved: text => tools.tailscale.servePort(text, error => portEditor.finish(error))
        }

        ActionRow {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            visible: !folderNameEditor.editing
            caption: i18nc("@label", "Folder")
            title: i18nc("@info", "Share one with Taildrive")
            wrapSubtitle: true
            subtitle: !tools.tailscale.driveAllowed
                ? i18nc("@info", "Your tailnet’s policy doesn’t let this device share folders; an admin can allow it with the “drive:share” attribute.")
                : tools.folderReport
            onSubtitleChanged: {
                if (subtitle !== "" && tools.shown) {
                    Accessible.announce(subtitle);
                }
            }

            PlasmaComponents3.Button {
                text: i18nc("@action:button", "Share a folder…")
                icon.name: "folder-cloud"
                enabled: tools.tailscale.driveAllowed && !tools.tailscale.busy
                onClicked: folderDialog.open()
            }
        }

        FolderDialog {
            id: folderDialog
            title: i18nc("@title:window", "Share a Folder with the Tailnet")
            // The folder's share name, which others see and the tailnet's grants
            // name, is the user's to confirm.
            onAccepted: {
                const path = Status.localPath(selectedFolder);
                tools.folderReport = path === "" ? i18nc("@info", "Only folders on this computer can be shared.") : "";
                if (path !== "") {
                    tools.folderToShare = path;
                    folderNameEditor.start(Status.driveShareName(path));
                }
            }
        }

        InlineEditor {
            id: folderNameEditor
            visible: editing
            caption: i18nc("@label %1 is a folder", "Share name for %1", Status.tildePath(tools.folderToShare, tools.home))
            value: ""
            hint: i18nc("@info %1 is a folder", "The name others see for %1. Lowercase letters, spaces, _ and ( ) only.",
                        Status.tildePath(tools.folderToShare, tools.home))
            problem: {
                const name = folderNameEditor.text;
                if (!/^[a-z_() ]+$/.test(name)) {
                    return i18nc("@info", "Use lowercase letters, spaces, _ and ( ) only.");
                }
                return tools.tailscale.driveShares.some(share => share.name === name)
                    ? i18nc("@info %1 is a share name", "“%1” is already shared.", name) : "";
            }
            busy: tools.tailscale.busy
            onSaved: text => tools.tailscale.shareFolder(text, tools.folderToShare, error => {
                folderNameEditor.finish(error);
                if (error === "") {
                    tools.folderReport = i18nc("@info %1 is a share name", "Shared as “%1”.", text);
                }
            })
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
