import QtQuick

// How long ago a moment was, rounded the way people say it, as a whole phrase
// for translators: "last seen 3 weeks ago", "Checked 5 minutes ago". The exact
// time is for details.
QtObject {
    // In milliseconds.
    property real time
    property real now: Date.now()
    // Which phrase: "seen" for a device, "checked" for a check.
    property string kind: "seen"

    // [unit, count], the unit one of "now", "minute", "hour", "day", "week", "month".
    readonly property var amount: {
        const minutes = Math.round((now - time) / 60000);
        if (minutes < 1) {
            return ["now", 0];
        }
        if (minutes < 60) {
            return ["minute", minutes];
        }
        const hours = Math.round(minutes / 60);
        if (hours < 24) {
            return ["hour", hours];
        }
        const days = Math.round(hours / 24);
        if (days < 14) {
            return ["day", days];
        }
        const weeks = Math.round(days / 7);
        return weeks < 9 ? ["week", weeks] : ["month", Math.round(days / 30)];
    }

    readonly property string text: {
        const [unit, n] = amount;
        if (kind === "checked") {
            switch (unit) {
            case "now": return i18nc("@info", "Checked just now");
            case "minute": return i18ncp("@info", "Checked %1 minute ago", "Checked %1 minutes ago", n);
            case "hour": return i18ncp("@info", "Checked %1 hour ago", "Checked %1 hours ago", n);
            case "day": return i18ncp("@info", "Checked %1 day ago", "Checked %1 days ago", n);
            case "week": return i18ncp("@info", "Checked %1 week ago", "Checked %1 weeks ago", n);
            }
            return i18ncp("@info", "Checked %1 month ago", "Checked %1 months ago", n);
        }
        switch (unit) {
        case "now": return i18nc("@info", "last seen just now");
        case "minute": return i18ncp("@info", "last seen %1 minute ago", "last seen %1 minutes ago", n);
        case "hour": return i18ncp("@info", "last seen %1 hour ago", "last seen %1 hours ago", n);
        case "day": return i18ncp("@info", "last seen %1 day ago", "last seen %1 days ago", n);
        case "week": return i18ncp("@info", "last seen %1 week ago", "last seen %1 weeks ago", n);
        }
        return i18ncp("@info", "last seen %1 month ago", "last seen %1 months ago", n);
    }
}
