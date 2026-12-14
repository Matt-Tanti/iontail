# Iontail

A KDE Plasma 6 widget for [Tailscale](https://tailscale.com). It sits on your desktop, in a panel or in the system tray. From it you can see your tailnet, switch exit nodes and change this device's Tailscale settings.

> **Status:** early development. The widget shows Tailscale's status and turns it on or off; devices, exit nodes and settings are next.

## Planned for the first release

- **Status and control:** turn Tailscale on or off, see connection state and health warnings, and log in when the key expires.
- **Devices:** online and offline devices with search, and copy buttons for each device's IPs and DNS name. Ping, SSH, send files, or use a device as an exit node.
- **Exit nodes:** pick Automatic, None, one of your own exit nodes, or a Mullvad location, and allow local network access. This also works from the right-click menu.
- **This device:** rename the device, and set DNS, subnet routes, exit node advertising, Tailscale SSH, Shields Up, auto-update and the web interface. Switch accounts or log out.
- **Battery-friendly:** the widget updates when Tailscale reports a change, instead of polling on a timer.

Iontail uses only the local `tailscale` CLI. It needs no API keys and sends nothing anywhere.

## Requirements

- KDE Plasma 6
- Tailscale, installed and logged in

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

Tailscale only accepts changes from root and from its *operator* user. The first time a change is refused, Iontail offers **Grant permission…**, which runs this command once:

```sh
sudo tailscale set --operator=$USER
```

Middle-click the panel or tray icon to turn Tailscale on or off.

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
