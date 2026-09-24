# Mullvad VPN — Omarchy bar widget

A read-only [Mullvad VPN](https://mullvad.net) status chip for
[Omarchy](https://omarchy.org): an ON/OFF tile in the bar, with relay, tunnel,
visible location, and enabled features in the click panel.

![Connected](docs/bar-connected.png)

- **ON/OFF chip** in the bar — calm tint while connected, urgent red when the
  tunnel is down, `··` while connecting/disconnecting
- Hover tooltip: relay + visible location at a glance
- Click panel: connection (relay + endpoint, tunnel interface), visible
  location (place, IPv4/IPv6), and feature chips (DAITA, Lockdown, …)
- Distinguishes **disconnected** (real state, shown as OFF) from **daemon
  down** (panel explains how to start it)
- **Strictly read-only**: the widget never runs `mullvad connect` or
  `disconnect`. VPN control stays in the terminal, on purpose — a bar click
  should never be able to drop your tunnel.

## Install

```bash
omarchy plugin add https://github.com/CallMeBakugo/omarchy-mullvad
```

Then place the widget, e.g.:

```bash
omarchy bar put bakugo.mullvad --section right --after bakugo.cliamp
```

## Remove

```bash
omarchy plugin remove bakugo.mullvad --yes
```

## Requirements

- [Omarchy](https://omarchy.org) 4.x (quickshell bar)
- Mullvad CLI (`mullvad`) and the daemon running — from the
  [mullvad-vpn package](https://mullvad.net/en/download/vpn/linux)

## How it works

`Status.qml` polls `mullvad status -v` on a timer (Quickshell `Process` +
`StdioCollector`) and parses it into a plain object: state, relay (with the
endpoint parenthetical split off), tunnel interface, visible location, and
feature list. The parser handles both verbose and non-verbose output — the
non-verbose form is a strict subset. A nonzero exit with no parsed status
becomes a `daemon-down` state rather than a false "disconnected".

`Panel.qml` only renders. No connect/disconnect anywhere in the widget.

## Settings

```bash
omarchy bar set bakugo.mullvad refreshIntervalSec 30   # seconds, 5–300
```

IPC: `omarchy-shell bakugo.mullvad <open|close|toggle|refresh>`.
Right-click the chip (or press `R` in the panel) to refresh immediately.

## License

MIT
