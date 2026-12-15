import QtQuick

// The current time, moved on once a minute while running, for "last seen" and
// "expires in" wording. A view runs it only while it is shown.
Timer {
    property real now: Date.now()

    interval: 60000
    repeat: true
    triggeredOnStart: true
    onTriggered: now = Date.now()
}
