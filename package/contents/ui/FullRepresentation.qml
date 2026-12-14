pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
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
                explanation: tailscale.unreachable,
                actionText: i18n("Start service…"),
                actionIcon: "media-playback-start",
                run: () => tailscale.startService(),
            };
        }
        switch (tailscale.backendState) {
        case "Stopped":
            return {
                icon: "network-disconnect",
                explanation: "",
                actionText: i18n("Turn on"),
                actionIcon: "system-shutdown",
                run: () => tailscale.setRunning(true),
            };
        case "NeedsLogin":
            return {
                icon: "dialog-password",
                explanation: "",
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

                PlasmaExtras.Heading {
                    Layout.fillWidth: true
                    level: 4
                    text: full.tailscale.stateText
                    elide: Text.ElideRight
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

            PlasmaComponents3.ToolButton {
                id: menuButton
                icon.name: "overflow-menu"
                text: i18n("Menu")
                display: QQC2.AbstractButton.IconOnly
                onClicked: actionsMenu.openRelative()

                PlasmaComponents3.ToolTip {
                    text: menuButton.text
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
        spacing: Kirigami.Units.smallSpacing

        Loader {
            Layout.fillWidth: true
            active: full.tailscale.failure !== null
            visible: active

            sourceComponent: Kirigami.InlineMessage {
                id: failureMessage

                readonly property var failure: full.tailscale.failure

                visible: true
                type: Kirigami.MessageType.Error
                text: failure ? failure.text : ""
                showCloseButton: true
                // The close button hides the message; hiding the whole widget must not.
                onVisibleChanged: {
                    if (!visible && parent && parent.visible) {
                        full.tailscale.failure = null;
                    }
                }
                actions: [
                    Kirigami.Action {
                        text: i18n("Grant permission…")
                        icon.name: "dialog-password"
                        visible: failureMessage.failure?.needsOperator ?? false
                        enabled: !full.tailscale.busy
                        onTriggered: full.tailscale.grantOperator()
                    },
                    Kirigami.Action {
                        text: i18n("Copy command")
                        icon.name: "edit-copy"
                        visible: failureMessage.failure?.needsOperator ?? false
                        onTriggered: full.plasmoidItem.copy("sudo " + full.tailscale.operatorCommand)
                    }
                ]
            }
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
            text: full.tailscale.stateText
            explanation: full.placeholder?.explanation ?? ""
            helpfulAction: QQC2.Action {
                text: full.placeholder?.actionText ?? ""
                icon.name: full.placeholder?.actionIcon ?? ""
                enabled: !full.tailscale.busy
                onTriggered: full.placeholder.run()
            }
        }

        GridLayout {
            Layout.fillWidth: true
            visible: full.tailscale.connected
            columns: 2
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            InfoTile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                caption: i18n("This device")
                title: full.tailscale.status?.self?.name ?? ""
                subtitle: full.tailscale.selfIp

                CopyButton {
                    value: full.tailscale.selfIp
                    text: i18nc("@action:button", "Copy this device’s IP")
                }
            }

            InfoTile {
                readonly property var exitNode: full.tailscale.exitNode

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                caption: i18n("Exit node")
                title: exitNode ? exitNode.name : i18n("None")
                titleColor: exitNode ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                subtitle: exitNode ? (exitNode.online ? exitNode.ipv4 : i18n("Offline")) : ""

                PlasmaComponents3.ToolButton {
                    id: stopExitNodeButton
                    visible: full.tailscale.exitNode !== null
                    icon.name: "dialog-close"
                    text: i18n("Stop using exit node")
                    display: QQC2.AbstractButton.IconOnly
                    onClicked: full.tailscale.stopExitNode()

                    PlasmaComponents3.ToolTip {
                        text: stopExitNodeButton.text
                    }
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

            PlasmaComponents3.TabButton {
                text: i18nc("@title:tab", "Devices")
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
            }
        }

        Item {
            Layout.fillHeight: true
            visible: full.placeholder === null && !full.tailscale.connected
        }
    }
}
