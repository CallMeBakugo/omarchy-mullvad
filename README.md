# Mullvad VPN for Omarchy

See whether your Mullvad tunnel is up without leaving the Omarchy bar. The **ON/OFF** badge opens a read-only breakdown of the relay, tunnel interface, visible location, and enabled features reported by the Mullvad CLI.

[![Mullvad VPN showing the connected state](preview.png)](docs/panel.png)

## Install

Requires Omarchy 4.x with Quickshell and the [Mullvad VPN Linux app](https://mullvad.net/en/download/vpn/linux). The `mullvad` command must be on your `PATH`, and the Mullvad daemon supplies the status. GNU `timeout` from coreutils limits each query.

```sh
omarchy plugin add https://github.com/CallMeBakugo/omarchy-mullvad.git --enable
```

## Use

- Left-click to open the details panel. The badge shows green **ON** when connected and red **OFF** when disconnected. Amber **··** indicates a transition and amber **?** means the status is unavailable or blocked. A failed, timed-out, or stale probe clears previous connection details.
- Right-click, or press **R** in the panel, to refresh. The default refresh interval is 15 seconds.
- Manage your VPN connection from Mullvad or the terminal.

Set a different interval between 5 and 300 seconds:

```sh
omarchy bar set bakugo.mullvad refreshIntervalSec 30
```

## Remove

```sh
omarchy plugin remove bakugo.mullvad --yes
```

[MIT license](LICENSE).
