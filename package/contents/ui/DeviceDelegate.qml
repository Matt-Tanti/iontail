pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.components as PlasmaComponents3
import "status.js" as Status

// One device in the list: what it is, how it is reached, and whether it is
// online. Clicking it shows its details, with buttons to copy its addresses.
ColumnLayout {
    id: device

    required property int index
    required property string peerId
    required property string name
    required property string os
    required property string ipv4
    required property string ipv6
    required property string dnsName
    required property bool online
    required property bool active
    required property bool direct
    required property string curAddr
    required property bool peerRelay
    required property string relay
    required property real lastSeen
    required property string tags
    required property string owner
    required property real keyExpiry
    required property bool expired
    required property real rxBytes
    required property real txBytes
    required property int taildropTarget
    required property bool exitNodeOption
    required property bool exitNodeInUse
    // The current time, which the list advances while it is shown.
    required property real now
    required property bool expanded

    required property DeviceActions deviceActions
    // What the actions in the details last reported.
    readonly property string actionReport: deviceActions.actions[peerId]?.report ?? ""
    readonly property bool actionWorking: deviceActions.actions[peerId]?.working ?? false
    readonly property bool actionFailed: deviceActions.actions[peerId]?.failed ?? false
    readonly property var sshLogin: deviceActions.sshLogins[peerId] ?? null
    readonly property bool editingSsh: peerId !== "" && deviceActions.sshDraft.deviceId === peerId
    readonly property string sshProblem: deviceActions.sshProblem?.id === peerId ? deviceActions.sshProblem.text : ""

    signal toggled()

    readonly property string address: ipv4 || ipv6
    // The address as a URL or `tailscale file cp` wants it: it works with or without MagicDNS.
    readonly property string host: Status.hostOf(ipv4, ipv6)

    onActionReportChanged: {
        if (actionReport !== "") {
            Accessible.announce(actionReport);
        }
    }
    onSshProblemChanged: {
        if (sshProblem !== "") {
            Accessible.announce(sshProblem);
        }
    }

    readonly property string connection: path.text
    readonly property string subtitle: {
        if (online) {
            return i18nc("@info IP address · operating system · connection", "%1 · %2 · %3", address, Status.osName(os), connection);
        }
        return lastSeen > 0 ? i18nc("@info operating system · last seen", "%1 · %2", Status.osName(os), lastSeenText) : Status.osName(os);
    }
    readonly property string lastSeenText: lastSeenAgo.text

    AgoText {
        id: lastSeenAgo
        time: device.lastSeen
        now: device.now
    }
    ConnectionText {
        id: path
        node: device
    }

    // A collapsed section keeps one empty row so that its header stays.
    visible: peerId !== ""
    // Not `visible`, which is also false while the tab or popup is hidden.
    height: peerId !== "" ? implicitHeight : 0
    spacing: 0

    PlasmaComponents3.ItemDelegate {
        id: row

        Layout.fillWidth: true
        text: device.name
        Accessible.description: {
            const parts = [device.subtitle];
            if (device.exitNodeInUse) {
                parts.push(i18nc("@info:tooltip", "exit node in use"));
            } else if (device.exitNodeOption) {
                parts.push(i18nc("@info:tooltip", "offers an exit node"));
            }
            parts.push(device.expanded ? i18nc("@info:tooltip", "details shown") : i18nc("@info:tooltip", "details hidden"));
            return parts.join(i18nc("@info:tooltip separator between parts of a description", ", "));
        }
        onClicked: device.toggled()

        contentItem: RowLayout {
            spacing: Kirigami.Units.largeSpacing

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                source: Status.deviceIcon(device.os)
                color: Kirigami.Theme.disabledTextColor
            }

            TitleSubtitle {
                Layout.fillWidth: true
                title: device.name
                subtitle: device.subtitle
            }

            // Marks devices that offer an exit node; filled for the one in use.
            Badge {
                visible: device.exitNodeOption || device.exitNodeInUse
                text: i18n("Exit node")
                filled: device.exitNodeInUse
            }

            StatusDot {
                color: device.online ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
            }
        }
    }

    Loader {
        Layout.fillWidth: true
        // Lines up with the device name above it.
        Layout.leftMargin: row.leftPadding + Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        active: device.expanded
        visible: active

        // Built only while open; each row hides itself when Tailscale reported nothing for it.
        sourceComponent: DetailPanel {
            component Report: PlasmaComponents3.Label {
                property bool failed: false

                Layout.fillWidth: true
                visible: text !== ""
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                color: failed ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }

            AddressRows {
                ipv4: device.ipv4
                ipv6: device.ipv6
                dnsName: device.dnsName
            }
            DetailRow {
                label: i18nc("@label", "Connection")
                value: !device.online ? "" : device.direct
                    ? i18nc("@info connection · IP address and port", "%1 · %2", path.capitalizedText, device.curAddr) : path.capitalizedText
            }
            DetailRow {
                label: i18nc("@label", "OS")
                value: Status.osName(device.os)
            }
            DetailRow {
                label: i18nc("@label", "Tags")
                value: device.tags
            }
            DetailRow {
                label: i18nc("@label", "Owner")
                value: device.owner
            }
            DetailRow {
                label: i18nc("@label", "Key expiry")
                value: keyExpiryText.text

                KeyExpiryText {
                    id: keyExpiryText
                    keyExpiry: device.keyExpiry
                    expired: device.expired
                    now: device.now
                }
            }
            DetailRow {
                label: i18nc("@label", "Traffic")
                value: device.rxBytes + device.txBytes === 0 ? "" : i18nc("@info received · sent", "↓ %1 · ↑ %2",
                    KCoreAddons.Format.formatByteSize(device.rxBytes), KCoreAddons.Format.formatByteSize(device.txBytes))
            }
            DetailRow {
                label: i18nc("@label", "Last seen")
                value: !device.online && device.lastSeen > 0 ? new Date(device.lastSeen).toLocaleString(Qt.locale(), Locale.ShortFormat) : ""
            }

            DetailRow {
                label: i18nc("@label", "SSH")
                value: {
                    const login = device.sshLogin;
                    return login === null ? ""
                        : login.key === "" ? i18nc("@info SSH user · port", "%1 · port %2", login.user, login.port)
                        : i18nc("@info SSH user · port · key file", "%1 · port %2 · %3", login.user, login.port, login.key.split("/").pop());
                }

                IconButton {
                    text: i18nc("@action:button", "Edit SSH settings")
                    icon.name: "document-edit"
                    enabled: device.online && !device.editingSsh
                    onClicked: device.deviceActions.editSsh(device.peerId, device.name)
                }
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Button {
                    text: i18nc("@action:button", "Ping")
                    icon.name: "network-connect"
                    enabled: device.online && !device.actionWorking
                    onClicked: device.deviceActions.ping(device.peerId, device.address)
                }
                PlasmaComponents3.Button {
                    id: sshButton
                    text: i18nc("@action:button", "SSH")
                    icon.name: "utilities-terminal"
                    enabled: device.online && !device.editingSsh
                    onClicked: device.deviceActions.ssh(device.peerId, device.name, device.address)
                }
                PlasmaComponents3.Button {
                    text: i18nc("@action:button", "Send files…")
                    icon.name: "document-send"
                    enabled: !device.actionWorking
                    onClicked: device.deviceActions.chooseFiles(device.peerId, device.host, device.name, device.taildropTarget)
                }
                PlasmaComponents3.Button {
                    text: i18nc("@action:button", "Open in browser")
                    icon.name: "internet-services"
                    enabled: device.online
                    onClicked: Qt.openUrlExternally(`http://${device.host}`)
                }
            }

            Report {
                text: device.actionReport
                failed: device.actionFailed
            }
            Report {
                text: device.sshProblem
                failed: true
            }

            SshForm {
                Layout.fillWidth: true
                visible: device.editingSsh
                deviceActions: device.deviceActions
                deviceName: device.name
                online: device.online
                onConnectRequested: {
                    device.deviceActions.connectSsh(device.name, device.address);
                    sshButton.forceActiveFocus();
                }
                onCancelled: {
                    device.deviceActions.closeSshForm();
                    sshButton.forceActiveFocus();
                }
            }
        }
    }
}
