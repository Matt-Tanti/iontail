.pragma library

// Shapes the output of `tailscale status --json` into what the widget shows.
function parseStatus(text) {
    const raw = JSON.parse(text);
    const exitNodeId = raw.ExitNodeStatus ? raw.ExitNodeStatus.ID : "";
    const peers = Object.values(raw.Peer || {})
        .filter(peer => isDevice(peer, exitNodeId))
        .map(peer => toNode(peer, raw.User || {}))
        .sort((a, b) => a.name.localeCompare(b.name));
    return {
        backendState: raw.BackendState,
        authUrl: raw.AuthURL || "",
        tailnet: raw.CurrentTailnet ? raw.CurrentTailnet.Name : "",
        health: raw.Health || [],
        self: raw.Self ? toNode(raw.Self, raw.User || {}) : null,
        peers: peers,
        // "1.106.5", without the build that follows it.
        version: (raw.Version || "").split("-")[0],
        // Tailscale names a newer version only when there is one.
        latestVersion: raw.ClientVersion ? raw.ClientVersion.LatestVersion || "" : "",
        urgentUpdate: raw.ClientVersion ? raw.ClientVersion.UrgentSecurityUpdate === true : false,
        // False in userspace networking, where this computer has no tailnet address.
        tun: raw.TUN !== false,
        // Whether the tailnet gives this device HTTPS certificates, which Serve needs.
        httpsCerts: (raw.CertDomains || []).length > 0,
        onlineCount: peers.filter(peer => peer.online).length,
        exitNode: peers.find(peer => peer.id === exitNodeId) || null,
        // The tailnet's own exit nodes; location-based ones, such as Mullvad's, are apart.
        exitNodeOptions: peers.filter(peer => peer.exitNodeOption && !peer.located),
        locationCountries: groupByCountry(Object.values(raw.Peer || {})
            .filter(peer => peer.Location && peer.ExitNodeOption).map(peer => toNode(peer, raw.User || {}))),
    };
}

// [{code, name, nodes, cities: [{name, nodes}]}], countries and cities by name.
// Like Tailscale, it tells places apart by their codes, which can share a name.
function groupByCountry(nodes) {
    const countries = new Map();
    for (const node of nodes) {
        const code = node.countryCode || node.country;
        if (!countries.has(code)) {
            countries.set(code, {code: code, name: node.country || code, nodes: [], cities: new Map()});
        }
        const country = countries.get(code);
        country.nodes.push(node);
        const city = node.cityCode || node.city;
        if (!country.cities.has(city)) {
            country.cities.set(city, {name: node.city || city, nodes: []});
        }
        country.cities.get(city).nodes.push(node);
    }
    const byName = (a, b) => a.name.localeCompare(b.name);
    return Array.from(countries.values(), country => Object.assign(country, {cities: Array.from(country.cities.values()).sort(byName)}))
        .sort(byName);
}

// The server Tailscale would pick among these: online, reachable at an address,
// and ranked highest.
function bestNode(nodes) {
    return nodes.filter(node => node.online && (node.ipv4 || node.ipv6)).sort((a, b) => b.priority - a.priority)[0] || null;
}

// Shapes the output of `tailscale debug prefs`, the settings the widget shows.
// Unlike `tailscale get --json`, it is there in Tailscale before 1.100.
function parsePrefs(text) {
    const raw = JSON.parse(text);
    const routes = raw.AdvertiseRoutes || [];
    // Offering to be an exit node is advertising the default routes.
    const defaultRoutes = ["0.0.0.0/0", "::/0"];
    return {
        // Set, to "any", while Tailscale picks the exit node; left out otherwise.
        automaticExitNode: Boolean(raw.AutoExitNode),
        allowLanAccess: raw.ExitNodeAllowLANAccess === true,
        acceptDns: raw.CorpDNS === true,
        acceptRoutes: raw.RouteAll === true,
        advertiseExitNode: defaultRoutes.every(route => routes.includes(route)),
        advertisedRoutes: routes.filter(route => !defaultRoutes.includes(route)),
        ssh: raw.RunSSH === true,
        shieldsUp: raw.ShieldsUp === true,
        // Empty while never set, which Tailscale treats as off.
        autoUpdate: (raw.AutoUpdate || {}).Apply === true,
        webClient: raw.RunWebClient === true,
        // Which settings this version of Tailscale reports, by its own names.
        known: Object.keys(raw),
    };
}

// The suggested exit node's ID, from `tailscale debug watch-ipn --count=1
// --initial-suggested-exit-node`. Its "Connected." goes to stderr, but the
// JSON is found wherever it starts.
function parseSuggestion(text) {
    const start = text.indexOf("{");
    return start < 0 ? "" : JSON.parse(text.slice(start)).SuggestedExitNode || "";
}

// Hides what `tailscale status` hides: nodes that are only there because one of
// ours was shared out, and location-based exit nodes such as Mullvad's, unless in use.
function isDevice(peer, exitNodeId) {
    if (peer.ShareeNode) {
        return false;
    }
    return !(peer.Location && peer.ExitNodeOption) || peer.ID === exitNodeId;
}

function toNode(node, users) {
    const ips = node.TailscaleIPs || [];
    const tags = node.Tags || [];
    const dnsName = (node.DNSName || "").replace(/\.$/, "");
    return {
        id: node.ID,
        // The MagicDNS label is unique in the tailnet; the OS hostname is not.
        name: dnsName.split(".")[0] || node.HostName,
        dnsName: dnsName,
        ipv4: ips.find(ip => ip.includes(".")) || "",
        ipv6: ips.find(ip => ip.includes(":")) || "",
        os: node.OS || "",
        online: node.Online === true,
        exitNodeOption: node.ExitNodeOption === true,
        // Recent traffic, and its path: straight to the peer, or through a relay.
        active: node.Active === true,
        direct: Boolean(node.CurAddr),
        curAddr: node.CurAddr || "",
        peerRelay: Boolean(node.PeerRelay),
        relay: node.Relay || "",
        // Only location-based exit nodes, such as Mullvad's, say where they are.
        located: Boolean(node.Location),
        country: node.Location ? node.Location.Country || "" : "",
        countryCode: node.Location ? node.Location.CountryCode || "" : "",
        city: node.Location ? node.Location.City || "" : "",
        cityCode: node.Location ? node.Location.CityCode || "" : "",
        // Tailscale's ranking of servers within a place; higher is better.
        priority: node.Location ? node.Location.Priority || 0 : 0,
        // Tailscale writes the zero time for a node it has never seen.
        lastSeen: node.LastSeen && !node.LastSeen.startsWith("0001-") ? new Date(node.LastSeen) : null,
        tags: tags,
        // A tagged device belongs to the tailnet, not to the person who added it.
        owner: tags.length > 0 ? "" : (users[node.UserID] || {}).LoginName || "",
        // Tailscale leaves the expiry out when it is disabled.
        keyExpiry: node.KeyExpiry ? new Date(node.KeyExpiry) : null,
        expired: node.Expired === true,
        rxBytes: node.RxBytes || 0,
        txBytes: node.TxBytes || 0,
        // Whether it can receive files with Taildrop; 1 means it can (ipnstate.TaildropTargetStatus).
        taildropTarget: node.TaildropTarget || 0,
        // Its addresses and the subnet routes an admin approved for it.
        allowedIps: node.AllowedIPs || [],
        // Where it is, as far as the widget can say: its country, else its address.
        place: (node.Location ? node.Location.Country : "") || ips.find(ip => ip.includes(".")) || ips[0] || "",
    };
}

// Tailscale reports the OS as Go's name for it.
function osName(os) {
    const names = {linux: "Linux", windows: "Windows", android: "Android", freebsd: "FreeBSD", openbsd: "OpenBSD"};
    return names[os] || os;
}

function deviceIcon(os) {
    switch (os) {
    case "android":
    case "iOS":
        return "smartphone-symbolic";
    case "tvOS":
        return "video-television-symbolic";
    }
    return "computer-symbolic";
}

// Whether a device matches what was typed into search: every word must appear
// in its name, OS, a tag or its owner, start its DNS name, or, if it has a digit,
// "." or ":", appear in an IP. Every DNS name ends in the tailnet's, and IPv6
// addresses are full of letters, so matching those anywhere would match everything.
function matches(node, query) {
    const text = [node.name, osName(node.os), node.owner].concat(node.tags).join(" ").toLowerCase();
    return query.toLowerCase().split(/\s+/).filter(Boolean).every(word => text.includes(word)
        || node.dnsName.toLowerCase().startsWith(word)
        || (/[\d.:]/.test(word) && (node.ipv4.includes(word) || node.ipv6.includes(word))));
}

// Shapes the output of `tailscale switch --list --json`: the accounts this
// device is logged in to, the selected one first.
function parseAccounts(text) {
    const accounts = JSON.parse(text).map(account => ({
        id: account.id || "",
        // The user's own nickname for it, if they gave one.
        name: account.nickname || account.account || account.tailnet || "",
        tailnet: account.tailnet || "",
        selected: account.selected === true,
    }));
    // One login can belong to several tailnets; then the label says which.
    for (const account of accounts) {
        const twin = accounts.some(other => other !== account && other.name === account.name);
        account.label = twin && account.tailnet !== "" ? `${account.name} (${account.tailnet})` : account.name;
    }
    return accounts.sort((a, b) => Number(b.selected) - Number(a.selected));
}

// Reads advertised subnet routes as typed: CIDRs separated by commas or spaces,
// such as "192.168.1.0/24, fd00::/64". Returns {routes, invalid, defaultRoute}:
// `invalid` holds what Tailscale would refuse, `defaultRoute` whether a /0 was
// among it, which belongs to the exit node switch. None at all is fine.
// The rules are Go's netip.ParsePrefix and Tailscale's: no leading zeros, and no
// bits set past the prefix length.
function parseRoutes(text) {
    const words = text.split(/[\s,]+/).filter(Boolean);
    const valid = words.filter(isRoute);
    return {
        routes: valid,
        invalid: words.filter(word => !isRoute(word)),
        defaultRoute: valid.some(route => route.endsWith("/0")),
    };
}

// The address's bits, most significant first, or null when it isn't one.
function addressBits(address) {
    const octets = address.split(".");
    if (octets.length === 4) {
        if (!octets.every(octet => /^(0|[1-9]\d{0,2})$/.test(octet) && Number(octet) <= 255)) {
            return null;
        }
        return octets.map(octet => Number(octet).toString(2).padStart(8, "0")).join("");
    }
    if (!/^[0-9a-fA-F:]+$/.test(address) || (address.match(/::/g) || []).length > 1) {
        return null;
    }
    const [head, tail] = address.includes("::") ? address.split("::") : [address, null];
    const groups = part => part === "" ? [] : part.split(":");
    const front = groups(head);
    const back = tail === null ? [] : groups(tail);
    const missing = 8 - front.length - back.length;
    if ((tail === null && missing !== 0) || (tail !== null && missing < 1)) {
        return null;
    }
    const all = front.concat(Array(tail === null ? 0 : missing).fill("0"), back);
    if (!all.every(group => /^[0-9a-fA-F]{1,4}$/.test(group))) {
        return null;
    }
    return all.map(group => parseInt(group, 16).toString(2).padStart(16, "0")).join("");
}

function isRoute(word) {
    const parts = word.split("/");
    if (parts.length !== 2 || !/^(0|[1-9]\d{0,2})$/.test(parts[1])) {
        return false;
    }
    const bits = addressBits(parts[0]);
    const length = Number(parts[1]);
    return bits !== null && length <= bits.length && !bits.slice(length).includes("1");
}

// Shapes the output of `tailscale netcheck --format=json`: how this network lets
// Tailscale through.
function parseNetcheck(text) {
    const raw = JSON.parse(text);
    const region = String(raw.PreferredDERP || "");
    const latency = (raw.RegionLatency || {})[region];
    return {
        udp: raw.UDP === true,
        ipv6: raw.IPv6 === true,
        // A NAT that maps each destination apart makes direct connections harder;
        // null when it couldn't be measured, as when UDP is blocked.
        hardNat: typeof raw.MappingVariesByDestIP === "boolean" ? raw.MappingVariesByDestIP : null,
        relayRegion: region,
        // In milliseconds; RegionLatency is in nanoseconds.
        relayLatency: latency ? Math.round(latency / 1e6) : 0,
    };
}

// The relay regions' names by their IDs, from `tailscale debug derp-map`.
function parseRelayNames(text) {
    const names = {};
    for (const [id, region] of Object.entries(JSON.parse(text).Regions || {})) {
        names[id] = region.RegionName || region.RegionCode || id;
    }
    return names;
}

// Shapes the Taildrop inbox, from `tailscale debug localapi GET v0/files/`:
// [{name, size}], by name. Tailscale answers null when it is empty.
function parseWaitingFiles(text) {
    const files = JSON.parse(text) || [];
    return files.map(file => ({name: file.Name || "", size: file.Size || 0}))
        .sort((a, b) => a.name.localeCompare(b.name));
}

// A device's address as a URL or `tailscale file cp` wants it: the IPv4, or
// else the IPv6 in brackets.
function hostOf(ipv4, ipv6) {
    return ipv4 || (ipv6 ? `[${ipv6}]` : "");
}

// Whether files can be offered to a device: Taildrop says it takes them, or
// says nothing, as older versions don't, in which case Tailscale gets to try.
function mayReceiveFiles(node) {
    return node.online && (node.taildropTarget === 1 || node.taildropTarget === 0);
}

// From `tailscale file get --verbose`: [moved, total], or null without its count.
function parseMovedFiles(text) {
    const match = /moved (\d+)\/(\d+) files/.exec(text);
    return match ? [Number(match[1]), Number(match[2])] : null;
}

// Shapes `tailscale serve status --json`: what this device shares, as
// [{url, target, kind, flag, port, mount, funnel}], where `flag`, `port` and
// `mount` say how `tailscale serve … off` turns just that one off. `host` is this
// device's DNS name, for raw TCP shares, which name none.
function parseServe(text, host) {
    const raw = JSON.parse(text) || {};
    const tcp = raw.TCP || {};
    const funnelPorts = Object.keys(raw.AllowFunnel || {}).filter(key => raw.AllowFunnel[key])
        .map(key => Number(key.slice(key.lastIndexOf(":") + 1)));
    const shares = [];
    for (const [hostPort, web] of Object.entries(raw.Web || {})) {
        const at = hostPort.lastIndexOf(":");
        const name = hostPort.slice(0, at);
        const port = Number(hostPort.slice(at + 1));
        const https = (tcp[port] || {}).HTTPS === true;
        const scheme = https ? "https" : "http";
        const shownPort = (https && port === 443) || (!https && port === 80) ? "" : `:${port}`;
        for (const [mount, handler] of Object.entries(web.Handlers || {})) {
            shares.push({
                url: `${scheme}://${name}${shownPort}${mount === "/" ? "" : mount}`,
                target: handler.Proxy || handler.Path || handler.Redirect || handler.Text || "",
                kind: handler.Path ? "path" : handler.Proxy ? "proxy" : "other",
                flag: https ? "https" : "http",
                port: port,
                mount: mount,
                funnel: (raw.AllowFunnel || {})[hostPort] === true,
            });
        }
    }
    for (const [port, handler] of Object.entries(tcp)) {
        if (handler.TCPForward) {
            shares.push({
                url: `${host}:${port}`,
                target: handler.TCPForward,
                kind: "tcp",
                flag: handler.TerminateTLS ? "tls-terminated-tcp" : "tcp",
                port: Number(port),
                mount: "",
                funnel: funnelPorts.includes(Number(port)),
            });
        }
    }
    return shares;
}

// The first HTTPS port with nothing at its root, for sharing another web
// server without replacing one: 443, then those Funnel also allows, then on.
function freeHttpsPort(shares) {
    const taken = shares.filter(share => share.mount === "/" || share.kind === "tcp").map(share => share.port);
    return [443, 8443, 10000, 10001, 10002, 10003].find(port => !taken.includes(port)) ?? 0;
}

// Shapes Taildrive's shares, from `tailscale debug localapi GET v0/drive/shares`:
// [{name, path}], by name. Tailscale answers null when there are none.
function parseDriveShares(text) {
    return (JSON.parse(text) || []).map(share => ({name: share.name ?? share.Name ?? "", path: share.path ?? share.Path ?? ""}))
        .filter(share => share.name !== "")
        .sort((a, b) => a.name.localeCompare(b.name));
}

// A local file or folder's path from a URL, as file pickers give them; "" for
// one that isn't on this computer, or can't be read as a path.
function localPath(url) {
    const text = url.toString();
    if (!text.startsWith("file:///")) {
        return "";
    }
    try {
        return decodeURIComponent(text.slice("file://".length));
    } catch (error) {
        return "";
    }
}

// A path as people write it, with the home folder as "~".
function tildePath(path, home) {
    return path === home ? "~" : home !== "" && path.startsWith(home + "/") ? "~" + path.slice(home.length) : path;
}

// A Taildrive share name from a folder's: Tailscale takes only lowercase
// letters, underscores, parentheses and spaces.
function driveShareName(folder) {
    const base = folder.replace(/\/+$/, "").split("/").pop() || "";
    return base.toLowerCase().replace(/[^a-z_() ]+/g, "_").replace(/_+/g, "_").replace(/ +/g, " ")
        .replace(/^[_ ]+|[_ ]+$/g, "") || "share";
}
