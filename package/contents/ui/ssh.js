.pragma library
.import "shell.js" as Shell

// Prints the settings SSH would use for a device, which the user may have set
// under its name.
function settingsCommand(name) {
    return `ssh -G -- ${Shell.quote(name)}`;
}

// {user, port} from those settings, one "name value" to a line.
function parseSettings(text) {
    const valueOf = name => text.split("\n").find(line => line.startsWith(name + " "))?.slice(name.length + 1).trim() ?? "";
    return {user: valueOf("user"), port: valueOf("port")};
}

// The saved logins, by device ID: {user, port, key}.
function parseLogins(text) {
    try {
        return JSON.parse(text) ?? {};
    } catch (error) {
        return {};
    }
}

// Logs in to a device by its address, which works without MagicDNS, but under
// its name, so that the user's own SSH settings for it still apply.
function loginCommand(name, address, login) {
    const words = ["ssh", "-o", `HostName=${address}`, "-p", login.port, "-l", login.user];
    if (login.key !== "") {
        // Only this key: a server gives up after a few others from the agent.
        words.push("-i", login.key, "-o", "IdentitiesOnly=yes");
    }
    return words.concat("--", name).map(word => Shell.quote(word)).join(" ");
}

// Runs a command in the terminal chosen in KDE's settings, as KDE does for ssh://
// links, and prints that terminal's name. The terminal closes with the command,
// unless SSH failed (255): then its error stays until Enter. kstart keeps the
// terminal running when Plasma restarts, but succeeds even when there is no such
// program, so that is checked first.
function terminalCommand(command, closeText) {
    const script = `${command}; [ $? -eq 255 ] || exit; printf '\\n%s ' ${Shell.quote(closeText)}; read -r _`;
    return "set -- $(kreadconfig6 --group General --key TerminalApplication --default konsole); echo \"$1\"; "
        + `command -v "$1" > /dev/null && kstart -- "$@" -e sh -c ${Shell.quote(script)} > /dev/null 2>&1`;
}
