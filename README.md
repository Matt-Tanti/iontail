# Iontail

A KDE Plasma 6 widget for [Tailscale](https://tailscale.com). It sits on your desktop, in a panel or in the system tray. From it you can see your tailnet, switch exit nodes and change this device's Tailscale settings.

> **Status:** early development.

## What it does

- **Status and control:** turn Tailscale on or off, see the connection state and health warnings, and log in when the key expires. It explains a refused change and offers to fix the permission. The icon's dot is green when all is well, orange with a "!" for a warning, and red with a "!" when traffic can't flow.
- **Devices:** online and offline devices, with search. Each opens to its addresses, connection, OS, tags or owner, key expiry and traffic, with copy buttons, and to Ping, SSH, Send files… and Open in browser.
- **Exit nodes:** choose Automatic, None, one of your own exit nodes or a Mullvad country or city, and allow local network access. A warning shows when the exit node leaves internet traffic blocked, with a way out.
- **This device:** rename it, copy its addresses, switch accounts or log out, turn Tailscale DNS, subnet routes, exit node advertising, Tailscale SSH, Shields Up, auto-update and the web interface on or off, and edit the subnet routes it advertises.
- **Tools:** save files received with Taildrop and send files; share a local web server with Serve or a folder with Taildrive; check how your network lets Tailscale through; see the version, update Tailscale, and make an ID for Tailscale's support.
- **On the desktop:** sized small, it shows the state, how many devices are online, an on/off switch and the exit node; sized larger, the whole popup.
- **Settings:** choose the tab it opens on, whether middle-click turns Tailscale on or off, and whether the icon's dot turns blue while an exit node is in use.
- **Battery-friendly:** the widget updates when Tailscale reports a change, instead of polling on a timer.

Iontail uses only the local `tailscale` CLI. It needs no API keys and sends nothing anywhere.

## Requirements

- KDE Plasma 6
- Tailscale

## Install from the KDE Store

Right-click the desktop or a panel and choose **Add or Manage Widgets…**. Click **Get New…**, then **Download New Plasma Widgets…**, search for **Iontail** and install it. Close that window and add **Iontail** from the widget list. Updates show up in the same window.

Iontail's page on the store: [store.kde.org/p/2384414](https://store.kde.org/p/2384414/)

## Install from source

```sh
git clone https://github.com/Matt-Tanti/iontail.git
kpackagetool6 --type Plasma/Applet --install iontail/package
```

Then right-click the desktop or a panel, choose **Add or Manage Widgets…**, and add **Iontail**.

To update, run `git pull` and then:

```sh
kpackagetool6 --type Plasma/Applet --upgrade iontail/package
systemctl --user restart plasma-plasmashell
```

## Use

Tailscale only accepts changes from root and from its *operator* user. The first time a change is refused, Iontail offers **Grant now…**, which runs this command once:

```sh
sudo tailscale set --operator=$USER
```

Middle-click the panel or tray icon to turn Tailscale on or off, unless you turn that off in the settings. Right-click it to do that, choose an exit node, switch accounts or copy this device's IP.

## Develop

On Debian and Ubuntu, install the tools and put the Qt ones on your PATH:

```sh
sudo apt install plasma-sdk qt6-declarative-dev-tools qml6-module-qttest
export PATH="/usr/lib/qt6/bin:$PATH"
```

- Preview the widget without installing it: `plasmoidviewer --applet package`
- Run the tests: `qmltestrunner -platform offscreen -input tests`
- Check the QML: `qmllint package/contents/ui/*.qml`. Warnings about `i18n`, `Plasmoid.contextualActions` and the widget's own functions are expected: Plasma adds those at runtime, where qmllint can't see them.

Tests and screenshots use the made-up tailnet in `tests/fixtures.js`. Never use real hostnames, IPs or tailnet names.

## License

[MIT with the Commons Clause](LICENSE): you may use, modify and share Iontail, but not sell it.

Iontail is an independent project and is not affiliated with or endorsed by Tailscale Inc. Tailscale is a trademark of Tailscale Inc.
