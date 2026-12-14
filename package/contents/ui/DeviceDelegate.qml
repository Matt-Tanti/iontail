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

    // What the actions in the details last reported; the list keeps it, because
    // the details are rebuilt whenever this row moves.
    required property string actionReport
    required property bool actionWorking
    required property bool actionFailed

    signal toggled()
    signal pingRequested()
    signal sendFilesRequested()

    readonly property string address: ipv4 || ipv6
    // The address as a URL or `tailscale file cp` wants it: it works with or without MagicDNS.
    readonly property string host: ipv4 || `[${ipv6}]`

    onActionReportChanged: {
        if (actionReport !== "") {
            Accessible.announce(actionReport);
        }
    }

    readonly property string connection: path.text
    readonly property string subtitle: {
        if (online) {
            return i18nc("@info IP address · operating system · connection", "%1 · %2 · %3", address, Status.osName(os), connection);
        }
        return lastSeen > 0 ? i18nc("@info operating system · last seen", "%1 · %2", Status.osName(os), lastSeenText) : Status.osName(os);
    }
    // Rounded the way people say it; the details give the exact time.
    readonly property string lastSeenText: {
        const minutes = Math.max(1, Math.round((now - lastSeen) / 60000));
        if (minutes < 60) {
            return i18np("last seen %1 minute ago", "last seen %1 minutes ago", minutes);
        }
        const hours = Math.round(minutes / 60);
        if (hours < 24) {
            return i18np("last seen %1 hour ago", "last seen %1 hours ago", hours);
        }
        const days = Math.round(hours / 24);
        if (days < 14) {
            return i18np("last seen %1 day ago", "last seen %1 days ago", days);
        }
        const weeks = Math.round(days / 7);
        if (weeks < 9) {
            return i18np("last seen %1 week ago", "last seen %1 weeks ago", weeks);
        }
        return i18np("last seen %1 month ago", "last seen %1 months ago", Math.round(days / 30));
    }
    ConnectionText {
        id: path
        active: device.active
        direct: device.direct
        peerRelay: device.peerRelay
        relay: device.relay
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

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: device.name
                    elide: Text.ElideRight
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: device.subtitle
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                }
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
        sourceComponent: Panel {
            implicitHeight: detailColumn.implicitHeight + Kirigami.Units.smallSpacing * 2

            ColumnLayout {
                id: detailColumn
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                anchors.leftMargin: Kirigami.Units.largeSpacing
                spacing: 0

                DetailRow {
                    label: i18nc("@label", "IPv4")
                    value: device.ipv4
                    copyText: i18nc("@action:button", "Copy IPv4 address")
                }
                DetailRow {
                    label: i18nc("@label", "IPv6")
                    value: device.ipv6
                    copyText: i18nc("@action:button", "Copy IPv6 address")
                }
                DetailRow {
                    label: i18nc("@label", "DNS name")
                    value: device.dnsName
                    copyText: i18nc("@action:button", "Copy DNS name")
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
                    value: {
                        if (device.expired) {
                            return i18nc("@info key expiry", "Expired");
                        }
                        if (device.keyExpiry === 0) {
                            return i18nc("@info key expiry", "Disabled");
                        }
                        const date = new Date(device.keyExpiry).toLocaleDateString(Qt.locale(), Locale.ShortFormat);
                        return device.keyExpiry < device.now
                            ? i18nc("@info key expiry", "Expired %1", date) : i18nc("@info key expiry", "Expires %1", date);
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

                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents3.Button {
                        text: i18nc("@action:button", "Ping")
                        icon.name: "network-connect"
                        enabled: device.online && !device.actionWorking
                        onClicked: device.pingRequested()
                    }
                    PlasmaComponents3.Button {
                        text: i18nc("@action:button", "SSH")
                        icon.name: "utilities-terminal"
                        enabled: device.online
                        // KDE opens ssh:// links in the user's chosen terminal.
                        onClicked: Qt.openUrlExternally(`ssh://${device.host}`)
                    }
                    PlasmaComponents3.Button {
                        text: i18nc("@action:button", "Send files…")
                        icon.name: "document-send"
                        enabled: !device.actionWorking
                        onClicked: device.sendFilesRequested()
                    }
                    PlasmaComponents3.Button {
                        text: i18nc("@action:button", "Open in browser")
                        icon.name: "internet-services"
                        enabled: device.online
                        onClicked: Qt.openUrlExternally(`http://${device.host}`)
                    }
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: device.actionReport
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    color: device.actionFailed ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                }
            }
        }
    }

    component DetailRow: RowLayout {
        id: detail

        required property string label
        required property string value
        property string copyText: ""

        Layout.fillWidth: true
        Layout.minimumHeight: copyButton.implicitHeight
        visible: value !== ""
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 6
            text: detail.label
            color: Kirigami.Theme.disabledTextColor
            elide: Text.ElideRight
        }
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: detail.value
            textFormat: Text.PlainText
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }
        CopyButton {
            id: copyButton
            visible: detail.copyText !== ""
            value: detail.value
            text: detail.copyText
        }
    }
}
