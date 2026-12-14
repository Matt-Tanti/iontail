import QtQuick

// How traffic reaches a device, in words: "direct", "relay “fra”" or "idle",
// and the same for the start of a line, such as a value in a device's details.
QtObject {
    property bool active
    property bool direct
    property bool peerRelay
    property string relay

    readonly property string text: {
        if (!active) {
            return i18nc("@info no recent traffic with the device", "idle");
        }
        if (direct) {
            return i18nc("@info traffic goes straight to the device", "direct");
        }
        if (peerRelay) {
            return i18nc("@info", "peer relay");
        }
        return relay !== "" ? i18nc("@info %1 is a relay region code", "relay “%1”", relay) : i18nc("@info", "relayed");
    }
    readonly property string capitalizedText: {
        if (!active) {
            return i18nc("@info no recent traffic with the device", "Idle");
        }
        if (direct) {
            return i18nc("@info traffic goes straight to the device", "Direct");
        }
        if (peerRelay) {
            return i18nc("@info", "Peer relay");
        }
        return relay !== "" ? i18nc("@info %1 is a relay region code", "Relay “%1”", relay) : i18nc("@info", "Relayed");
    }
}
