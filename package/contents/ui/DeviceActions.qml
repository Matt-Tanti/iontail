import QtQuick
import QtQuick.Dialogs
import "status.js" as Status

// What can be done to another device that takes a while, and what it last
// reported: pinging it and sending it files. The Devices tab and the Tools tab
// both use it, so a send started in one shows in the other.
Item {
    id: deviceActions

    required property Tailscale tailscale

    // What the actions last reported, by device: {working, report, failed}. Kept
    // here, apart from any view, because a device's details are rebuilt whenever
    // its row moves, which would lose a result or allow a second send meanwhile.
    property var actions: ({})
    // The last files sent, from either tab: {id, name}, or null.
    property var lastSend: null
    // Its report, while it is a send's and not since a ping's.
    readonly property var lastSendReport: {
        const action = deviceActions.lastSend ? deviceActions.actions[deviceActions.lastSend.id] : null;
        return action?.kind === "send" ? action : null;
    }

    function setAction(id, kind, working, report, failed) {
        deviceActions.actions = Object.assign({}, deviceActions.actions, {[id]: {kind: kind, working: working, report: report, failed: failed}});
    }

    function ping(id, address) {
        setAction(id, "ping", true, i18nc("@info", "Pinging…"), false);
        tailscale.ping(address, report => setAction(id, "ping", false, report || i18nc("@info", "No reply."), report === ""));
    }

    // Opens the file picker, or says why Taildrop won't take files to this device.
    // An unknown status (0) gets a try: Tailscale says what's wrong if anything is.
    function chooseFiles(id, host, name, taildropTarget) {
        const why = {
            4: i18nc("@info", "Taildrop is turned off for this tailnet."),
            5: i18nc("@info", "Files can be sent once the device is online."),
            7: i18nc("@info", "This device’s system can’t receive files."),
            9: i18nc("@info", "Taildrop only sends between devices of the same person, and not to or from tagged devices."),
        };
        if (taildropTarget !== 0 && taildropTarget !== 1) {
            setAction(id, "send", false, why[taildropTarget] ?? i18nc("@info", "Taildrop can’t send files to this device right now."), true);
            return;
        }
        fileDialog.target = {id: id, host: host, name: name};
        fileDialog.open();
    }

    // Sends files to one of the status's peers, by way of the file picker.
    function sendFilesTo(peer) {
        if (peer) {
            chooseFiles(peer.id, Status.hostOf(peer.ipv4, peer.ipv6), peer.name, peer.taildropTarget);
        }
    }

    function sendFiles(id, host, urls, name) {
        deviceActions.lastSend = {id: id, name: name};
        const files = urls.map(url => url.toString());
        if (!files.every(url => url.startsWith("file:///"))) {
            setAction(id, "send", false, i18nc("@info", "Only files on this computer can be sent."), true);
            return;
        }
        const paths = files.map(url => decodeURIComponent(url.slice("file://".length)));
        setAction(id, "send", true, i18ncp("@info", "Sending %1 file…", "Sending %1 files…", paths.length), false);
        tailscale.sendFiles(paths, host,
            problem => setAction(id, "send", false, problem || i18ncp("@info", "Sent %1 file.", "Sent %1 files.", paths.length), problem !== ""),
            () => sendFiles(id, host, urls, name));
    }

    FileDialog {
        id: fileDialog

        // The device the files go to: {id, host, name}.
        property var target: ({})

        title: i18nc("@title:window", "Send Files to %1", target.name ?? "")
        fileMode: FileDialog.OpenFiles
        onAccepted: deviceActions.sendFiles(target.id, target.host, selectedFiles, target.name)
    }
}
