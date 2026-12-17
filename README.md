<p align="center">
  <img src="package/contents/screenshot.png" alt="" width="120">
</p>

<h1 align="center">Iontail</h1>

<p align="center">Your tailnet on the desktop: devices, exit nodes and settings for Tailscale</p>

<p align="center">
  <a href="https://github.com/Matt-Tanti/iontail/tags"><img src="https://img.shields.io/github/v/tag/Matt-Tanti/iontail?label=version" alt="Latest version"></a>
  <a href="https://store.kde.org/p/2384414/"><img src="https://img.shields.io/badge/KDE%20Store-Iontail-3daee9" alt="Iontail on the KDE Store"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT%20%2B%20Commons%20Clause-lightgrey" alt="License: MIT with the Commons Clause"></a>
</p>

<p align="center">
  <a href="#what-it-does">What it does</a> •
  <a href="#install-from-the-kde-store">Install</a> •
  <a href="#use">Use</a> •
  <a href="#report-a-bug">Report a bug</a> •
  <a href="#develop">Develop</a>
</p>

A KDE Plasma 6 widget for [Tailscale](https://tailscale.com). It sits on your desktop, in a panel or in the system tray. From it you can see your tailnet, switch exit nodes and change this device's Tailscale settings.

I created Iontail to make monitoring and controlling my own Tailscale devices easy, and it's a widget I genuinely use.

| Devices | Exit nodes |
| --- | --- |
| <img src="screenshots/devices.png" alt="The Devices tab: online devices, with one opened to its addresses, connection, OS, tags and actions" width="400"> | <img src="screenshots/exit-nodes.png" alt="The Exit nodes tab: the tailnet's own exit nodes and Mullvad countries and cities" width="400"> |

## What it does

- **Status and control:** turn Tailscale on or off, see the connection state and health warnings, and log in when the key expires. It explains a refused change and offers to fix the permission. The icon's dot is green when all is well, orange with a "!" for a warning, and red with a "!" when traffic can't flow.
- **Devices:** online and offline devices, with search. Each opens to its addresses, connection, OS, tags or owner, key expiry and traffic, with copy buttons, and to Ping, SSH, Send files… and Open in browser.
- **SSH:** opens your terminal already logging in. The first time, it asks for the user, the port and, if you need one, a private key, then remembers them for that device. Iontail saves only the key file's path and never opens it.
- **Exit nodes:** choose Automatic, None, one of your own exit nodes or a Mullvad country or city, and allow local network access. A warning shows when the exit node leaves internet traffic blocked, with a way out.
- **This device:** switch accounts or log out, rename the device and copy its addresses. Turn Tailscale DNS and subnet routes on or off, and check how your network lets Tailscale through. Update Tailscale, open its web interface, and make an ID for Tailscale's support.
- **Sharing:** save files received with Taildrop and send files. Share a local web server with Serve or a folder with Taildrive. Choose who gets in: block incoming connections (Shields Up), allow Tailscale SSH, run as an exit node, and edit the subnet routes it advertises.
- **On the desktop:** sized small, it shows the state, how many devices are online, an on/off switch and the exit node; sized larger, the whole popup.
- **Settings:** choose the tab it opens on, whether middle-click turns Tailscale on or off, and whether the icon's dot turns blue while an exit node is in use.
- **Battery-friendly:** the widget updates when Tailscale reports a change, instead of polling on a timer.

Iontail talks to Tailscale only through the local `tailscale` CLI. It needs no API keys and sends nothing anywhere.

The icon in the panel or tray shows the state:

<img src="screenshots/icon-states.png" alt="Connected: green dot. Exit node in use: blue dot. Connecting: no dot. Off: grey icon. Warning: orange dot with an exclamation mark. Not working: red dot with an exclamation mark." width="750">

<details>
<summary>More screenshots</summary>

| This device | Sharing |
| --- | --- |
| <img src="screenshots/this-device.png" alt="The This device tab: account, name and addresses, network settings, and Tailscale itself" width="400"> | <img src="screenshots/sharing.png" alt="The Sharing tab: files, web servers and folders, and access to this device" width="400"> |

| SSH | Warnings |
| --- | --- |
| <img src="screenshots/ssh.png" alt="The SSH form in a device's details: user, port and private key" width="400"> | <img src="screenshots/warnings.png" alt="An offline exit node in red and a health warning in orange, above the tiles" width="400"> |

| Small on the desktop |
| --- |
| <img src="screenshots/desktop-card.png" alt="The desktop card: state, devices online, on/off switch and exit node" width="304"> |

</details>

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

To update:

```sh
git -C iontail pull
kpackagetool6 --type Plasma/Applet --upgrade iontail/package
systemctl --user restart plasma-plasmashell
```

## Show it in the system tray

Right-click the tray's arrow and choose **Configure System Tray…**. Under **Entries**, find **Iontail** and set it to **Show when relevant** or **Always show**.

## Uninstall

Remove Iontail from your desktop, panel or tray, then run:

```sh
kpackagetool6 --type Plasma/Applet --remove io.github.matt_tanti.iontail
```

## Use

Tailscale only accepts changes from root and from its *operator* user. The first time a change is refused, Iontail offers **Grant now…**, which runs this command once:

```sh
sudo tailscale set --operator=$USER
```

Middle-click the panel or tray icon to turn Tailscale on or off, unless you turn that off in the settings. Right-click it to do that, choose an exit node, switch accounts or copy this device's IP.

## Report a bug

[Open an issue](https://github.com/Matt-Tanti/iontail/issues) with what you did, what happened, and the output of `plasmashell --version` and `tailscale version`. Issues are public, so remove device names, IPs, emails and your tailnet name from text and screenshots.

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

The screenshots show a cropped part of the Plasma wallpaper "Sub-Arctic" by Krystian Zajdel and are licensed [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), like the wallpaper.

Iontail is an independent project and is not affiliated with or endorsed by Tailscale Inc. Tailscale is a trademark of Tailscale Inc.
