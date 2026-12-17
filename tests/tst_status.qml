import QtQuick
import QtTest
import "../package/contents/ui/status.js" as Status
import "fixtures.js" as Fixtures

TestCase {
    name: "Status"

    function parse(raw) {
        return Status.parseStatus(JSON.stringify(raw));
    }

    function test_running() {
        const status = parse(Fixtures.running);
        compare(status.backendState, "Running");
        compare(status.tailnet, "tailnet-demo.ts.net");
        compare(status.peers.length, 4);
        compare(status.onlineCount, 3);
    }

    function test_hidesWhatTailscaleStatusHides() {
        const ids = parse(Fixtures.running).peers.map(peer => peer.id);
        verify(!ids.includes("nSharee"), "a node that is only there because ours was shared out");
        verify(!ids.includes("nMullvad"), "a location-based exit node that is not in use");
    }

    function test_keepsLocationExitNodeInUse() {
        const raw = JSON.parse(JSON.stringify(Fixtures.running));
        raw.ExitNodeStatus = {ID: "nMullvad", Online: true, TailscaleIPs: ["100.64.2.1/32"]};
        const status = parse(raw);
        compare(status.exitNode.id, "nMullvad");
        compare(status.exitNode.country, "Sweden");
        compare(status.peers.length, 5);
    }

    function test_exitNodeOptions() {
        compare(parse(Fixtures.running).exitNodeOptions.map(peer => peer.id), ["nGateway", "nLaptop"],
                "own exit nodes only; Mullvad's are apart");
    }

    function test_locationCountries() {
        const countries = parse(Fixtures.running).locationCountries;
        compare(countries.map(country => country.code), ["DE", "SE"], "by country name: Germany, Sweden");
        compare(countries[1].cities.map(city => city.name), ["Gothenburg", "Stockholm"]);
        compare(countries[0].nodes.length, 2);
        compare(Status.bestNode(countries[1].nodes).id, "nMullvadGot", "the highest priority wins");
        compare(Status.bestNode(countries[0].nodes).id, "nMullvadFra1", "an offline server is never picked");
        compare(Status.bestNode([]), null);
        compare(Status.bestNode([{online: true, ipv4: "", ipv6: "", priority: 1}]), null, "nor one without an address");
    }

    function test_placesAreToldApartByCode() {
        const node = (countryCode, country, cityCode, city) => ({countryCode: countryCode, country: country, cityCode: cityCode, city: city});
        const countries = Status.groupByCountry([
            node("US", "United States", "PDX", "Portland"),
            node("US", "United States", "PWM", "Portland"),
            node("", "Nowhere", "", ""),
        ]);
        compare(countries.map(country => country.code), ["Nowhere", "US"], "a country without a code goes by its name");
        compare(countries[1].cities.length, 2, "two cities called Portland");
        compare(countries[0].cities[0].name, "", "no city given");
    }

    function test_prefs() {
        let prefs = Status.parsePrefs(JSON.stringify({ExitNodeID: "nGateway", ExitNodeIP: "", ExitNodeAllowLANAccess: true}));
        verify(!prefs.automaticExitNode, "AutoExitNode is left out when Automatic is off");
        verify(prefs.allowLanAccess);
        prefs = Status.parsePrefs(JSON.stringify({AutoExitNode: "any", ExitNodeID: "nGateway"}));
        verify(prefs.automaticExitNode);
        verify(!prefs.allowLanAccess);
    }

    function test_devicePrefs() {
        let prefs = Status.parsePrefs(JSON.stringify({
            CorpDNS: true, RouteAll: false, RunSSH: true, ShieldsUp: false, RunWebClient: false,
            AutoUpdate: {Check: true, Apply: true},
            AdvertiseRoutes: ["192.168.1.0/24", "0.0.0.0/0", "::/0"],
        }));
        verify(prefs.acceptDns);
        verify(!prefs.acceptRoutes);
        verify(prefs.ssh);
        verify(prefs.autoUpdate);
        verify(prefs.advertiseExitNode, "both default routes mean an exit node");
        compare(prefs.advertisedRoutes, ["192.168.1.0/24"], "the default routes aren't subnet routes");
        prefs = Status.parsePrefs(JSON.stringify({AdvertiseRoutes: null, AutoUpdate: {Check: true, Apply: null}}));
        verify(!prefs.advertiseExitNode);
        compare(prefs.advertisedRoutes, []);
        verify(!prefs.autoUpdate, "never set means off");
    }

    function test_place() {
        const status = parse(Fixtures.running);
        compare(status.peers.find(peer => peer.id === "nGateway").place, "100.64.0.2", "an own node is where its address is");
        const raw = JSON.parse(JSON.stringify(Fixtures.running));
        raw.ExitNodeStatus = {ID: "nMullvad", Online: true, TailscaleIPs: ["100.64.2.1/32"]};
        compare(parse(raw).exitNode.place, "Sweden", "a location-based node is where its country is");
    }

    function test_suggestion() {
        compare(Status.parseSuggestion('Connected.\n{\n\t"Version": "1.106.5",\n\t"SuggestedExitNode": "nGateway"\n}\n'), "nGateway");
        compare(Status.parseSuggestion('Connected.\n{"SuggestedExitNode": null}'), "");
        compare(Status.parseSuggestion("Connected.\n"), "", "no message at all");
    }

    function test_peersAreSortedByName() {
        compare(parse(Fixtures.running).peers.map(peer => peer.name), ["home-gateway", "phone", "tablet", "work-laptop"]);
    }

    function test_connectionPath() {
        const peers = parse(Fixtures.running).peers;
        const gateway = peers.find(peer => peer.id === "nGateway");
        verify(gateway.active && gateway.direct);
        const phone = peers.find(peer => peer.id === "nPhone");
        verify(phone.active && !phone.direct);
        compare(phone.relay, "fra");
        verify(!peers.find(peer => peer.id === "nLaptop").active);
    }

    function test_lastSeen() {
        const status = parse(Fixtures.running);
        compare(status.peers.find(peer => peer.id === "nTablet").lastSeen.toISOString(), "2026-12-12T08:00:00.000Z");
        compare(status.self.lastSeen, null, "the zero time means never seen");
        compare(status.peers.find(peer => peer.id === "nPhone").lastSeen, null, "missing means never seen");
    }

    function test_details() {
        const peers = parse(Fixtures.running).peers;
        const gateway = peers.find(peer => peer.id === "nGateway");
        compare(gateway.curAddr, "192.0.2.10:41641");
        compare(gateway.tags, ["tag:server", "tag:router"]);
        compare(gateway.owner, "", "a tagged device has no personal owner");
        compare(gateway.keyExpiry, null, "no KeyExpiry means expiry is disabled");
        compare(gateway.rxBytes, 1288490188);
        compare(gateway.txBytes, 356515840);
        const phone = peers.find(peer => peer.id === "nPhone");
        compare(phone.owner, "alex@example.com");
        compare(phone.keyExpiry.toISOString(), "2027-03-01T00:00:00.000Z");
        verify(!phone.expired);
        compare(peers.find(peer => peer.id === "nTablet").owner, "", "unknown user");
        compare(phone.taildropTarget, 1, "can receive files");
        compare(gateway.taildropTarget, 9, "a tagged device belongs to another user");
        compare(peers.find(peer => peer.id === "nTablet").taildropTarget, 0, "not reported");
    }

    function test_search() {
        const peers = parse(Fixtures.running).peers;
        const found = query => peers.filter(peer => Status.matches(peer, query)).map(peer => peer.id);
        compare(found(""), ["nGateway", "nPhone", "nTablet", "nLaptop"], "an empty search matches everything");
        compare(found("   "), ["nGateway", "nPhone", "nTablet", "nLaptop"]);
        compare(found("PHONE"), ["nPhone"], "case does not matter");
        compare(found("100.64.0.4"), ["nPhone"], "part of an IP");
        compare(found("a1e0::2"), ["nGateway"], "part of an IPv6 address");
        compare(found("tag:router"), ["nGateway"]);
        compare(found("alex@"), ["nPhone"], "the owner");
        compare(found("windows"), ["nLaptop"], "the OS by its shown name");
        compare(found("linux server"), ["nGateway"], "every word must match");
        compare(found("nothing-like-this"), []);
        compare(found("phone.tailnet-demo.ts.net"), ["nPhone"], "a pasted DNS name");
        compare(found("tailnet-demo"), [], "the tailnet's own name is in every DNS name");
        compare(found("ed"), [], "letters that only appear in IPv6 addresses");
    }

    function test_accounts() {
        const accounts = Status.parseAccounts(JSON.stringify([
            {id: "a1b2", nickname: "", tailnet: "work-demo.ts.net", account: "alex@work.example", selected: false},
            {id: "c3d4", nickname: "Home", tailnet: "tailnet-demo.ts.net", account: "alex@example.com", selected: true},
        ]));
        compare(accounts.map(account => account.id), ["c3d4", "a1b2"], "the selected account first");
        compare(accounts[0].name, "Home", "the user's own nickname first");
        compare(accounts[1].name, "alex@work.example");
        verify(accounts[0].selected);
        const twins = Status.parseAccounts(JSON.stringify([
            {id: "1", nickname: "", tailnet: "one-demo.ts.net", account: "alex@example.com", selected: true},
            {id: "2", nickname: "", tailnet: "two-demo.ts.net", account: "alex@example.com", selected: false},
        ]));
        compare(twins.map(account => account.label), ["alex@example.com (one-demo.ts.net)", "alex@example.com (two-demo.ts.net)"],
                "one login in two tailnets says which");
        compare(accounts[1].label, "alex@work.example", "no twin, no tailnet");
        compare(Status.parseAccounts(JSON.stringify([{id: "e5", nickname: "Lab", tailnet: "", account: ""}]))[0].name, "Lab",
                "an account without its name goes by its nickname");
    }

    function test_routes() {
        compare(Status.parseRoutes("192.168.1.0/24, 10.0.0.0/8 fd00::/64").routes, ["192.168.1.0/24", "10.0.0.0/8", "fd00::/64"]);
        compare(Status.parseRoutes("").routes, [], "none clears them");
        compare(Status.parseRoutes("  ,  ").invalid, []);
        compare(Status.parseRoutes("FD00:0:0:1::/64, 2001:db8::1/128, 1:2:3:4:5:6:7:8/128, 10.1.2.3/32").invalid, [],
                "uppercase, a host, all eight groups");
        compare(Status.parseRoutes([
            "192.168.1.0", "300.1.1.1/24", "10.0.0.0/33", "1.2.3.4/8/9", "fd00::/129", "nope/24",
            "192.168.1.5/24", "fd00::1/64", "010.0.0.0/8", "10.0.0.0/08",
            ":::/64", "1::2::3/64", "fffff::/64", "1:2:3:4:5:6:7:8:9/64", ":/64", "1:2:3:4:5:6:7/64",
        ].join(", ")).routes, [], "Tailscale refuses every one of these");
        const exitRoutes = Status.parseRoutes("0.0.0.0/0, ::/0");
        verify(exitRoutes.defaultRoute, "a default route belongs to the exit node switch");
        verify(!Status.parseRoutes("10.0.0.0/8").defaultRoute);
    }

    function test_version() {
        const status = parse(Fixtures.running);
        compare(status.version, "1.106.5");
        compare(status.latestVersion, "1.108.0", "named only when newer");
        verify(!status.urgentUpdate);
        compare(parse(Fixtures.stopped).latestVersion, "");
    }

    function test_netcheck() {
        const check = Status.parseNetcheck(JSON.stringify({
            UDP: true, IPv6: false, MappingVariesByDestIP: true, PreferredDERP: 4,
            RegionLatency: {"4": 9300000, "1": 120000000},
        }));
        verify(check.udp);
        verify(!check.ipv6);
        verify(check.hardNat);
        compare(check.relayRegion, "4");
        compare(check.relayLatency, 9, "nanoseconds to milliseconds");
        compare(Status.parseNetcheck("{}").relayLatency, 0);
        compare(Status.parseNetcheck(JSON.stringify({UDP: false, MappingVariesByDestIP: null})).hardNat, null, "not measured");
        compare(Status.parseRelayNames(JSON.stringify({Regions: {"4": {RegionID: 4, RegionCode: "fra", RegionName: "Frankfurt"}}})),
                {"4": "Frankfurt"});
    }

    function test_fileHelpers() {
        compare(Status.hostOf("100.64.0.2", "fd7a::2"), "100.64.0.2");
        compare(Status.hostOf("", "fd7a::2"), "[fd7a::2]", "file cp and URLs want IPv6 in brackets");
        compare(Status.hostOf("", ""), "");
        verify(Status.mayReceiveFiles({online: true, taildropTarget: 1}));
        verify(Status.mayReceiveFiles({online: true, taildropTarget: 0}), "unknown gets a try");
        verify(!Status.mayReceiveFiles({online: true, taildropTarget: 9}));
        verify(!Status.mayReceiveFiles({online: false, taildropTarget: 1}));
        compare(Status.parseMovedFiles("moved report.pdf\nmoved 1/2 files\n"), [1, 2]);
        compare(Status.parseMovedFiles(""), null);
    }

    function test_waitingFiles() {
        compare(Status.parseWaitingFiles("null"), [], "an empty inbox");
        compare(Status.parseWaitingFiles(JSON.stringify([{Name: "report.pdf", Size: 1468006}, {Name: "holiday.jpg", Size: 3250586}])),
                [{name: "holiday.jpg", size: 3250586}, {name: "report.pdf", size: 1468006}]);
    }

    function test_serve() {
        compare(Status.parseServe("{}", "workstation.tailnet-demo.ts.net"), []);
        compare(Status.parseServe("null", "workstation.tailnet-demo.ts.net"), []);
        const shares = Status.parseServe(JSON.stringify({
            TCP: {"443": {HTTPS: true}, "8443": {HTTPS: true}, "10000": {TCPForward: "127.0.0.1:5432"}},
            Web: {
                "workstation.tailnet-demo.ts.net:443": {Handlers: {"/": {Proxy: "http://127.0.0.1:3000"}}},
                "workstation.tailnet-demo.ts.net:8443": {Handlers: {"/docs": {Path: "/srv/docs"}}},
            },
            AllowFunnel: {"workstation.tailnet-demo.ts.net:443": true, "workstation.tailnet-demo.ts.net:10000": true},
        }), "workstation.tailnet-demo.ts.net");
        compare(shares.map(share => share.url), [
            "https://workstation.tailnet-demo.ts.net",
            "https://workstation.tailnet-demo.ts.net:8443/docs",
            "workstation.tailnet-demo.ts.net:10000",
        ]);
        compare(shares[0].target, "http://127.0.0.1:3000");
        verify(shares[0].funnel, "public on the internet");
        verify(!shares[1].funnel);
        compare([shares[1].flag, shares[1].port, shares[1].mount], ["https", 8443, "/docs"]);
        compare([shares[2].flag, shares[2].kind], ["tcp", "tcp"]);
        verify(shares[2].funnel, "a raw TCP share can be public too");
        compare(Status.freeHttpsPort(shares), 8443, "443's root is taken; 8443 serves only /docs");
        compare(Status.freeHttpsPort(shares.concat([{port: 8443, mount: "/", kind: "proxy"}])), 10001,
                "10000 forwards raw TCP, so the next one");
        compare(Status.freeHttpsPort([]), 443);
    }

    function test_drive() {
        compare(Status.parseDriveShares("null"), []);
        compare(Status.parseDriveShares(JSON.stringify([{name: "projects", path: "/home/alex/Projects", who: "alex"},
                                                        {name: "a    b", path: "/home/alex/a    b"}])),
                [{name: "a    b", path: "/home/alex/a    b"}, {name: "projects", path: "/home/alex/Projects"}]);
        compare(Status.driveShareName("/home/alex/My-Projects 2026/"), "my_projects", "no stray underscores or spaces at the ends");
        compare(Status.driveShareName("/home/alex/Photos (old)"), "photos (old)");
        compare(Status.driveShareName("/home/alex/a    b"), "a b");
        compare(Status.driveShareName("/"), "share");
    }

    function test_paths() {
        compare(Status.localPath("file:///home/alex/My%20Files"), "/home/alex/My Files");
        compare(Status.localPath("smb://server/share"), "", "not on this computer");
        compare(Status.localPath("file:///home/alex/caf%E9"), "", "not readable as a path");
        compare(Status.tildePath("/home/alex/Projects", "/home/alex"), "~/Projects");
        compare(Status.tildePath("/home/alex", "/home/alex"), "~");
        compare(Status.tildePath("/home/alexandra/x", "/home/alex"), "/home/alexandra/x");
    }

    function test_osNameAndIcon() {
        compare(Status.osName("linux"), "Linux");
        compare(Status.osName("macOS"), "macOS");
        compare(Status.osName("plan9"), "plan9");
        compare(Status.deviceIcon("android"), "smartphone-symbolic");
        compare(Status.deviceIcon("iOS"), "smartphone-symbolic");
        compare(Status.deviceIcon("tvOS"), "video-television-symbolic");
        compare(Status.deviceIcon("windows"), "computer-symbolic");
    }

    function test_selfAddresses() {
        const self = parse(Fixtures.running).self;
        compare(self.name, "workstation");
        compare(self.dnsName, "workstation.tailnet-demo.ts.net");
        compare(self.ipv4, "100.64.0.1");
        compare(self.ipv6, "fd7a:115c:a1e0::1");
    }

    function test_exitNodeIsTheMatchingPeer() {
        const exitNode = parse(Fixtures.running).exitNode;
        compare(exitNode.name, "home-gateway");
        verify(exitNode.online);
    }

    function test_nameComesFromMagicDns() {
        const phone = parse(Fixtures.running).peers.find(peer => peer.id === "nPhone");
        compare(phone.name, "phone");
        compare(phone.ipv6, "");
    }

    function test_nameFallsBackToHostName() {
        const tablet = parse(Fixtures.running).peers.find(peer => peer.id === "nTablet");
        compare(tablet.name, "tablet");
        verify(!tablet.online);
    }

    function test_stoppedHasNoPeersOrExitNode() {
        const status = parse(Fixtures.stopped);
        compare(status.backendState, "Stopped");
        compare(status.tailnet, "");
        compare(status.peers.length, 0);
        compare(status.health.length, 0);
        compare(status.exitNode, null);
    }

    function test_isPort() {
        for (const port of ["1", "22", "65535"]) {
            verify(Status.isPort(port), port);
        }
        for (const port of ["", "0", "65536", "-1", "2 2", "22a", "2.2"]) {
            verify(!Status.isPort(port), port);
        }
    }
}
