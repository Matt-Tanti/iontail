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
        compare(status.peers.length, 3);
        compare(status.onlineCount, 2);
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
}
