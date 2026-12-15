import QtQuick

// How traffic reaches a device, in words: "direct", "relay “fra”" or "idle",
// capitalized for the start of a line. `withPlace` adds where the device is
// ("Sweden · direct"), and `line` says that or that it's offline.
QtObject {
    // A device as status.js shapes it, or anything with its fields.
    property var node: null

    readonly property string text: words(false)
    readonly property string capitalizedText: words(true)
    readonly property string withPlace: node?.place ? i18nc("@info place · connection", "%1 · %2", node.place, text) : text
    readonly property string line: node?.online ? withPlace : i18nc("@info", "Offline")

    function words(capitalized: bool): string {
        if (!node?.active) {
            return capitalized ? i18nc("@info no recent traffic with the device", "Idle") : i18nc("@info no recent traffic with the device", "idle");
        }
        if (node.direct) {
            return capitalized ? i18nc("@info traffic goes straight to the device", "Direct") : i18nc("@info traffic goes straight to the device", "direct");
        }
        if (node.peerRelay) {
            return capitalized ? i18nc("@info", "Peer relay") : i18nc("@info", "peer relay");
        }
        if (node.relay) {
            return capitalized ? i18nc("@info %1 is a relay region code", "Relay “%1”", node.relay)
                : i18nc("@info %1 is a relay region code", "relay “%1”", node.relay);
        }
        return capitalized ? i18nc("@info", "Relayed") : i18nc("@info", "relayed");
    }
}
