import QtQuick
import org.kde.plasma.plasma5support as P5Support
import "status.js" as Status

// The widget's only link to Tailscale. It reads state through the CLI, refreshes
// whenever tailscaled announces a change on its IPN bus, and runs commands.
Item {
    id: tailscale

    // Parsed `tailscale status --json`; null until the first read succeeds.
    property var status: null
    // Why status can't be read (CLI missing or tailscaled down); empty when it can.
    property string unreachable: ""
    property bool cliMissing: false
    // The last command that failed: {text}; null when none.
    property var failure: null
    // True from the start of a command until the status read that shows its result.
    property bool busy: false

    readonly property string adminConsole: "https://login.tailscale.com/admin/machines"

    readonly property string backendState: status?.backendState ?? ""
    readonly property bool loading: status === null && unreachable === ""
    readonly property bool connected: backendState === "Running"
    readonly property bool running: connected || backendState === "Starting"
    readonly property bool canToggle: !busy && ["Running", "Starting", "Stopped"].includes(backendState)
    readonly property var exitNode: running && status ? status.exitNode : null
    readonly property string selfIp: status?.self?.ipv4 ?? ""
    readonly property string stateText: {
        if (unreachable !== "") {
            return cliMissing ? i18n("Tailscale isn't installed") : i18n("The Tailscale service isn't running");
        }
        switch (backendState) {
        case "Running": return i18n("Connected");
        case "Starting": return i18n("Connecting…");
        case "Stopped": return i18n("Tailscale is off");
        case "NeedsLogin": return i18n("Logged out");
        case "NeedsMachineAuth": return i18n("Waiting for approval");
        }
        return i18n("Loading…");
    }

    function refresh() {
        // Bus events come in bursts; one read covers the whole burst.
        refreshTimer.restart();
    }

    function setRunning(on) {
        act(on ? "tailscale up" : "tailscale down");
    }

    function stopExitNode() {
        act("tailscale set --exit-node=");
    }

    // Internals below.

    property bool watching: false
    property int runs: 0
    property var callbacks: ({})

    function act(command) {
        busy = true;
        failure = null;
        run(command, (code, stdout, stderr) => {
            if (code !== 0) {
                failure = toFailure(stdout, stderr);
            }
            read(() => busy = false);
        });
    }

    function toFailure(stdout, stderr) {
        return {text: (stderr || stdout).trim()};
    }

    function read(done) {
        run("tailscale status --json", (code, stdout, stderr) => {
            readStatus(code, stdout, stderr);
            if (done) {
                done();
            }
        });
    }

    function readStatus(code, stdout, stderr) {
        if (code !== 0) {
            status = null;
            cliMissing = code === 127;
            unreachable = (stderr || stdout).trim() || i18n("“tailscale status” failed with exit code %1.", code);
            return;
        }
        status = Status.parseStatus(stdout);
        unreachable = "";
        cliMissing = false;
    }

    function watch() {
        if (watching) {
            return;
        }
        watching = true;
        // Blocks until tailscaled reports one change, then exits.
        run("tailscale debug watch-ipn --count=1", code => {
            watching = false;
            refresh();
            if (code === 0) {
                watch();
            } else {
                rewatch.start();
            }
        });
    }

    function reconnect() {
        rewatch.stop();
        watch();
        refresh();
    }

    function run(command, done) {
        // A unique source name per run: the engine replays a finished source's
        // old output if the same name connects again within a few milliseconds.
        const source = `${command} # ${++runs}`;
        callbacks[source] = done;
        executable.connectSource(source);
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const done = tailscale.callbacks[source];
            delete tailscale.callbacks[source];
            done(data["exit code"], data.stdout, data.stderr);
        }
    }

    Timer {
        id: refreshTimer
        interval: 200
        onTriggered: tailscale.read()
    }

    // The watcher fails while tailscaled is down; try again until it is back.
    Timer {
        id: rewatch
        interval: 15000
        onTriggered: tailscale.reconnect()
    }

    Component.onCompleted: {
        watch();
        refresh();
    }
}
