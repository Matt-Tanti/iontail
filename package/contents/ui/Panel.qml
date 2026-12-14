import QtQuick
import org.kde.kirigami as Kirigami

// The design's raised box, used by the tiles and the device details: a shade
// darker than the popup, with a thin border. Only a touch darker on a light
// theme, where more would grey out the text on it and hide the border.
Rectangle {
    readonly property bool darkTheme: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    radius: Kirigami.Units.cornerRadius
    color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, "black", darkTheme ? 0.18 : 0.03)
    border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.2)
}
