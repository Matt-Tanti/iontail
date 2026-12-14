import QtQuick

// How traffic reaches a device, in words: "direct", "relay “fra”" or "idle".
QtObject {
    property bool active
    property bool direct
    property bool peerRelay
    property string relay
    // For the start of a line, such as a value in a device's details.
    property bool capitalized: false

    readonly property string text: {
        if (!active) {
            return capitalized ? i18nc("@info no recent traffic with the device", "Idle")
                               : i18nc("@info no recent traffic with the device", "idle");
        }
        if (direct) {
            return capitalized ? i18nc("@info traffic goes straight to the device", "Direct")
                               : i18nc("@info traffic goes straight to the device", "direct");
        }
        if (peerRelay) {
            return capitalized ? i18nc("@info", "Peer relay") : i18nc("@info", "peer relay");
        }
        if (relay !== "") {
            return capitalized ? i18nc("@info %1 is a relay region code", "Relay “%1”", relay)
                               : i18nc("@info %1 is a relay region code", "relay “%1”", relay);
        }
        return capitalized ? i18nc("@info", "Relayed") : i18nc("@info", "relayed");
    }
}
