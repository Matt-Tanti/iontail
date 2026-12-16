pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQuickControlsAddons

PlasmoidItem {
    id: root

    // In the item tree, which gives it the colour scheme for attentionColor.
    readonly property Tailscale tailscale: Tailscale {
        parent: root
    }
    readonly property var exitNodeOptions: tailscale.connected ? (tailscale.status?.exitNodeOptions ?? []) : []
    // Which exit nodes there are, as one string: it changes only when the nodes do,
    // so the menu's items aren't rebuilt on every status refresh.
    readonly property string exitNodeIds: exitNodeOptions.map(node => node.id).join(" ")
    property var exitNodeActions: []
    // The accounts, as one string of IDs, for the same reason.
    readonly property string accountIds: tailscale.accounts.map(account => account.id).join(" ")
    property var accountActions: []
    // Whether Tailscale can be turned on or off: kept in the menu while busy, only
    // disabled, so that the menu's list isn't rewritten around every command.
    readonly property bool offersToggle: ["Running", "Starting", "Stopped"].includes(tailscale.backendState)
    // A Mullvad server picked by hand: not among the menu's choices, but shown.
    readonly property bool showsLocatedExitNode: (tailscale.exitNode?.located ?? false) && !tailscale.automaticExitNode
    // Accounts to switch between, or, logged out, one to go back to.
    readonly property bool offersAccounts: accountActions.length > 1 || (tailscale.currentAccount === null && accountActions.length > 0)
    // Whether there is an exit node choice to offer at all.
    readonly property bool offersExitNodes: tailscale.connected && (exitNodeOptions.length > 0
        || (tailscale.status?.locationCountries.length ?? 0) > 0 || tailscale.exitNode !== null || tailscale.automaticExitNode)

    // The menu items an Instantiator made, in order.
    function itemsOf(instantiator) {
        const items = [];
        for (let i = 0; i < instantiator.count; ++i) {
            items.push(instantiator.objectAt(i));
        }
        return items;
    }

    function copy(text) {
        clipboard.content = text;
    }

    KQuickControlsAddons.Clipboard {
        id: clipboard
    }

    Plasmoid.icon: Qt.resolvedUrl("../icons/iontail.svg")
    Plasmoid.status: tailscale.attention !== "" ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus

    // The small desktop card shows what the tooltip's lines would; its state
    // stays, as Plasma also reads it out as the widget's name.
    readonly property bool showsSummary: (compactRepresentationItem as CompactRepresentation)?.showsSummary ?? false

    toolTipMainText: tailscale.stateText
    toolTipSubText: {
        if (showsSummary) {
            return "";
        }
        const lines = [];
        if (tailscale.exitNode !== null) {
            lines.push(i18n("Exit node: %1", tailscale.exitNode.name));
        }
        if (tailscale.selfIp !== "") {
            lines.push(i18n("This device: %1", tailscale.selfIp));
        }
        if (tailscale.canToggle && Plasmoid.configuration.middleClickToggles) {
            lines.push(tailscale.running ? i18n("Middle-click to turn off") : i18n("Middle-click to turn on"));
        }
        return lines.join("\n");
    }

    // On the desktop, the smallest size the popup fits in place; smaller, the card.
    switchWidth: Kirigami.Units.gridUnit * 20
    switchHeight: Kirigami.Units.gridUnit * 20

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
        tailscale: root.tailscale
    }

    fullRepresentation: FullRepresentation {
        plasmoidItem: root
        tailscale: root.tailscale
    }

    // For Automatic, which is offered only when Tailscale has something to pick,
    // and for the warning's suggestion: read as the menu or the popup opens.
    // The accounts are read then too.
    onContextualActionsAboutToShow: {
        tailscale.readSuggestion();
        tailscale.readAccounts();
    }
    onExpandedChanged: {
        if (root.expanded) {
            tailscale.readSuggestion();
            tailscale.readAccounts();
            tailscale.readInbox();
        }
    }

    // The exit node choices are a section of the menu rather than a submenu:
    // Plasma's menus take a submenu only as a QMenu, which QML can't make.
    // Mullvad's many countries stay in the Exit nodes tab. Every item shows
    // Tailscale's choice, not the click, which only asks for it.
    PlasmaCore.ActionGroup {
        id: exitNodeGroup
    }

    Instantiator {
        id: exitNodeItems

        model: root.exitNodeIds === "" ? [] : root.exitNodeIds.split(" ")
        delegate: PlasmaCore.Action {
            required property string modelData
            readonly property var node: root.exitNodeOptions.find(option => option.id === modelData) ?? null

            text: node?.name ?? ""
            checkable: true
            checked: modelData === root.tailscale.exitNodeChoice.id
            enabled: root.tailscale.canChooseExitNode(modelData, node?.online ?? false)
            actionGroup: exitNodeGroup
            onTriggered: root.tailscale.chooseExitNode(modelData, node ? (node.ipv4 || node.ipv6) : "")
        }
        onObjectAdded: Qt.callLater(() => root.exitNodeActions = root.itemsOf(exitNodeItems))
        onObjectRemoved: Qt.callLater(() => root.exitNodeActions = root.itemsOf(exitNodeItems))
    }

    // Switching accounts is a section of the menu too, when there is more than one.
    PlasmaCore.ActionGroup {
        id: accountGroup
    }

    Instantiator {
        id: accountItems

        model: root.accountIds === "" ? [] : root.accountIds.split(" ")
        delegate: PlasmaCore.Action {
            required property string modelData
            readonly property var account: root.tailscale.accounts.find(other => other.id === modelData) ?? null

            text: account?.label ?? ""
            checkable: true
            checked: root.tailscale.currentAccount?.id === modelData
            enabled: !root.tailscale.busy
            actionGroup: accountGroup
            onTriggered: root.tailscale.switchAccount(modelData)
        }
        onObjectAdded: Qt.callLater(() => root.accountActions = root.itemsOf(accountItems))
        onObjectRemoved: Qt.callLater(() => root.accountActions = root.itemsOf(accountItems))
    }

    PlasmaCore.Action {
        id: accountSection
        isSeparator: true
        text: i18nc("@title:menu", "Account")
    }

    PlasmaCore.Action {
        id: accountEndSeparator
        isSeparator: true
    }

    PlasmaCore.Action {
        id: toggleAction
        text: root.tailscale.running ? i18n("Turn Tailscale off") : i18n("Turn Tailscale on")
        icon.name: "system-shutdown"
        enabled: root.tailscale.canToggle
        onTriggered: root.tailscale.setRunning(!root.tailscale.running)
    }

    PlasmaCore.Action {
        id: exitNodeSection
        isSeparator: true
        text: i18nc("@title:menu", "Exit node")
    }

    PlasmaCore.Action {
        id: noExitNodeAction
        text: i18nc("@option:radio no exit node", "None")
        checkable: true
        checked: root.tailscale.exitNodeChoice.id === ""
        enabled: !root.tailscale.busy
        actionGroup: exitNodeGroup
        onTriggered: root.tailscale.chooseNoExitNode()
    }

    PlasmaCore.Action {
        id: automaticAction
        text: root.tailscale.automaticPick
            ? i18nc("@option:radio %1 is the exit node Tailscale picked", "Automatic (%1)", root.tailscale.automaticPick.name)
            : i18nc("@option:radio", "Automatic")
        checkable: true
        checked: root.tailscale.exitNodeChoice.id === "auto"
        enabled: !root.tailscale.busy && root.tailscale.canUseAutomatic
        actionGroup: exitNodeGroup
        onTriggered: root.tailscale.chooseAutomaticExitNode()
    }

    // A Mullvad server in use isn't among the menu's choices, but the menu says so.
    PlasmaCore.Action {
        id: locatedExitNodeAction
        text: i18nc("@option:radio %1 is an exit node, %2 its country", "%1 (%2)", root.tailscale.exitNode?.name ?? "", root.tailscale.exitNode?.place ?? "")
        checkable: true
        checked: root.tailscale.exitNode !== null && root.tailscale.exitNodeChoice.id === root.tailscale.exitNode.id
        actionGroup: exitNodeGroup
        onTriggered: root.tailscale.chooseExitNode(root.tailscale.exitNode?.id ?? "",
                                                   root.tailscale.exitNode ? (root.tailscale.exitNode.ipv4 || root.tailscale.exitNode.ipv6) : "")
    }

    PlasmaCore.Action {
        id: allowLanAction
        text: i18nc("@option:check", "Allow local network access")
        checkable: true
        checked: root.tailscale.prefs?.allowLanAccess ?? false
        enabled: !root.tailscale.busy && root.tailscale.prefs !== null
        onTriggered: root.tailscale.setAllowLanAccess(allowLanAction.checked)
    }

    PlasmaCore.Action {
        id: separatorAction
        isSeparator: true
    }

    PlasmaCore.Action {
        id: copyIpAction
        text: i18n("Copy this device’s IP")
        icon.name: "edit-copy"
        onTriggered: root.copy(root.tailscale.selfIp)
    }

    PlasmaCore.Action {
        id: lastSeparatorAction
        isSeparator: true
    }

    PlasmaCore.Action {
        id: adminConsoleAction
        text: i18n("Admin console")
        icon.name: "internet-services"
        onTriggered: Qt.openUrlExternally(root.tailscale.adminConsole)
    }

    // Only the actions that apply now, rather than hiding the rest with `visible`:
    // the ⋮ menu mirrors these actions, and mirroring a hidden one disables it for
    // good, as Plasma's menu item copies its enabled state back into the action.
    Plasmoid.contextualActions: (offersToggle ? [toggleAction] : [])
        .concat(offersExitNodes ? [exitNodeSection, noExitNodeAction, automaticAction] : [])
        .concat(offersExitNodes ? exitNodeActions : [])
        .concat(offersExitNodes && showsLocatedExitNode ? [locatedExitNodeAction] : [])
        .concat(offersExitNodes ? [allowLanAction, separatorAction] : [])
        .concat(offersAccounts ? [accountSection].concat(accountActions, [accountEndSeparator]) : [])
        .concat(tailscale.selfIp !== "" ? [copyIpAction, lastSeparatorAction] : [])
        .concat([adminConsoleAction])
}
