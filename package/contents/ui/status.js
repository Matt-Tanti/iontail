.pragma library

// Shapes the output of `tailscale status --json` into what the widget shows.
function parseStatus(text) {
    const raw = JSON.parse(text);
    const peers = Object.values(raw.Peer || {}).map(toNode);
    const exitNodeId = raw.ExitNodeStatus ? raw.ExitNodeStatus.ID : "";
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
    };
}
