import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A value with a button that edits it in place: a field with Save and Cancel,
// and a line under it with a hint, or why the text can't be saved. The field
// stays open until the change is made, showing why if it wasn't.
//
// Nothing here acts unless the editor is on screen, and focus goes back to the
// button only when the field had it: a hidden field or button that took focus
// would still take Space, typing and Enter.
ColumnLayout {
    id: editor

    property string caption
    // What is saved now, and what the field starts from.
    property string value
    // How the value reads when not editing, such as "None" for nothing.
    property string shownValue: value
    // The button that opens the field, such as "Rename…".
    property string editText
    property string hint
    // Why the text, as typed, can't be saved; "" when it can. Bound by the user
    // of the editor to its `text`.
    property string problem: ""
    // While a change is being made.
    property bool busy: false
    // A note under the value, such as a warning.
    property string note
    property bool noteIsWarning: false
    // Whether the field is open; start() and stop() change it.
    property bool editing: false
    // While Tailscale makes the change saved from the field.
    property bool saving: false
    // Why Tailscale refused the last save; cleared as the text changes.
    property string refusal: ""

    // Make the change, then call finish() with "" or why it failed.
    signal saved(string text)

    readonly property string text: field.text.trim()
    readonly property string shownProblem: refusal !== "" ? refusal : problem
    readonly property bool canSave: editing && visible && !busy && !saving && problem === "" && text !== value

    // Opens the field, with the value, or with `text` as a suggestion. Only
    // where it can be seen: an editor shown only while editing has itself to show.
    function start(text) {
        if (!(parent?.visible ?? false)) {
            return;
        }
        field.text = text ?? value;
        refusal = "";
        editing = true;
        field.forceActiveFocus();
        field.selectAll();
    }

    function stop() {
        if (!editing) {
            return;
        }
        const hadFocus = field.activeFocus;
        editing = false;
        saving = false;
        refusal = "";
        if (hadFocus) {
            if (editButton.visible) {
                editButton.forceActiveFocus();
            } else {
                field.focus = false;
            }
        }
    }

    function save() {
        if (canSave) {
            saving = true;
            saved(text);
        }
    }

    function finish(error) {
        saving = false;
        if (error === "") {
            stop();
        } else {
            refusal = error;
            Accessible.announce(error);
        }
    }

    onNoteChanged: {
        if (note !== "" && visible) {
            Accessible.announce(note);
        }
    }

    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing

    ActionRow {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.smallSpacing
        visible: !editor.editing
        caption: editor.caption
        title: editor.shownValue
        wrapTitle: true

        PlasmaComponents3.Button {
            id: editButton
            text: editor.editText
            enabled: !editor.busy
            Accessible.description: editor.caption
            onClicked: editor.start()
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.smallSpacing
        visible: !editor.editing && editor.note !== ""
        text: editor.note
        font: Kirigami.Theme.smallFont
        color: editor.noteIsWarning ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: editor.editing

        PlasmaComponents3.TextField {
            id: field
            Layout.fillWidth: true
            // Read-only, not disabled, while saving: a disabled field loses focus.
            readOnly: editor.saving
            Accessible.name: editor.caption
            Accessible.description: message.text
            onTextChanged: editor.refusal = ""
            onAccepted: editor.save()
            Keys.onEscapePressed: event => {
                if (editor.editing) {
                    editor.stop();
                } else {
                    event.accepted = false;
                }
            }
        }
        PlasmaComponents3.Button {
            text: i18nc("@action:button", "Save")
            enabled: editor.canSave
            onClicked: editor.save()
        }
        PlasmaComponents3.Button {
            text: i18nc("@action:button", "Cancel")
            onClicked: editor.stop()
        }
    }

    PlasmaComponents3.Label {
        id: message

        readonly property bool showsProblem: editor.shownProblem !== "" && (editor.text !== "" || editor.refusal !== "")

        Layout.fillWidth: true
        visible: editor.editing && text !== ""
        text: editor.saving ? i18nc("@info", "Saving…") : showsProblem ? editor.shownProblem : editor.hint
        textFormat: Text.PlainText
        font: Kirigami.Theme.smallFont
        color: showsProblem && !editor.saving ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
    }
}
