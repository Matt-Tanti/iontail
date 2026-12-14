import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras

PlasmaExtras.Representation {
    id: full

    required property PlasmoidItem plasmoidItem
    required property Tailscale tailscale

    Layout.minimumWidth: Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 10
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    Layout.preferredHeight: Kirigami.Units.gridUnit * 16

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
        }
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            visible: full.tailscale.loading || full.tailscale.backendState === "Starting"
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
                actionIcon: "edit-copy"
                actionText: i18n("Copy IP")
                onActionTriggered: {
                    full.plasmoidItem.copy(subtitle);
                    QQC2.ToolTip.show(i18n("Copied %1", subtitle), Kirigami.Units.humanMoment);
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
                actionVisible: false
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
