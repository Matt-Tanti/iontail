.pragma library

// A made-up tailnet in the shape of `tailscale status --json`.
var running = {
    BackendState: "Running",
    AuthURL: "",
    CurrentTailnet: {Name: "tailnet-demo.ts.net", MagicDNSSuffix: "tailnet-demo.ts.net"},
    Health: [],
    Self: {
        ID: "nSelf",
        HostName: "workstation",
        DNSName: "workstation.tailnet-demo.ts.net.",
        OS: "linux",
        TailscaleIPs: ["100.64.0.1", "fd7a:115c:a1e0::1"],
        Online: true,
    },
    Peer: {
        "nodekey:a": {
            ID: "nGateway",
            HostName: "gateway",
            DNSName: "home-gateway.tailnet-demo.ts.net.",
            OS: "linux",
            TailscaleIPs: ["100.64.0.2", "fd7a:115c:a1e0::2"],
            Online: true,
            ExitNode: true,
            ExitNodeOption: true,
        },
        "nodekey:b": {
            ID: "nPhone",
            HostName: "localhost",
            DNSName: "phone.tailnet-demo.ts.net.",
            OS: "android",
            TailscaleIPs: ["100.64.0.45"],
            Online: true,
        },
        "nodekey:c": {
            ID: "nTablet",
            HostName: "tablet",
            DNSName: "",
            OS: "iOS",
            TailscaleIPs: ["100.64.0.50"],
            Online: false,
        },
    },
    ExitNodeStatus: {ID: "nGateway", Online: true, TailscaleIPs: ["100.64.0.2/32"]},
};

var stopped = {
    BackendState: "Stopped",
    AuthURL: "",
    CurrentTailnet: null,
    Health: null,
    Self: running.Self,
    Peer: null,
};
