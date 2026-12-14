import QtQuick
import org.kde.kirigami as Kirigami

// Says when the exit node leaves internet traffic blocked, because the exit
// node in use is offline or Automatic has nothing to pick, and offers a way
// out: Tailscale's suggestion, or no exit node.
Kirigami.InlineMessage {
    id: warning

    required property Tailscale tailscale

    readonly property var exitNode: tailscale.exitNode
    readonly property bool offline: exitNode !== null && !exitNode.online
    // Mullvad's servers are listed apart from the tailnet's own exit nodes.
    readonly property var suggested: {
        const status = tailscale.status;
        if (!status || tailscale.suggestedExitNodeId === "") {
            return null;
        }
        const located = status.locationCountries.reduce((nodes, country) => nodes.concat(country.nodes), []);
        const node = status.exitNodeOptions.concat(located).find(option => option.id === tailscale.suggestedExitNodeId);
        return node && node.online && node.id !== exitNode?.id ? node : null;
    }

    visible: tailscale.connected && (offline || tailscale.exitNodeBlocked)
    type: Kirigami.MessageType.Warning
    text: offline
        ? i18nc("@info", "<b>%1 is offline</b><br>Internet traffic is blocked until it returns or you pick another exit node.", exitNode.name)
        : i18nc("@info", "<b>No exit node is available</b><br>With Automatic, Tailscale blocks internet traffic until it has one to pick.")

    // The suggestion may have changed since it was last read.
    onVisibleChanged: {
        if (visible) {
            tailscale.readSuggestion();
        }
    }

    actions: [
        Kirigami.Action {
            text: i18nc("@action:button %1 is an exit node", "Use suggested: %1", warning.suggested?.name ?? "")
            icon.name: "globe-symbolic"
            visible: warning.suggested !== null
            enabled: !warning.tailscale.busy
            onTriggered: warning.tailscale.useExitNode(warning.suggested.ipv4 || warning.suggested.ipv6)
        },
        Kirigami.Action {
            text: i18nc("@action:button", "Stop using")
            icon.name: "dialog-close"
            enabled: !warning.tailscale.busy
            onTriggered: warning.tailscale.stopExitNode()
        }
    ]
}
