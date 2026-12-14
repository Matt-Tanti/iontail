# Iontail

A KDE Plasma 6 widget for [Tailscale](https://tailscale.com). It sits on your desktop, in a panel or in the system tray. From it you can see your tailnet, switch exit nodes and change this device's Tailscale settings.

> **Status:** early development. The widget installs, but doesn't show anything yet.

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

## License

[MIT with the Commons Clause](LICENSE): you may use, modify and share Iontail, but not sell it.

Iontail is an independent project and is not affiliated with or endorsed by Tailscale Inc. Tailscale is a trademark of Tailscale Inc.
