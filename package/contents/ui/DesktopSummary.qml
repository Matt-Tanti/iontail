import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The widget sized small on the desktop: Tailscale's state, how many devices are
// online, the switch, and the exit node in use. Plasma's frame is its card.
// What wants a look turns the icon red or orange and is named under the state.
ColumnLayout {
    id: summary

    required property Tailscale tailscale
    // A refused change or a health warning: the popup has the rest.
    readonly property string notice: {
        const failure = tailscale.failure;
        if (failure !== null) {
            return failure.needsOperator ? i18nc("@info:status", "Changes need permission") : failure.text;
        }
        return tailscale.connected && (tailscale.status?.health.length ?? 0) > 0 ? tailscale.status.health[0] : "";
    }

    spacing: Kirigami.Units.smallSpacing * 2

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing

        StateIcon {
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            tailscale: summary.tailscale
            showsAttention: true
        }
        TitleSubtitle {
            readonly property var status: summary.tailscale.status

            Layout.fillWidth: true
            title: summary.tailscale.stateText
            titleBold: true
            subtitle: summary.notice !== "" ? summary.notice
                : summary.tailscale.connected && status
                ? i18ncp("@info:status %2 of %1 devices are online", "%2 of %1 online", "%2 of %1 online",
                         status.peers.length, status.onlineCount)
                : ""
        }
        RunningSwitch {
            tailscale: summary.tailscale
            // Out of the Tab order: focus on the widget is for opening it, and
            // Space there would otherwise turn Tailscale off.
            focusPolicy: Qt.NoFocus
        }
    }

    // On the same condition as the row, not on its `visible`: that is false
    // whenever the card is hidden, and the card's height must not change then.
    Kirigami.Separator {
        Layout.fillWidth: true
        visible: summary.tailscale.connected
    }

    DetailRow {
        id: exitNodeRow

        visible: summary.tailscale.connected
        label: i18nc("@label", "Exit node")
        value: summary.tailscale.exitNodeTitle
        // Red when the exit node is offline or traffic is blocked.
        valueColor: {
            const node = summary.tailscale.exitNode;
            if (summary.tailscale.exitNodeBlocked || summary.tailscale.exitNodeOffline) {
                return Kirigami.Theme.negativeTextColor;
            }
            return node !== null ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor;
        }
        trailing: true
    }
}
