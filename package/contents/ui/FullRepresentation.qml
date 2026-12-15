pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras

PlasmaExtras.Representation {
    id: full

    required property PlasmoidItem plasmoidItem
    required property Tailscale tailscale

    // What to offer in states where there is nothing else to show.
    readonly property var placeholder: {
        if (tailscale.unreachable !== "") {
            return tailscale.cliMissing ? {
                icon: "dialog-error",
                explanation: "",
                actionText: i18n("Installation guide"),
                actionIcon: "internet-services",
                run: () => Qt.openUrlExternally("https://tailscale.com/download/linux"),
            } : {
                icon: "dialog-warning",
                explanation: "",
                command: "sudo " + tailscale.serviceCommand,
                actionText: i18n("Start service…"),
                actionIcon: "media-playback-start",
                run: () => tailscale.startService(),
            };
        }
        switch (tailscale.backendState) {
        case "Stopped":
            return {
                icon: "network-disconnect",
                explanation: i18n("Devices and exit nodes are unreachable."),
                actionText: i18n("Turn on"),
                actionIcon: "system-shutdown",
                run: () => tailscale.setRunning(true),
            };
        case "NeedsLogin":
            return {
                icon: "dialog-password",
                title: i18n("Log in to Tailscale"),
                explanation: tailscale.status?.self?.expired ? i18n("This device’s key expired.") : "",
                actionText: i18n("Log in…"),
                actionIcon: "go-next",
                run: () => tailscale.logIn(),
            };
        case "NeedsMachineAuth":
            return {
                icon: "clock",
                explanation: i18n("An admin of your tailnet needs to approve this device."),
                actionText: i18n("Admin console"),
                actionIcon: "internet-services",
                run: () => Qt.openUrlExternally(tailscale.adminConsole),
            };
        }
        return null;
    }

    Layout.minimumWidth: Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 10
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    // Fixed: the desktop and the popup resize the widget whenever this changes,
    // which would undo the size the user gave it. Each tab scrolls instead.
    Layout.preferredHeight: Kirigami.Units.gridUnit * 30
    // The design's gap between the header and the tiles.
    topPadding: Kirigami.Units.smallSpacing * 3

    header: PlasmaExtras.PlasmoidHeading {
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                source: Plasmoid.icon
                isMask: true
                color: full.tailscale.running ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing * 2

                    // Green when connected, orange when something needs attention.
                    StatusDot {
                        color: full.tailscale.needsAttention ? Kirigami.Theme.neutralTextColor
                            : full.tailscale.connected ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                    }
                    PlasmaExtras.Heading {
                        Layout.fillWidth: true
                        level: 4
                        text: full.tailscale.stateText
                        elide: Text.ElideRight
                    }
                }
                PlasmaComponents3.Label {
                    readonly property var status: full.tailscale.status

                    Layout.fillWidth: true
                    visible: full.tailscale.connected
                    text: status ? i18np("%2 · %3 of %1 device online", "%2 · %3 of %1 devices online",
                                         status.peers.length, status.tailnet, status.onlineCount) : ""
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                }
            }

            PlasmaComponents3.Switch {
                id: runningSwitch
                enabled: full.tailscale.canToggle
                Accessible.name: i18n("Tailscale")
                onToggled: full.tailscale.setRunning(checked)

                // Follows Tailscale, but keeps showing the request while it runs.
                Binding {
                    target: runningSwitch
                    property: "checked"
                    value: full.tailscale.running
                    when: !full.tailscale.busy
                    restoreMode: Binding.RestoreNone
                }

                PlasmaComponents3.ToolTip {
                    text: runningSwitch.checked ? i18n("Turn Tailscale off") : i18n("Turn Tailscale on")
                }
            }

            IconButton {
                id: menuButton
                icon.name: "overflow-menu"
                text: i18n("Menu")
                onClicked: {
                    // As for the right-click menu, for its Automatic and its accounts.
                    full.tailscale.readSuggestion();
                    full.tailscale.readAccounts();
                    actionsMenu.openRelative();
                }
            }
        }
    }

    // The ⋮ menu holds the same actions as the right-click menu.
    PlasmaExtras.Menu {
        id: actionsMenu
        visualParent: menuButton
        placement: PlasmaExtras.Menu.BottomPosedRightAlignedPopup
    }

    Instantiator {
        model: Plasmoid.contextualActions
        delegate: PlasmaExtras.MenuItem {
            required property PlasmaCore.Action modelData
            action: modelData
        }
        onObjectAdded: (index, object) => actionsMenu.addMenuItem(object)
        onObjectRemoved: (index, object) => actionsMenu.removeMenuItem(object)
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Loader {
            Layout.fillWidth: true
            active: full.tailscale.failure !== null
            visible: active

            sourceComponent: ColumnLayout {
                id: failureBlock

                readonly property var failure: full.tailscale.failure
                readonly property bool needsOperator: failure?.needsOperator ?? false

                spacing: Kirigami.Units.smallSpacing

                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    visible: true
                    type: Kirigami.MessageType.Error
                    // Tailscale's own words, except for the refusal the design explains.
                    text: failureBlock.needsOperator
                        ? i18n("<b>Changes need permission</b><br>Tailscale only accepts changes from its operator. Make your user the operator once:")
                        : failureBlock.failure?.text ?? ""
                    showCloseButton: true
                    // The close button hides the message; hiding the whole widget must not.
                    onVisibleChanged: {
                        if (!visible && parent && parent.visible) {
                            full.tailscale.failure = null;
                        }
                    }
                    actions: [
                        Kirigami.Action {
                            text: i18n("Grant now…")
                            icon.name: "dialog-password"
                            visible: failureBlock.needsOperator
                            enabled: !full.tailscale.busy
                            onTriggered: full.tailscale.grantOperator()
                        }
                    ]
                }
                CommandBox {
                    Layout.fillWidth: true
                    visible: failureBlock.needsOperator
                    command: "sudo " + full.tailscale.operatorCommand
                }
            }
        }

        // Pinging and sending files, for the Devices and Tools tabs alike. In the
        // popup's window, for its file picker; invisible, so it takes no room.
        DeviceActions {
            id: deviceActions
            visible: false
            tailscale: full.tailscale
        }

        // On any tab: traffic is blocked while it shows.
        ExitNodeWarning {
            Layout.fillWidth: true
            tailscale: full.tailscale
        }

        PlasmaComponents3.BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            visible: full.tailscale.loading || full.tailscale.backendState === "Starting"
        }

        PlasmaExtras.PlaceholderMessage {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: full.placeholder !== null
            iconName: full.placeholder?.icon ?? ""
            text: full.placeholder?.title ?? full.tailscale.stateText
            explanation: full.placeholder?.explanation ?? ""

            // Below the words, as in the design: the command that fixes it, then the action.
            CommandBox {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: parent.width
                visible: (full.placeholder?.command ?? "") !== ""
                command: full.placeholder?.command ?? ""
            }
            // Logged out, another account may be a way back in.
            Repeater {
                model: full.tailscale.backendState === "NeedsLogin" ? full.tailscale.accounts.filter(account => !account.selected) : []

                PlasmaComponents3.Button {
                    required property var modelData

                    Layout.alignment: Qt.AlignHCenter
                    text: i18nc("@action:button %1 is an account", "Switch to %1", modelData.label)
                    icon.name: "system-switch-user"
                    enabled: !full.tailscale.busy
                    onClicked: full.tailscale.switchAccount(modelData.id)
                }
            }
            PlasmaComponents3.Button {
                Layout.alignment: Qt.AlignHCenter
                text: full.placeholder?.actionText ?? ""
                icon.name: full.placeholder?.actionIcon ?? ""
                enabled: !full.tailscale.busy
                onClicked: full.placeholder.run()
            }
        }

        GridLayout {
            Layout.fillWidth: true
            // Explicit: a layout whose items fill their height fills its own too,
            // and the tiles would take the list's space.
            Layout.fillHeight: false
            visible: full.tailscale.connected
            columns: 2
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing

            InfoTile {
                Layout.fillWidth: true
                // Both tiles as tall as the taller one.
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                caption: i18n("This device")
                title: full.tailscale.status?.self?.name ?? ""
                subtitle: full.tailscale.selfIp
                monospace: true

                CopyButton {
                    value: full.tailscale.selfIp
                    text: i18nc("@action:button", "Copy this device’s IP")
                }
            }

            InfoTile {
                id: exitNodeTile

                readonly property var exitNode: full.tailscale.exitNode

                Layout.fillWidth: true
                // Both tiles as tall as the taller one.
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                caption: i18n("Exit node")
                // Automatic with nothing to pick blocks traffic, which "None" would hide.
                title: exitNode ? exitNode.name : full.tailscale.exitNodeBlocked ? i18nc("@option:radio", "Automatic") : i18n("None")
                titleColor: exitNode ? Kirigami.Theme.highlightColor
                    : full.tailscale.exitNodeBlocked ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                // Where traffic leaves, and how it gets there: "Sweden · direct".
                subtitle: exitNode ? exitNodePath.line : full.tailscale.exitNodeBlocked ? i18nc("@info", "Nothing to pick · traffic blocked") : ""

                ConnectionText {
                    id: exitNodePath
                    online: exitNodeTile.exitNode?.online ?? false
                    active: exitNodeTile.exitNode?.active ?? false
                    direct: exitNodeTile.exitNode?.direct ?? false
                    peerRelay: exitNodeTile.exitNode?.peerRelay ?? false
                    relay: exitNodeTile.exitNode?.relay ?? ""
                    place: exitNodeTile.exitNode?.place ?? ""
                }

                IconButton {
                    visible: full.tailscale.exitNode !== null
                    icon.name: "dialog-close"
                    text: i18n("Stop using exit node")
                    onClicked: full.tailscale.chooseNoExitNode()
                }
            }
        }

        Repeater {
            model: full.tailscale.connected ? (full.tailscale.status?.health ?? []) : []

            Kirigami.InlineMessage {
                required property string modelData

                Layout.fillWidth: true
                visible: true
                type: Kirigami.MessageType.Warning
                text: modelData
            }
        }

        PlasmaComponents3.TabBar {
            id: tabs
            Layout.fillWidth: true
            visible: full.tailscale.connected && count > 1

            // Set once the saved tab is open, so the tabs being added don't overwrite it.
            property bool restored: false

            // The tab the settings name, or else the one last used, kept to the tabs
            // there are: a setting from another version may name one that isn't.
            function openChosenTab(): void {
                const config = Plasmoid.configuration;
                const chosen = config.openTab >= 0 ? config.openTab : config.lastTab;
                setCurrentIndex(Math.max(0, Math.min(chosen, count - 1)));
            }

            Component.onCompleted: {
                openChosenTab();
                restored = true;
            }
            onCurrentIndexChanged: {
                if (restored) {
                    Plasmoid.configuration.lastTab = currentIndex;
                }
            }

            // Each time the widget opens, in the panel or the system tray, and when
            // the setting changes, the chosen tab; the last used stays as it is.
            Connections {
                target: full.plasmoidItem
                function onExpandedChanged(): void {
                    if (full.plasmoidItem.expanded && Plasmoid.configuration.openTab >= 0) {
                        tabs.openChosenTab();
                    }
                }
            }
            Connections {
                target: Plasmoid.configuration
                function onValueChanged(key: string): void {
                    if (key === "openTab" && Plasmoid.configuration.openTab >= 0) {
                        tabs.openChosenTab();
                    }
                }
            }

            PlasmaComponents3.TabButton {
                text: i18nc("@title:tab", "Devices")
            }
            PlasmaComponents3.TabButton {
                text: i18nc("@title:tab", "Exit nodes")
            }
            PlasmaComponents3.TabButton {
                text: i18nc("@title:tab", "This device")
            }
            PlasmaComponents3.TabButton {
                readonly property int waiting: full.tailscale.waitingFiles.length

                // Files waiting are worth a look before the tab is opened.
                text: waiting > 0 ? i18nc("@title:tab %1 is a number of files received", "Tools · %1", waiting) : i18nc("@title:tab", "Tools")
            }
        }

        // Each tab scrolls on its own; the widget's height is the limit.
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: full.tailscale.connected
            currentIndex: tabs.currentIndex

            DevicesTab {
                tailscale: full.tailscale
                deviceActions: deviceActions
            }
            ExitNodesTab {
                tailscale: full.tailscale
            }
            ThisDeviceTab {
                tailscale: full.tailscale
            }
            ToolsTab {
                tailscale: full.tailscale
                deviceActions: deviceActions
            }
        }

        Item {
            Layout.fillHeight: true
            visible: full.placeholder === null && !full.tailscale.connected
        }
    }
}
