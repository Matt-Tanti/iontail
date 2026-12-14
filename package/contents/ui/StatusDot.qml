import QtQuick
import org.kde.kirigami as Kirigami

// A small round dot whose colour gives a state, such as online or connected.
Rectangle {
    implicitWidth: Kirigami.Units.smallSpacing * 2
    implicitHeight: implicitWidth
    radius: width / 2
}
