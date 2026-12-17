import QtQuick
import QtTest
import "../package/contents/ui/ssh.js" as Ssh

TestCase {
    name: "Ssh"

    function test_parseSettings() {
        const text = "host media-server\nuser alex\nhostname media-server\nport 2222\nuserknownhostsfile ~/.ssh/known_hosts\nidentityfile ~/.ssh/servers_key\n";
        compare(Ssh.parseSettings(text), {user: "alex", port: "2222"}, "only the exact names count");
        compare(Ssh.parseSettings(""), {user: "", port: ""});
    }

    function test_parseLogins() {
        compare(Ssh.parseLogins('{"n23": {"user": "alex", "port": "2222", "key": ""}}').n23.port, "2222");
        compare(Ssh.parseLogins("{}"), {});
        compare(Ssh.parseLogins(""), {});
        compare(Ssh.parseLogins("null"), {});
    }

    function test_loginCommand() {
        compare(Ssh.loginCommand("cloud-vm", "100.64.0.60", {user: "alex", port: "22", key: ""}),
            "'ssh' '-o' 'HostName=100.64.0.60' '-p' '22' '-l' 'alex' '--' 'cloud-vm'");
        compare(Ssh.loginCommand("media-server", "fd7a:115c:a1e0::17", {user: "alex", port: "2222", key: "/home/alex/my keys/it's"}),
            "'ssh' '-o' 'HostName=fd7a:115c:a1e0::17' '-p' '2222' '-l' 'alex' '-i' '/home/alex/my keys/it'\\''s' '-o' 'IdentitiesOnly=yes' '--' 'media-server'",
            "an IPv6 address has no brackets, and any path is one word");
    }
}
