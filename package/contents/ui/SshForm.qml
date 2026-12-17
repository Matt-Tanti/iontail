import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "status.js" as Status

// How to log in to a device over SSH, asked the first time and whenever the
// user edits it. What is typed is kept in DeviceActions, because the form is
// rebuilt whenever the device's row moves.
GridLayout {
    id: form

    required property DeviceActions deviceActions
    required property string deviceName
    // Whether the device can be reached now.
    required property bool online

    readonly property var draft: deviceActions.sshDraft
    readonly property bool canConnect: online && draft.valid

    signal connectRequested()
    signal cancelled()

    function submit() {
        if (canConnect) {
            connectRequested();
        }
    }

    // Only as it opens: a rebuilt form would take the focus from the search.
    onVisibleChanged: {
        if (visible && draft.opening) {
            draft.opening = false;
            userField.forceActiveFocus();
            userField.selectAll();
        }
    }

    Keys.onEscapePressed: cancelled()

    columns: 2
    columnSpacing: Kirigami.Units.largeSpacing
    rowSpacing: Kirigami.Units.smallSpacing

    Kirigami.Separator {
        Layout.columnSpan: 2
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
    }

    PlasmaComponents3.Label {
        Layout.columnSpan: 2
        Layout.fillWidth: true
        text: i18nc("@title:group %1 is a device", "SSH to %1", form.deviceName)
        textFormat: Text.PlainText
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }

    PlasmaComponents3.Label {
        text: i18nc("@label:textbox", "User")
        color: Kirigami.Theme.disabledTextColor
    }
    PlasmaComponents3.TextField {
        id: userField
        Layout.fillWidth: true
        text: form.draft.user
        Accessible.name: i18nc("@label:textbox", "User")
        onTextEdited: form.draft.user = text
        onAccepted: form.submit()
    }

    PlasmaComponents3.Label {
        text: i18nc("@label:textbox", "Port")
        color: Kirigami.Theme.disabledTextColor
    }
    PlasmaComponents3.TextField {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 5
        text: form.draft.port
        inputMethodHints: Qt.ImhDigitsOnly
        validator: RegularExpressionValidator {
            regularExpression: /[0-9]{0,5}/
        }
        Accessible.name: i18nc("@label:textbox", "Port")
        onTextEdited: form.draft.port = text
        onAccepted: form.submit()
    }

    PlasmaComponents3.Label {
        text: i18nc("@label SSH key", "Key")
        color: Kirigami.Theme.disabledTextColor
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: form.draft.key === "" ? i18nc("@info SSH key", "Automatic")
                : Status.tildePath(form.draft.key, Status.localPath(StandardPaths.writableLocation(StandardPaths.HomeLocation)))
            textFormat: Text.PlainText
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }
        IconButton {
            visible: form.draft.key !== ""
            text: i18nc("@action:button SSH key", "Use Automatic")
            icon.name: "dialog-close"
            onClicked: form.draft.key = ""
        }
        PlasmaComponents3.Button {
            text: i18nc("@action:button", "Choose…")
            Accessible.description: i18nc("@label SSH key", "Key")
            onClicked: form.deviceActions.chooseSshKey(form.deviceName)
        }
    }

    RowLayout {
        Layout.columnSpan: 2
        Layout.alignment: Qt.AlignRight
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Button {
            text: i18nc("@action:button", "Cancel")
            onClicked: form.cancelled()
        }
        PlasmaComponents3.Button {
            text: i18nc("@action:button", "Connect")
            icon.name: "utilities-terminal"
            enabled: form.canConnect
            onClicked: form.submit()
        }
    }
}
