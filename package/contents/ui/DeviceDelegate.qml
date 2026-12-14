import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "status.js" as Status

// One device in the list: what it is, how it is reached, and whether it is online.
PlasmaComponents3.ItemDelegate {
    id: row

    required property string peerId
    required property string name
    required property string os
    required property string address
    required property bool online
    required property bool active
    required property bool direct
    required property bool peerRelay
    required property string relay
    required property real lastSeen
    required property bool exitNodeOption
    required property bool exitNodeInUse
    // The current time, which the list advances while it is shown.
    required property real now

    readonly property string connection: {
        if (!active) {
            return i18nc("@info no recent traffic with the device", "idle");
        }
        if (direct) {
            return i18nc("@info traffic goes straight to the device", "direct");
        }
        if (peerRelay) {
            return i18n("peer relay");
        }
        return relay ? i18nc("@info %1 is a relay region code", "relay “%1”", relay) : i18n("relayed");
    }
    readonly property string subtitle: {
        if (online) {
            return i18nc("@info IP address · operating system · connection", "%1 · %2 · %3", address, Status.osName(os), connection);
        }
        return lastSeen > 0 ? i18nc("@info operating system · last seen", "%1 · %2", Status.osName(os), lastSeenText) : Status.osName(os);
    }
    // Rounded the way people say it.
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

    // A collapsed section keeps one empty row so that its header stays.
    visible: peerId !== ""
    // Not `visible`, which is also false while the tab or popup is hidden.
    height: peerId !== "" ? implicitHeight : 0
    text: name
    Accessible.description: exitNodeInUse ? i18nc("@info:tooltip", "%1, exit node in use", subtitle)
        : exitNodeOption ? i18nc("@info:tooltip", "%1, offers an exit node", subtitle) : subtitle
    // Nothing happens on click yet.
    hoverEnabled: false
    focusPolicy: Qt.NoFocus

    contentItem: RowLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            source: Status.deviceIcon(row.os)
            opacity: row.online ? 1 : 0.6
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: row.name
                elide: Text.ElideRight
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: row.subtitle
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
            }
        }

        // Marks devices that offer an exit node; filled for the one in use.
        PlasmaComponents3.Label {
            id: exitBadge
            visible: row.exitNodeOption || row.exitNodeInUse
            text: i18n("Exit node")
            font: Kirigami.Theme.smallFont
            color: row.exitNodeInUse ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor
            leftPadding: Kirigami.Units.smallSpacing * 2
            rightPadding: Kirigami.Units.smallSpacing * 2
            topPadding: 1
            bottomPadding: 1
            background: Rectangle {
                radius: height / 2
                color: row.exitNodeInUse ? Kirigami.Theme.highlightColor : "transparent"
                border.color: row.exitNodeInUse ? Kirigami.Theme.highlightColor : exitBadge.color
            }
        }

        Rectangle {
            Layout.preferredWidth: Kirigami.Units.smallSpacing * 2
            Layout.preferredHeight: Kirigami.Units.smallSpacing * 2
            radius: width / 2
            color: row.online ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
        }
    }
}
