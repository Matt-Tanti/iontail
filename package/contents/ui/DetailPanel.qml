import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A darker box of facts about a device: the rows given as its children, in a
// column, such as DetailRows and AddressRows.
Panel {
    default property alias rows: column.data

    implicitHeight: column.implicitHeight + Kirigami.Units.smallSpacing * 2

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        anchors.leftMargin: Kirigami.Units.largeSpacing
        spacing: 0
    }
}
