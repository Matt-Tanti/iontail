import QtQuick

// When a device's key expires, in words: "Expires 01/03/2027", "Disabled" or
// "Expired", and, as a sentence about this device, "Key expires in 143 days".
QtObject {
    // In milliseconds; 0 when expiry is disabled.
    property real keyExpiry
    property bool expired
    property real now: Date.now()

    readonly property bool past: expired || (keyExpiry > 0 && keyExpiry < now)
    readonly property string text: {
        if (expired) {
            return i18nc("@info key expiry", "Expired");
        }
        if (keyExpiry === 0) {
            return i18nc("@info key expiry", "Disabled");
        }
        const date = new Date(keyExpiry).toLocaleDateString(Qt.locale(), Locale.ShortFormat);
        return past ? i18nc("@info key expiry", "Expired %1", date) : i18nc("@info key expiry", "Expires %1", date);
    }
    readonly property string sentence: {
        if (past) {
            return i18nc("@info", "Key expired");
        }
        if (keyExpiry === 0) {
            return i18nc("@info", "Key expiry is disabled");
        }
        const days = Math.ceil((keyExpiry - now) / 86400000);
        return i18ncp("@info", "Key expires in %1 day", "Key expires in %1 days", days);
    }
}
