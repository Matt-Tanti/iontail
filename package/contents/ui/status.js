.pragma library

// Shapes the output of `tailscale status --json` into what the widget shows.
function parseStatus(text) {
    const raw = JSON.parse(text);
    const exitNodeId = raw.ExitNodeStatus ? raw.ExitNodeStatus.ID : "";
    const peers = Object.values(raw.Peer || {})
        .filter(peer => isDevice(peer, exitNodeId))
        .map(toNode)
        .sort((a, b) => a.name.localeCompare(b.name));
    return {
        backendState: raw.BackendState,
        authUrl: raw.AuthURL || "",
        tailnet: raw.CurrentTailnet ? raw.CurrentTailnet.Name : "",
        health: raw.Health || [],
        self: raw.Self ? toNode(raw.Self) : null,
        peers: peers,
        onlineCount: peers.filter(peer => peer.online).length,
        exitNode: peers.find(peer => peer.id === exitNodeId) || null,
    };
}

// Hides what `tailscale status` hides: nodes that are only there because one of
// ours was shared out, and location-based exit nodes such as Mullvad's, unless in use.
function isDevice(peer, exitNodeId) {
    if (peer.ShareeNode) {
        return false;
    }
    return !(peer.Location && peer.ExitNodeOption) || peer.ID === exitNodeId;
}

function toNode(node) {
    const ips = node.TailscaleIPs || [];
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
        peerRelay: Boolean(node.PeerRelay),
        relay: node.Relay || "",
        // Tailscale writes the zero time for a node it has never seen.
        lastSeen: node.LastSeen && !node.LastSeen.startsWith("0001-") ? new Date(node.LastSeen) : null,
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
