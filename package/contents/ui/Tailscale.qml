import QtQuick
import org.kde.plasma.plasma5support as P5Support
import "status.js" as Status
import "shell.js" as Shell

// The widget's only link to Tailscale. It reads state through the CLI, refreshes
// whenever tailscaled announces a change on its IPN bus, and runs commands.
Item {
    id: tailscale

    // Parsed `tailscale status --json`; null until the first read succeeds.
    property var status: null
    // Why status can't be read (CLI missing or tailscaled down); empty when it can.
    property string unreachable: ""
    property bool cliMissing: false
    // The last command that failed: {text, needsOperator, retry}; null when none.
    property var failure: null
    // True from the start of a command until the status read that shows its result.
    property bool busy: false
    // Parsed `tailscale debug prefs`, read with the status; null when it can't be.
    property var prefs: null
    // The ID of the exit node Tailscale suggests; empty when it suggests none.
    property string suggestedExitNodeId: ""
    // Whether the system forwards IPv4 and IPv6 packets, which routing for the
    // tailnet needs; read only while this device offers to. `tailscale set`
    // doesn't warn about it, unlike `tailscale up`.
    property var forwarding: ({v4: true, v6: true})
    readonly property var advertisedRoutes: prefs?.advertisedRoutes ?? []
    readonly property bool offersRouting: advertisedRoutes.length > 0 || (prefs?.advertiseExitNode ?? false)
    // Forwarding is off for a kind of route this device offers: an exit node
    // needs both, a subnet route the kind of its address.
    readonly property bool forwardingOff: {
        const exitNode = prefs?.advertiseExitNode ?? false;
        const v6 = advertisedRoutes.some(route => route.includes(":"));
        const v4 = advertisedRoutes.some(route => !route.includes(":"));
        return ((exitNode || v4) && !forwarding.v4) || ((exitNode || v6) && !forwarding.v6);
    }

    // The last network check: parsed `tailscale netcheck`, null before the first.
    property var netcheck: null
    property real netcheckTime: 0
    property bool checkingNetwork: false
    // Relay regions' names by ID, read once for the network check.
    property var relayNames: ({})
    // Whether tailnet lock is on; null while unknown.
    property var lockEnabled: null
    // Files received with Taildrop and not yet saved: [{name, size}]. Read when
    // the popup opens and whenever Tailscale announces a file coming in.
    property var waitingFiles: []
    // Tailscale shows received files only to root and its operator.
    property bool inboxNeedsOperator: false

    // What this device shares: Serve's [{url, target, kind, flag, port, mount,
    // funnel}] and Taildrive's [{name, path}]. Read on every change while the
    // Tools are shown, as shares can change from elsewhere.
    property var serveShares: []
    property var driveShares: []
    property bool toolsShown: false
    // Taildrive sharing needs the tailnet's policy to allow it for this device.
    property bool driveAllowed: true

    // Why the last network check failed; "" when it didn't.
    property string netcheckError: ""
    // While Tailscale updates itself.
    property bool updating: false
    // Whether `tailscale update` can work on this system: not where the system's
    // packages can't be updated one by one, as on Arch and NixOS.
    property bool canUpdateItself: true

    // The accounts this device is logged in to, the selected one first.
    property var accounts: []
    readonly property var currentAccount: accounts.find(account => account.selected) ?? null

    readonly property string adminConsole: "https://login.tailscale.com/admin/machines"
    readonly property string operatorCommand: 'tailscale set --operator="$USER"'
    readonly property string serviceCommand: "systemctl enable --now tailscaled"

    readonly property string backendState: status?.backendState ?? ""
    readonly property bool loading: status === null && unreachable === ""
    readonly property bool connected: backendState === "Running"
    readonly property bool running: connected || backendState === "Starting"
    readonly property bool canToggle: !busy && ["Running", "Starting", "Stopped"].includes(backendState)
    readonly property var exitNode: running && status ? status.exitNode : null
    readonly property string selfIp: status?.self?.ipv4 ?? ""
    // Automatic with nothing to pick: Tailscale then blocks internet traffic.
    readonly property bool automaticExitNode: prefs?.automaticExitNode ?? false
    readonly property bool exitNodeBlocked: connected && automaticExitNode && exitNode === null
    // The exit node choice, as menus, the Exit nodes tab and its warning show it:
    // {id}, where id is "auto", an exit node's ID, or "" for none. Made straight
    // from what was read, and a new object on every read, so that a view which
    // took a click for the choice is put right even when the command failed.
    readonly property var exitNodeChoice: ({
        id: prefs?.automaticExitNode ? "auto" : (running && status?.exitNode ? status.exitNode.id : ""),
        status: status,
        prefs: prefs,
    })
    // The exit node Automatic picked; null when Automatic is off or picked none.
    readonly property var automaticPick: automaticExitNode ? exitNode : null
    // The exit node Tailscale suggests, among the tailnet's own and Mullvad's.
    readonly property var suggestedExitNode: {
        if (!status || suggestedExitNodeId === "") {
            return null;
        }
        const located = status.locationCountries.reduce((nodes, country) => nodes.concat(country.nodes), []);
        return status.exitNodeOptions.concat(located).find(node => node.id === suggestedExitNodeId) ?? null;
    }
    // With nothing to pick, Automatic would block internet traffic instead.
    readonly property bool canUseAutomatic: automaticExitNode || suggestedExitNodeId !== ""
    readonly property bool needsAttention: unreachable !== "" || failure !== null
        || backendState === "NeedsLogin" || backendState === "NeedsMachineAuth"
        || (connected && (status?.health.length > 0 || (exitNode !== null && !exitNode.online))) || exitNodeBlocked
    // The exit node's name, or what stands for it: Automatic with nothing to
    // pick blocks traffic, which "None" would hide.
    readonly property string exitNodeTitle: exitNode ? exitNode.name : exitNodeBlocked ? i18nc("@option:radio", "Automatic") : i18n("None")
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

    function useExitNode(address) {
        act(`tailscale set --exit-node=${Shell.quote(address)}`);
    }

    // The choices as menus and the Exit nodes tab offer them: each does nothing
    // when it is already the choice.
    function chooseNoExitNode() {
        if (exitNodeChoice.id !== "") {
            stopExitNode();
        }
    }

    function chooseAutomaticExitNode() {
        if (!automaticExitNode && canUseAutomatic) {
            useAutomaticExitNode();
        }
    }

    function chooseExitNode(id, address) {
        if (id !== exitNodeChoice.id && address) {
            useExitNode(address);
        }
    }

    // An offline exit node would block all internet traffic, unless it is
    // already the choice, which can be kept.
    function canChooseExitNode(id, online) {
        return !busy && (online || id === exitNodeChoice.id);
    }

    function useAutomaticExitNode() {
        act("tailscale set --exit-node=auto:any");
    }

    function setAllowLanAccess(on) {
        setPref("exit-node-allow-lan-access", on);
    }

    // Turns one of this device's settings on or off, by its `tailscale set` flag.
    function setPref(flag, on) {
        const flags = ["accept-dns", "accept-routes", "advertise-exit-node", "ssh", "shields-up",
                       "auto-update", "webclient", "exit-node-allow-lan-access"];
        if (flags.includes(flag)) {
            act(`tailscale set --${flag}=${on === true}`);
        }
    }

    // Like act(), for a change made from an editor: `done` gets "" or why it
    // failed, which the editor shows, rather than the banner. A refusal for want
    // of permission still goes to the banner, which offers to fix it.
    function change(command, done) {
        act(command, code => {
            if (code === 0) {
                done("");
            } else if (failure && !failure.needsOperator) {
                const reason = failure.text;
                failure = null;
                done(reason || i18nc("@info", "Tailscale refused the change."));
            } else {
                done(i18nc("@info", "Changes need permission."));
            }
        });
    }

    // The subnets this device offers to route to; none stops it. Tailscale keeps
    // offering it as an exit node, if it does.
    function setAdvertisedRoutes(routes, done) {
        change(`tailscale set --advertise-routes=${Shell.quote(routes.join(","))}`, done);
    }

    // The name this device goes by in the tailnet.
    function rename(name, done) {
        change(`tailscale set --hostname=${Shell.quote(name)}`, done);
    }

    function switchAccount(id) {
        if (id === currentAccount?.id) {
            return;
        }
        busy = true;
        failure = null;
        run(`tailscale switch ${Shell.quote(id)}`, (code, stdout, stderr) => {
            // The accounts are read again either way, so that a menu which took the
            // click for the switch is put right when it failed. And it may not have:
            // the switch waits for the account to start, and fails when that account
            // is turned off or awaits approval, although the account did change.
            readAccounts(() => {
                if (code !== 0 && currentAccount?.id !== id) {
                    failure = toFailure(stdout, stderr, () => switchAccount(id));
                }
                read(() => busy = false);
            });
        });
    }

    // Logging in while logged in adds another account. It leaves the current one
    // first, so the widget goes back to it if the new login is abandoned.
    function addAccount() {
        returnToAccount = currentAccount?.id ?? "";
        logIn();
    }

    function logOut() {
        act("tailscale logout", () => readAccounts());
    }

    // Read when they are about to be shown, and when this device's identity changes,
    // as it does on a switch: not on every change.
    function readForwarding() {
        if (!offersRouting) {
            return;
        }
        run("cat /proc/sys/net/ipv4/ip_forward /proc/sys/net/ipv6/conf/all/forwarding", (code, stdout) => {
            const values = stdout.split(/\s+/).filter(Boolean);
            // Unknown counts as on: no warning without a reason.
            forwarding = code === 0 && values.length === 2 ? {v4: values[0] !== "0", v6: values[1] !== "0"} : {v4: true, v6: true};
        });
    }

    // Checks how this network lets Tailscale through. It takes a few seconds, so
    // it runs only when asked to, or the first time the Tools are shown.
    function checkNetwork() {
        if (checkingNetwork) {
            return;
        }
        checkingNetwork = true;
        // Read alongside, so the nearest relay shows by name straight away.
        if (Object.keys(relayNames).length === 0) {
            run("tailscale debug derp-map", (code, stdout) => {
                try {
                    relayNames = code === 0 ? Status.parseRelayNames(stdout) : {};
                } catch (error) {
                    relayNames = {};
                }
            });
        }
        run("tailscale netcheck --format=json", (code, stdout, stderr) => {
            try {
                netcheck = code === 0 ? Status.parseNetcheck(stdout) : null;
                netcheckError = code === 0 ? "" : toFailure(stdout, stderr, null).text;
            } catch (error) {
                netcheck = null;
                netcheckError = String(error);
            }
            netcheckTime = Date.now();
            checkingNetwork = false;
        });
    }

    function readInbox() {
        run("tailscale debug localapi GET v0/files/", (code, stdout, stderr) => {
            inboxNeedsOperator = code !== 0 && (stdout + stderr).toLowerCase().includes("access denied");
            try {
                waitingFiles = code === 0 ? Status.parseWaitingFiles(stdout) : [];
            } catch (error) {
                waitingFiles = [];
            }
        });
    }

    // Offers the operator command for seeing received files, through the banner.
    function askInboxPermission() {
        failure = {text: i18nc("@info", "Access denied: seeing received files needs permission."), needsOperator: true, retry: () => readInbox()};
    }

    // Moves the received files into a folder, made if missing, renaming any that
    // would replace a file there. `done` gets {moved, total, error}: some may
    // move although others fail.
    function saveFiles(folder, done) {
        busy = true;
        failure = null;
        const command = `mkdir -p -- ${Shell.quote(folder)} && tailscale file get --verbose --conflict=rename ${Shell.quote(folder)}`;
        run(command, (code, stdout, stderr) => {
            busy = false;
            const count = Status.parseMovedFiles(stdout) ?? [code === 0 ? waitingFiles.length : 0, waitingFiles.length];
            const problem = code === 0 ? null : toFailure("", stderr || stdout, () => saveFiles(folder, done));
            if (problem?.needsOperator) {
                failure = problem;
            }
            readInbox();
            done({moved: count[0], total: count[1], error: problem ? problem.text : ""});
        });
    }

    function readSharing() {
        run("tailscale serve status --json", (code, stdout) => {
            try {
                serveShares = code === 0 ? Status.parseServe(stdout, status?.self?.dnsName ?? "") : [];
            } catch (error) {
                serveShares = [];
            }
        });
        run("tailscale debug localapi GET v0/drive/shares", (code, stdout, stderr) => {
            driveAllowed = code === 0 || !(stdout + stderr).includes("drive:share");
            try {
                driveShares = code === 0 ? Status.parseDriveShares(stdout) : [];
            } catch (error) {
                driveShares = [];
            }
        });
    }

    // Shares a local web server at a port with the tailnet over HTTPS, on the
    // first HTTPS port with nothing at its root, so it replaces no other share.
    // `done` gets "" or why not. Without HTTPS certificates Tailscale would
    // wait, rather than fail, for them to be turned on: the time limit ends
    // that, and what Tailscale printed, with the page to turn them on, shows.
    function servePort(port, done) {
        const https = Status.freeHttpsPort(serveShares);
        if (https === 0) {
            done(i18nc("@info", "Every HTTPS port this offers is in use. Stop a share first."));
            return;
        }
        change(`timeout 20 tailscale serve --bg --yes --https=${https} ${Number(port)}`, error => {
            readSharing();
            done(error);
        });
    }

    // Turns off exactly one share: a web share at its own mount, or a TCP one.
    function stopServing(share) {
        const path = share.kind === "tcp" ? "" : ` --set-path=${Shell.quote(share.mount)}`;
        act(`tailscale serve --yes --${share.flag}=${Number(share.port)}${path} off`, () => readSharing());
    }

    // Shares a folder with the tailnet through Taildrive, by a name not in use:
    // sharing again under a name replaces that share. `done` gets "" or why not.
    function shareFolder(name, path, done) {
        if (driveShares.some(share => share.name === name)) {
            done(i18nc("@info %1 is a share name", "“%1” is already shared.", name));
            return;
        }
        change(`tailscale drive share ${Shell.quote(name)} ${Shell.quote(path)}`, error => {
            readSharing();
            done(error);
        });
    }

    function unshareFolder(name) {
        act(`tailscale drive unshare ${Shell.quote(name)}`, () => readSharing());
    }

    function readLock() {
        run("tailscale lock status --json", (code, stdout) => {
            try {
                lockEnabled = code === 0 ? JSON.parse(stdout).Enabled === true : null;
            } catch (error) {
                lockEnabled = null;
            }
        });
    }

    // Updates Tailscale with the system's own package manager, as root: the
    // system asks for the password, which is the confirmation. A failure isn't
    // offered again: it would ask for the password only to fail the same way.
    function update() {
        busy = true;
        updating = true;
        failure = null;
        run(`pkexec tailscale update --yes`, (code, stdout, stderr) => {
            if (code !== 0 && code !== pkexecDismissed) {
                failure = toFailure(stdout, stderr, null);
            }
            // tailscaled restarted, ending the watch: start it again now rather
            // than when the retry timer comes round.
            reconnect();
            read(() => {
                busy = false;
                updating = false;
            });
        });
    }

    function readUpdatability() {
        run("cat /etc/os-release", (code, stdout) => {
            const ids = stdout.split("\n").filter(line => /^ID(_LIKE)?=/.test(line))
                .map(line => line.replace(/^ID(_LIKE)?=/, "").replace(/"/g, "")).join(" ").split(" ");
            canUpdateItself = !ids.some(id => ["arch", "nixos"].includes(id));
        });
    }

    // Makes an ID that marks this moment in the logs this device sends Tailscale,
    // for its support; `done` gets {id, error}.
    function bugReport(done) {
        run("tailscale bugreport", (code, stdout, stderr) => {
            const id = stdout.trim().split("\n").pop() ?? "";
            if (code !== 0) {
                done({id: "", error: toFailure(stdout, stderr, null).text});
            } else if (id.includes("NO-LOGS")) {
                done({id: "", error: i18nc("@info", "This device doesn’t send logs to Tailscale, so there is nothing for its support to look at.")});
            } else {
                done({id: id, error: ""});
            }
        });
    }

    function readAccounts(done) {
        run("tailscale switch --list --json", (code, stdout) => {
            try {
                accounts = code === 0 ? Status.parseAccounts(stdout) : [];
            } catch (error) {
                accounts = [];
            }
            if (done) {
                done();
            }
        });
    }

    // Asks which exit node Tailscale would pick. Read when exit nodes are about to
    // be chosen from, a menu or the Exit nodes tab, not on every change: Tailscale
    // works it out from recent latency.
    function readSuggestion() {
        run("tailscale debug watch-ipn --count=1 --initial-suggested-exit-node", (code, stdout) => {
            try {
                suggestedExitNodeId = code === 0 ? Status.parseSuggestion(stdout) : "";
            } catch (error) {
                suggestedExitNodeId = "";
            }
        });
    }

    function logIn() {
        if (status?.authUrl) {
            Qt.openUrlExternally(status.authUrl);
            return;
        }
        loginRequested = true;
        // Exits once login completes; the timeout ends an abandoned attempt.
        run("tailscale login --timeout=10m", (code, stdout, stderr) => {
            loginRequested = false;
            const back = returnToAccount;
            returnToAccount = "";
            if (code !== 0) {
                failure = toFailure(stdout, stderr, () => logIn());
                if (back !== "") {
                    switchAccount(back);
                }
            }
            refresh();
            readAccounts();
        });
    }

    function grantOperator() {
        const retry = failure.retry;
        busy = true;
        run("pkexec " + operatorCommand, (code, stdout, stderr) => {
            busy = false;
            if (code === 0) {
                failure = null;
                if (retry) {
                    retry();
                }
            } else if (code !== pkexecDismissed) {
                failure = toFailure(stdout, stderr, retry);
            }
        });
    }

    function startService() {
        busy = true;
        run("pkexec " + serviceCommand, (code, stdout, stderr) => {
            busy = false;
            if (code === 0) {
                reconnect();
            } else if (code !== pkexecDismissed) {
                failure = toFailure(stdout, stderr, () => startService());
            }
        });
    }

    // Pings a device at the Tailscale layer and hands back Tailscale's own
    // report. Its exit code is no verdict: it fails whenever no direct path was
    // found, even when every ping was answered through a relay.
    function ping(address, done) {
        run(`tailscale ping --c 3 ${Shell.quote(address)}`, (code, stdout, stderr) => {
            done((stdout + stderr).trim());
        });
    }

    // Sends files to a device with Taildrop, then hands back "" or why it failed.
    // `retry` sends again once permission is granted.
    function sendFiles(paths, target, done, retry) {
        const files = paths.map(Shell.quote).join(" ");
        run(`tailscale file cp --update-interval=0 ${files} ${Shell.quote(target + ":")}`, (code, stdout, stderr) => {
            if (code === 0) {
                done("");
                return;
            }
            const problem = toFailure(stdout, stderr, retry);
            if (problem.needsOperator) {
                // The banner explains the refusal and offers Grant now…, which retries.
                failure = problem;
                done(i18nc("@info", "Sending needs permission."));
                return;
            }
            done(problem.text || i18nc("@info", "“tailscale file cp” failed with exit code %1.", code));
        });
    }

    // Internals below.

    property bool loginRequested: false
    // The account to go back to if adding another is abandoned; empty otherwise.
    property string returnToAccount: ""
    // This device's node ID at the last read; a switch of account changes it.
    property string selfId: ""
    property bool watching: false
    property int runs: 0
    property var callbacks: ({})
    readonly property int pkexecDismissed: 126

    // Runs a command that changes something, then reads the result; `done`, if
    // given, runs after that with the command's exit code and output.
    function act(command, done) {
        busy = true;
        failure = null;
        run(command, (code, stdout, stderr) => {
            if (code !== 0) {
                failure = toFailure(stdout, stderr, () => act(command, done));
            }
            read(() => {
                busy = false;
                if (done) {
                    done(code, stdout, stderr);
                }
            });
        });
    }

    function toFailure(stdout, stderr, retry) {
        const text = (stderr || stdout).trim();
        // tailscaled refuses changes from anyone but root and its operator. Not
        // Taildrive's refusal, which needs the tailnet's policy to allow sharing,
        // nor one that only root may make, such as serving a path.
        const operatorHelps = text.includes("Access denied") && !text.includes("drive:share")
            && !text.includes("must be root") && !text.includes("requires root");
        return {text: text, needsOperator: operatorHelps, retry: retry};
    }

    function read(done) {
        run("tailscale status --json", (code, stdout, stderr) => {
            readStatus(code, stdout, stderr);
            run("tailscale debug prefs", (code, stdout) => {
                try {
                    prefs = code === 0 ? Status.parsePrefs(stdout) : null;
                } catch (error) {
                    prefs = null;
                }
                readForwarding();
                if (toolsShown) {
                    readSharing();
                }
                if (done) {
                    done();
                }
            });
        });
    }

    function readStatus(code, stdout, stderr) {
        if (code !== 0) {
            status = null;
            cliMissing = code === 127;
            unreachable = (stderr || stdout).trim() || i18n("“tailscale status” failed with exit code %1.", code);
            return;
        }
        try {
            status = Status.parseStatus(stdout);
        } catch (error) {
            failure = {text: i18n("Unexpected answer from “tailscale status”: %1", error.message), needsOperator: false, retry: null};
            return;
        }
        unreachable = "";
        cliMissing = false;
        if ((status.self?.id ?? "") !== selfId) {
            selfId = status.self?.id ?? "";
            readAccounts();
            // Another account may be another tailnet, with its own lock.
            lockEnabled = null;
            readLock();
        }
        if (loginRequested && status.authUrl !== "") {
            loginRequested = false;
            Qt.openUrlExternally(status.authUrl);
        }
    }

    function watch() {
        if (watching) {
            return;
        }
        watching = true;
        // Blocks until tailscaled reports one change, then exits.
        run("tailscale debug watch-ipn --count=1", (code, stdout) => {
            watching = false;
            refresh();
            // A file coming in, or done coming in. Not FilesWaiting, which every
            // change carries while files wait.
            if (stdout.includes("IncomingFiles")) {
                readInbox();
            }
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
