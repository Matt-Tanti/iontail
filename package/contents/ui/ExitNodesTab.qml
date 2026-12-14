pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt.labs.qmlmodels
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "status.js" as Status

// Where internet traffic leaves the tailnet: the exit node in use, whether the
// local network stays reachable meanwhile, and the choice of exit node. All of
// it scrolls, so a small widget still shows every choice.
SectionedList {
    id: exitNodes

    required property Tailscale tailscale

    readonly property var exitNode: tailscale.exitNode
    readonly property bool automatic: tailscale.prefs?.automaticExitNode ?? false
    readonly property var options: tailscale.status?.exitNodeOptions ?? []
    // Mullvad's servers, by country and city.
    readonly property var countries: tailscale.status?.locationCountries ?? []
    // The country whose cities are shown, one at a time; null, which no country's
    // key can be, when none is.
    property var openCountry: null
    // The country whose cities should scroll into view once laid out.
    property var revealCountry: null

    // The model holds plain values, so a row can't outlive the node it shows.
    // Own exit nodes and countries share one set of keys, as one model needs.
    function toRow(node) {
        return {
            kind: "node",
            key: "",
            serverCount: 0,
            inUse: false,
            nodeId: node?.id ?? "",
            name: node?.name ?? "",
            address: node ? (node.ipv4 || node.ipv6) : "",
            online: node?.online ?? false,
            active: node?.active ?? false,
            direct: node?.direct ?? false,
            peerRelay: node?.peerRelay ?? false,
            relay: node?.relay ?? "",
            place: node?.place ?? "",
        };
    }

    function toCountryRow(country) {
        return Object.assign(toRow(null), {
            kind: "country",
            key: country.code,
            name: country.name,
            serverCount: country.nodes.length,
            inUse: country.nodes.some(node => node.id === exitNode?.id),
        });
    }

    // A country's choices: its top-ranked server, then the best in each city.
    function choicesFor(code) {
        const country = countries.find(other => other.code === code);
        if (!country) {
            return [];
        }
        const choice = (title, subtitle, nodes) => {
            const best = Status.bestNode(nodes);
            return {
                key: best ? (best.ipv4 || best.ipv6) : "",
                title: title || i18nc("@info a place without a name", "Unnamed"),
                subtitle: best ? subtitle : i18nc("@info", "All servers offline"),
                checked: false,
                enabled: !tailscale.busy && best !== null,
                // Its best server already carries the traffic.
                current: best !== null && best.id === exitNode?.id,
            };
        };
        const cities = country.cities.map(city => Object.assign(
            choice(city.name, i18ncp("@info", "%1 server", "%1 servers", city.nodes.length), city.nodes),
            {checked: !automatic && city.nodes.some(node => node.id === exitNode?.id)}));
        // As in Tailscale's own list, only a country of several cities gets this.
        return country.cities.length > 1
            ? [choice(i18nc("@option:radio", "Best in country"), i18nc("@info", "Tailscale’s top-ranked server"), country.nodes)].concat(cities)
            : cities;
    }

    onVisibleChanged: {
        if (visible) {
            tailscale.readSuggestion();
        }
    }

    sections: [
        {id: "exit-own", rows: options.map(toRow),
         title: i18nc("@title:group section name · number of exit nodes", "%1 · %2", i18nc("@title:group", "Your tailnet"), options.length)},
        {id: "exit-mullvad", rows: countries.map(toCountryRow),
         title: i18nc("@title:group section name · number of countries", "%1 · %2", i18nc("@title:group", "Mullvad"),
                      i18ncp("@title:group", "%1 country", "%1 countries", countries.length))},
    ]
    blankRow: toRow(null)
    delegateRole: "kind"

    header: ColumnLayout {
        width: parent?.width ?? 0
        spacing: Kirigami.Units.smallSpacing

        InfoTile {
            Layout.fillWidth: true
            visible: exitNodes.exitNode !== null
            iconName: "globe-symbolic"
            title: i18nc("@info", "Traffic goes through %1", exitNodes.exitNode?.name ?? "")
            subtitle: current.line

            PlasmaComponents3.Button {
                text: i18nc("@action:button", "Stop using")
                enabled: !exitNodes.tailscale.busy
                onClicked: exitNodes.tailscale.stopExitNode()
            }

            ConnectionText {
                id: current
                online: exitNodes.exitNode?.online ?? false
                active: exitNodes.exitNode?.active ?? false
                direct: exitNodes.exitNode?.direct ?? false
                peerRelay: exitNodes.exitNode?.peerRelay ?? false
                relay: exitNodes.exitNode?.relay ?? ""
                place: exitNodes.exitNode?.place ?? ""
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: exitNodes.tailscale.exitNodeBlocked
            type: Kirigami.MessageType.Warning
            text: i18nc("@info", "No exit node is available to pick, so Tailscale blocks internet traffic. Choose an exit node, or None.")
        }

        SwitchRow {
            Layout.fillWidth: true
            text: i18nc("@option:check", "Allow local network access")
            subtitle: i18nc("@info", "Printers and devices on your LAN stay reachable")
            on: exitNodes.tailscale.prefs?.allowLanAccess ?? false
            busy: exitNodes.tailscale.busy || exitNodes.tailscale.prefs === null
            onToggled: exitNodes.tailscale.setAllowLanAccess(checked)
        }

        ChoiceRow {
            readonly property bool canPick: exitNodes.tailscale.suggestedExitNodeId !== ""

            Layout.fillWidth: true
            text: i18nc("@option:radio", "Automatic")
            subtitle: {
                if (exitNodes.automatic && exitNodes.exitNode) {
                    return i18nc("@info", "Tailscale picks the best exit node · now %1", exitNodes.exitNode.name);
                }
                return checked || canPick ? i18nc("@info", "Tailscale picks the best exit node")
                                          : i18nc("@info", "No exit node is available to pick");
            }
            checked: exitNodes.automatic
            // With nothing to pick, Tailscale would block internet traffic instead.
            enabled: !exitNodes.tailscale.busy && (checked || canPick)
            onClicked: {
                if (!checked) {
                    exitNodes.tailscale.useAutomaticExitNode();
                }
            }
        }

        ChoiceRow {
            Layout.fillWidth: true
            text: i18nc("@option:radio no exit node", "None")
            subtitle: i18nc("@info", "Use your own internet connection")
            checked: !exitNodes.automatic && exitNodes.exitNode === null
            enabled: !exitNodes.tailscale.busy
            onClicked: {
                if (!checked) {
                    exitNodes.tailscale.stopExitNode();
                }
            }
        }
    }

    delegate: DelegateChooser {
        role: "kind"

        DelegateChoice {
            roleValue: "node"

            ChoiceRow {
                id: option

                required property string nodeId
                required property string name
                required property string address
                required property bool online
                required property bool active
                required property bool direct
                required property bool peerRelay
                required property string relay
                required property string place

                // A collapsed section keeps one empty row so that its header stays.
                visible: nodeId !== ""
                height: nodeId !== "" ? implicitHeight : 0
                width: ListView.view.width
                text: name
                subtitle: path.line
                badge: nodeId !== "" && nodeId === exitNodes.tailscale.suggestedExitNodeId ? i18nc("@info the exit node Tailscale suggests", "Suggested") : ""
                checked: !exitNodes.automatic && nodeId === exitNodes.exitNode?.id
                // An offline exit node would block all internet traffic.
                enabled: !exitNodes.tailscale.busy && (online || checked)
                onClicked: {
                    if (!checked) {
                        exitNodes.tailscale.useExitNode(address);
                    }
                }

                ConnectionText {
                    id: path
                    online: option.online
                    active: option.active
                    direct: option.direct
                    peerRelay: option.peerRelay
                    relay: option.relay
                    place: option.place
                }
            }
        }
        DelegateChoice {
            roleValue: "country"

            ChoiceGroup {
                id: country

                required property int index
                required property string key
                required property string name
                required property int serverCount
                required property bool inUse

                width: ListView.view.width
                code: key
                title: name
                subtitle: inUse ? i18ncp("@info", "%1 server · in use", "%1 servers · in use", serverCount)
                                : i18ncp("@info", "%1 server", "%1 servers", serverCount)
                expanded: exitNodes.openCountry === key
                choices: exitNodes.choicesFor(key)
                onToggled: {
                    exitNodes.openCountry = expanded ? null : key;
                    exitNodes.revealCountry = exitNodes.openCountry;
                }
                onChosen: address => exitNodes.tailscale.useExitNode(address)
                // The cities have their height only now, not when the country is clicked.
                onHeightChanged: {
                    if (expanded && key === exitNodes.revealCountry) {
                        exitNodes.revealCountry = null;
                        exitNodes.reveal(country, index);
                    }
                }
            }
        }
    }
}
