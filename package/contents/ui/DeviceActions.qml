import QtQuick
import QtQuick.Dialogs
import QtCore
import org.kde.plasma.plasmoid
import "ssh.js" as Ssh
import "status.js" as Status

// What can be done to another device, and what it last reported: pinging it,
// sending it files and logging in to it over SSH. The Devices and Sharing tabs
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

    // How to log in to each device over SSH, by device: {user, port, key}. The key
    // is a file's path, which only SSH opens, or "" to leave the choice to SSH.
    readonly property var sshLogins: Ssh.parseLogins(Plasmoid.configuration.sshLogins)
    // The SSH form, kept here for the same reason as the reports.
    readonly property alias sshDraft: draft
    // Why SSH last couldn't start: {id, text}, or null.
    property var sshProblem: null

    QtObject {
        id: draft

        // The device the form is open for, or "".
        property string deviceId: ""
        property string user: ""
        property string port: ""
        property string key: ""
        // Until the form has taken the focus.
        property bool opening: false
        readonly property bool valid: user.trim() !== "" && Status.isPort(port)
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
        const paths = urls.map(Status.localPath);
        if (paths.includes("")) {
            setAction(id, "send", false, i18nc("@info", "Only files on this computer can be sent."), true);
            return;
        }
        setAction(id, "send", true, i18ncp("@info", "Sending %1 file…", "Sending %1 files…", paths.length), false);
        tailscale.sendFiles(paths, host,
            problem => setAction(id, "send", false, problem || i18ncp("@info", "Sent %1 file.", "Sent %1 files.", paths.length), problem !== ""),
            () => sendFiles(id, host, urls, name));
    }

    // Opens a terminal logged in to a device; the first time, asks how to log in.
    function ssh(id, name, address) {
        if (sshLogins[id]) {
            openSsh(id, name, address, sshLogins[id]);
        } else {
            editSsh(id, name);
        }
    }

    function openSsh(id, name, address, login) {
        sshProblem = null;
        const command = Ssh.terminalCommand(Ssh.loginCommand(name, address, login), i18nc("@info:shell", "Press Enter to close."));
        tailscale.run(command, (code, stdout) => {
            if (code !== 0) {
                sshProblem = {id: id, text: i18nc("@info %1 is a program", "Couldn’t open %1. Choose a terminal in System Settings › Default Applications.", stdout.trim())};
            }
        });
    }

    // Opens the form with the saved login, or else with what SSH would use.
    function editSsh(id, name) {
        if (sshLogins[id]) {
            openSshForm(id, sshLogins[id]);
            return;
        }
        sshProblem = null;
        tailscale.run(Ssh.settingsCommand(name), (code, stdout, stderr) => {
            if (code === 0) {
                openSshForm(id, Object.assign({key: ""}, Ssh.parseSettings(stdout)));
            } else {
                sshProblem = {id: id, text: code === 127 ? i18nc("@info", "SSH isn’t installed. Install the OpenSSH client from your distribution.")
                    : i18nc("@info %1 is SSH's error", "SSH can’t read its settings: %1", stderr.trim())};
            }
        });
    }

    function openSshForm(id, login) {
        draft.user = login.user;
        draft.port = login.port;
        draft.key = login.key;
        draft.opening = true;
        draft.deviceId = id;
    }

    function closeSshForm() {
        draft.deviceId = "";
    }

    // Saves what the form says, and logs in with it.
    function connectSsh(name, address) {
        const id = draft.deviceId;
        const login = {user: draft.user.trim(), port: draft.port, key: draft.key};
        Plasmoid.configuration.sshLogins = JSON.stringify(Object.assign({}, sshLogins, {[id]: login}));
        closeSshForm();
        openSsh(id, name, address, login);
    }

    function chooseSshKey(name) {
        keyDialog.deviceName = name;
        keyDialog.open();
    }

    FileDialog {
        id: keyDialog

        property string deviceName: ""

        title: i18nc("@title:window", "Choose a Private Key for %1", deviceName)
        currentFolder: StandardPaths.writableLocation(StandardPaths.HomeLocation) + "/.ssh"
        onAccepted: draft.key = Status.localPath(selectedFile)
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
