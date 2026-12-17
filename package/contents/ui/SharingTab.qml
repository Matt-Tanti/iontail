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

// What this device shares with the tailnet: files, received and sent with
// Taildrop, web servers and folders, and access to the device itself.
TabScrollView {
    id: sharing

    required property Tailscale tailscale
    required property DeviceActions deviceActions

    readonly property var status: tailscale.status
    readonly property var device: status?.self ?? null
    readonly property var prefs: tailscale.prefs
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
    // Advertised subnet routes not yet approved by an admin.
    readonly property var unapprovedRoutes: (prefs?.advertisedRoutes ?? []).filter(route => !(device?.allowedIps ?? []).includes(route))
    readonly property string awaitingApprovalText: i18nc("@info", "Waiting for approval in the admin console")
    readonly property string forwardingOffText: i18nc("@info", "IP forwarding is off, so other devices can’t route through this one")

    onShownChanged: {
        // Shares can change from elsewhere: read them on every change meanwhile.
        tailscale.sharingShown = shown;
        if (shown) {
            tailscale.readSharing();
            tailscale.readInbox();
        } else {
            routesEditor.stop();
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

    contentWidth: availableWidth

    ColumnLayout {
        width: sharing.availableWidth
        spacing: Kirigami.Units.smallSpacing

        SectionHeader {
            Layout.fillWidth: true
            text: i18nc("@title:group", "Files")
            collapsible: false
        }

        ActionRow {
            titleBold: false
            title: sharing.tailscale.inboxNeedsOperator ? i18nc("@info", "Seeing received files needs permission")
                : sharing.waitingFiles.length > 0 ? i18ncp("@info", "%1 file received", "%1 files received", sharing.waitingFiles.length)
                : i18nc("@info", "No files waiting")
            wrapSubtitle: true
            subtitle: sharing.savingFiles ? i18nc("@info", "Saving…") : sharing.saveReport
            announcesSubtitle: true

            PlasmaComponents3.Button {
                visible: sharing.tailscale.inboxNeedsOperator
                text: i18nc("@action:button", "Grant permission…")
                icon.name: "dialog-password"
                onClicked: sharing.tailscale.askInboxPermission()
            }

            PlasmaComponents3.Button {
                visible: sharing.waitingFiles.length > 0
                text: i18nc("@action:button", "Save to Downloads")
                icon.name: "folder-download"
                enabled: !sharing.savingFiles && !sharing.tailscale.busy
                onClicked: {
                    sharing.savingFiles = true;
                    sharing.tailscale.saveFiles(sharing.downloads, result => {
                        sharing.savingFiles = false;
                        const saved = result.moved === result.total
                            ? i18ncp("@info", "Saved %1 file to Downloads.", "Saved %1 files to Downloads.", result.moved)
                            : i18nc("@info", "Saved %1 of %2 files to Downloads.", result.moved, result.total);
                        sharing.saveReport = result.error === "" ? saved
                            : result.moved > 0 ? i18nc("@info what was saved, then what went wrong", "%1 %2", saved, result.error) : result.error;
                    });
                }
            }
        }

        DetailPanel {
            Layout.fillWidth: true
            visible: sharing.waitingFiles.length > 0

            Repeater {
                model: sharing.waitingFiles

                DetailRow {
                    required property var modelData
                    label: KCoreAddons.Format.formatByteSize(modelData.size)
                    value: modelData.name
                }
            }
        }

        ActionRow {
            titleBold: false
            title: sharing.receivers.length > 0
                ? i18ncp("@info", "%1 device can receive files", "%1 devices can receive files", sharing.receivers.length)
                : i18nc("@info", "No device can receive files now")
            wrapSubtitle: true
            subtitle: sharing.sendReport ? i18nc("@info device: what happened", "%1: %2", sharing.deviceActions.lastSend.name, sharing.sendReport.report) : ""
            announcesSubtitle: true

            PlasmaComponents3.Button {
                id: sendButton
                text: i18nc("@action:button", "Send files…")
                icon.name: "document-send"
                enabled: sharing.receivers.length > 0 && !(sharing.sendReport?.working ?? false)
                onClicked: receiverMenu.openRelative()
            }
        }

        PlasmaExtras.Menu {
            id: receiverMenu
            visualParent: sendButton
            placement: PlasmaExtras.Menu.BottomPosedRightAlignedPopup
        }

        Instantiator {
            model: sharing.receiverIds === "" ? [] : sharing.receiverIds.split(" ")
            delegate: PlasmaExtras.MenuItem {
                required property string modelData
                readonly property var peer: sharing.receivers.find(other => other.id === modelData) ?? null

                text: peer?.name ?? ""
                icon: Status.deviceIcon(peer?.os ?? "")
                onClicked: sharing.deviceActions.sendFilesTo(peer)
            }
            onObjectAdded: (index, object) => receiverMenu.addMenuItem(object)
            onObjectRemoved: (index, object) => receiverMenu.removeMenuItem(object)
        }

        SectionHeader {
            Layout.fillWidth: true
            text: i18nc("@title:group", "Web servers and folders")
            collapsible: false
        }

        Repeater {
            model: sharing.tailscale.serveShares

            ActionRow {
                id: serveRow

                required property var modelData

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
                    enabled: !sharing.tailscale.busy
                    Accessible.description: serveRow.modelData.url
                    onClicked: sharing.tailscale.stopServing(serveRow.modelData)
                }
            }
        }

        Repeater {
            model: sharing.tailscale.driveShares

            ActionRow {
                id: driveRow

                required property var modelData

                title: Status.tildePath(modelData.path, sharing.home)
                titleBold: false
                subtitle: i18nc("@info %1 is a share's name", "Taildrive share “%1”", modelData.name)

                PlasmaComponents3.Button {
                    text: i18nc("@action:button", "Stop")
                    enabled: !sharing.tailscale.busy
                    Accessible.description: driveRow.subtitle
                    onClicked: sharing.tailscale.unshareFolder(driveRow.modelData.name)
                }
            }
        }

        InlineEditor {
            id: portEditor
            caption: i18nc("@label", "Web server")
            shownValue: i18nc("@info", "Share one running on this computer")
            editText: i18nc("@action:button", "Share a port…")
            // Serve needs the tailnet to give this device HTTPS certificates.
            note: sharing.status?.httpsCerts ?? true ? ""
                : i18nc("@info", "Sharing needs HTTPS certificates, which an admin turns on in the admin console’s DNS settings.")
            noteIsWarning: true
            hint: i18nc("@info", "Its port. The tailnet reaches it over HTTPS at this device’s name.")
            problem: /^\d{1,5}$/.test(portEditor.text) && Number(portEditor.text) >= 1 && Number(portEditor.text) <= 65535
                ? "" : i18nc("@info", "A port is a number from 1 to 65535.")
            busy: sharing.tailscale.busy || !(sharing.status?.httpsCerts ?? true)
            onSaved: text => sharing.tailscale.servePort(text, error => portEditor.finish(error))
        }

        ActionRow {
            visible: !folderNameEditor.editing
            caption: i18nc("@label", "Folder")
            title: i18nc("@info", "Share one with Taildrive")
            wrapSubtitle: true
            subtitle: !sharing.tailscale.driveAllowed
                ? i18nc("@info", "Your tailnet’s policy doesn’t let this device share folders; an admin can allow it with the “drive:share” attribute.")
                : sharing.folderReport
            announcesSubtitle: true

            PlasmaComponents3.Button {
                text: i18nc("@action:button", "Share a folder…")
                icon.name: "folder-cloud"
                enabled: sharing.tailscale.driveAllowed && !sharing.tailscale.busy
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
                sharing.folderReport = path === "" ? i18nc("@info", "Only folders on this computer can be shared.") : "";
                if (path !== "") {
                    sharing.folderToShare = path;
                    folderNameEditor.start(Status.driveShareName(path));
                }
            }
        }

        InlineEditor {
            id: folderNameEditor
            visible: editing
            caption: i18nc("@label %1 is a folder", "Share name for %1", Status.tildePath(sharing.folderToShare, sharing.home))
            hint: i18nc("@info %1 is a folder", "The name others see for %1. Lowercase letters, spaces, _ and ( ) only.",
                        Status.tildePath(sharing.folderToShare, sharing.home))
            problem: {
                const name = folderNameEditor.text;
                if (!/^[a-z_() ]+$/.test(name)) {
                    return i18nc("@info", "Use lowercase letters, spaces, _ and ( ) only.");
                }
                return sharing.tailscale.driveShares.some(share => share.name === name)
                    ? i18nc("@info %1 is a share name", "“%1” is already shared.", name) : "";
            }
            busy: sharing.tailscale.busy
            onSaved: text => sharing.tailscale.shareFolder(text, sharing.folderToShare, error => {
                folderNameEditor.finish(error);
                if (error === "") {
                    sharing.folderReport = i18nc("@info %1 is a share name", "Shared as “%1”.", text);
                }
            })
        }

        SectionHeader {
            Layout.fillWidth: true
            text: i18nc("@title:group", "Access to this device")
            collapsible: false
        }

        PrefSwitchRow {
            tailscale: sharing.tailscale
            pref: "shieldsUp"
            flag: "shields-up"
            reportedAs: "ShieldsUp"
            text: i18nc("@option:check", "Block incoming connections")
            subtitle: on ? i18nc("@info", "Other devices can’t connect, even to what this one shares") : i18nc("@info", "Shields up")
        }
        PrefSwitchRow {
            tailscale: sharing.tailscale
            pref: "ssh"
            flag: "ssh"
            reportedAs: "RunSSH"
            text: i18nc("@option:check", "Tailscale SSH server")
            subtitle: i18nc("@info", "Allow SSH access by tailnet policy")
        }
        PrefSwitchRow {
            // Tailscale refuses to offer an exit node while using one.
            readonly property bool usingExitNode: sharing.tailscale.exitNodeChoice.id !== ""

            tailscale: sharing.tailscale
            pref: "advertiseExitNode"
            flag: "advertise-exit-node"
            reportedAs: "AdvertiseRoutes"
            text: i18nc("@option:check", "Run as exit node")
            subtitle: usingExitNode ? i18nc("@info", "Stop using an exit node first")
                : on && tailscale.forwardingOff ? sharing.forwardingOffText
                // Offered, but not usable by others until an admin approves it.
                : on && !(sharing.device?.exitNodeOption ?? false) ? sharing.awaitingApprovalText
                : i18nc("@info", "Offer this device’s internet connection")
            busy: tailscale.busy || tailscale.prefs === null || (usingExitNode && !on)
        }

        InlineEditor {
            id: routesEditor
            caption: i18nc("@label", "Advertised subnet routes")
            value: (sharing.prefs?.advertisedRoutes ?? []).join(", ")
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
            busy: sharing.tailscale.busy || sharing.prefs === null
            readonly property bool forwardingOff: value !== "" && sharing.tailscale.forwardingOff
            note: forwardingOff ? sharing.forwardingOffText
                : sharing.unapprovedRoutes.length > 0
                    ? i18nc("@info status: routes", "%1: %2", sharing.awaitingApprovalText, sharing.unapprovedRoutes.join(", "))
                    : ""
            noteIsWarning: forwardingOff
            onSaved: text => sharing.tailscale.setAdvertisedRoutes(Status.parseRoutes(text).routes, error => routesEditor.finish(error))
        }
    }
}
