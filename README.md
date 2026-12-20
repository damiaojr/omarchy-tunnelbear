# TunnelBear VPN for Omarchy

[![CI](https://github.com/damiaojr/omarchy-tunnelbear/actions/workflows/ci.yml/badge.svg)](https://github.com/damiaojr/omarchy-tunnelbear/actions/workflows/ci.yml)
[![Omarchy Marketplace](https://img.shields.io/badge/Omarchy%20Marketplace-Verified-22c55e.svg)](https://plugins.omarchy.org/plugin.html?id=io.github.damiaojr.tunnelbear)
[![License: MIT](https://img.shields.io/badge/License-MIT-f59e0b.svg)](LICENSE)

An [Omarchy](https://omarchy.org/) shell bar widget (`io.github.damiaojr.tunnelbear`) and keyboard-driven panel for connecting to TunnelBear OpenVPN servers through NetworkManager (`nmcli`).

[Setup](#setup) · [Architecture & CLI](#architecture--cli) · [Safety & Recovery](#safety--recovery) · [Testing](#testing) · [Troubleshooting](#troubleshooting) · [Changelog](CHANGELOG.md)

![TunnelBear VPN preview](preview.png)

## Features

- Live bar indicator showing connection state and active country
- Bundled TunnelBear OpenVPN server profiles (`profiles/`) with optional user override in `~/.config/tunnelbear-vpn/profiles/`
- Keyboard-driven popup panel with instant country filtering (`Enter` connects to the top match, `Esc` clears or closes)
- One-click connect/switch between 44 TunnelBear locations using serialized make-before-break handoff — the new tunnel activates before the previous tunnel disconnects, preserving VPN coverage and tracking any unfinished transition cleanup for automatic or manual retry
- Runs without elevated privileges — connections are managed via `nmcli` and temporary `0600` password files cleaned up on exit
- Follows Omarchy's active theme, fonts, animations, and translations live

## External Dependencies

Make sure the following packages are installed on your system:

- `networkmanager` (`nmcli`)
- `networkmanager-openvpn` (OpenVPN plugin for NetworkManager)
- `jq` (JSON formatting for widget status and recovery journaling)

## Setup

Create `~/.config/tunnelbear-vpn/credentials` with private permissions from the start, entering your TunnelBear email and password interactively so the password never appears in shell history:

```bash
install -d -m 700 ~/.config/tunnelbear-vpn
(umask 077 && read -rp 'TunnelBear email: ' tb_user && read -rsp 'TunnelBear password: ' tb_pass && printf '\n' && printf '%s\n%s\n' "$tb_user" "$tb_pass" > ~/.config/tunnelbear-vpn/credentials)
```

`tunnelbear-ctl` enforces that `~/.config/tunnelbear-vpn/credentials` is a regular, non-symlink file owned by your user with `0600` (or `0400`) permissions before reading it.

### Updating OpenVPN Profiles (Optional)

The plugin ships with TunnelBear's 44 OpenVPN profiles and CA certificate under `profiles/`. If TunnelBear updates its server list or CA certificate in the future, you can override the bundled profiles by extracting a fresh `openvpn.zip` into `~/.config/tunnelbear-vpn/profiles/`:

```bash
install -d -m 700 ~/.config/tunnelbear-vpn/profiles
unzip -o -j ~/Downloads/openvpn.zip "*.ovpn" "*.crt" -x "__MACOSX/*" -d ~/.config/tunnelbear-vpn/profiles/
```

## Installation

Add the plugin to Omarchy and place it on the bar:

```bash
omarchy plugin add https://github.com/damiaojr/omarchy-tunnelbear --enable
omarchy bar put io.github.damiaojr.tunnelbear --section tray
```

## Usage

- **Left-click** the shield icon in the bar tray (`<`) to open the country picker panel.
- Type to filter countries, press **Enter** or click a country to connect.
- Click **Disconnect** (or **right-click** the bar icon) to disconnect the active VPN tunnel.
- If a switch ever leaves unfinished transition cleanup (for example after an interrupted NetworkManager change), click **Retry cleanup** in the panel header or run `./tunnelbear-ctl cleanup` to finish restoring routes and endpoints before switching again.

## Architecture & CLI

`BarWidget.qml` invokes the companion `tunnelbear-ctl` Bash helper directly with explicit argv arrays (no shell interpolation):

| Subcommand | Purpose |
| --- | --- |
| `status` | Emits JSON with `connected`, `country`, `hasNmOpenvpn`, `hasCredentials`, `credentialsPermissionsOk`, `pendingCleanup`, `pendingCleanupCount`, and `profiles`. |
| `connect <country>` | Validates profile, package, credentials, and pending cleanup; imports/updates the NetworkManager OpenVPN profile; activates the tunnel (using make-before-break when switching). |
| `disconnect` | Disconnects active `TunnelBear *` NetworkManager VPN connections and runs any pending transition cleanup. |
| `cleanup` | Replays and verifies unfinished route, remote, and stale-connection cleanup entries from `pending-cleanup.json`. |

All UI text uses `Text.PlainText` and sanitizes dynamic values before rendering or passing them to tooltips.

## Safety & Recovery

- **Serialized operations (`switch.lock`)** — `connect`, `disconnect`, and `cleanup` acquire a non-blocking `flock -n` lock at `$XDG_RUNTIME_DIR/tunnelbear-vpn/switch.lock` (falling back to `~/.config/tunnelbear-vpn/switch.lock`). Symlinked runtime/config directories and lock files are rejected.
- **Write-ahead journal (`pending-cleanup.json`)** — Before modifying NetworkManager routes or VPN remotes during a make-before-break switch, `tunnelbear-ctl` writes owned transition routes (metric `>= 42555`), original `vpn.data` remote strings, and stale previous connections to `~/.config/tunnelbear-vpn/pending-cleanup.json`.
- **3-state fail-closed verification** — Route, remote, and connection queries return `0` (confirmed present/active), `1` (confirmed absent/inactive), or `2` (lookup error). On exit `2`, cleanup retains the journal entry instead of assuming the change succeeded, preventing silent leaks or premature disconnects.
- **Credential & secret hygiene** — Passwords are written to temporary `0600` files in `$XDG_RUNTIME_DIR` (or `/tmp`) and removed on exit via `trap cleanup EXIT`.

## Testing

Offline tests run in isolated temporary `HOME`, `XDG_RUNTIME_DIR`, and mocked `PATH` environments without touching system NetworkManager or `~/.config`:

```bash
bash -n tunnelbear-ctl
node --test tests/test_plugin.mjs
omarchy plugin validate .
```

## Troubleshooting

- **Missing `networkmanager-openvpn`** — `tunnelbear-ctl` checks for `/usr/lib/NetworkManager/VPN/nm-openvpn-service.name`. Install `networkmanager-openvpn` and restart NetworkManager if needed.
- **Permission or authentication errors** — Confirm `~/.config/tunnelbear-vpn/credentials` is a regular file owned by your user with mode `0600` (email on line 1, password on line 2). Check `journalctl -n 20 -t nm-openvpn` for `AUTH_FAILED` details.
- **Stuck `pending-cleanup.json` warning** — New switches stay blocked while unfinished cleanup exists. Click **Retry cleanup** in the panel header or run `./tunnelbear-ctl cleanup` directly to inspect any remaining route, remote, or stale-connection error messages.
- **NetworkManager CLI failures** — Ensure the `NetworkManager` service is running and your user is permitted to control VPN connections via `nmcli`.

## Removal

Remove the widget from the bar and uninstall the plugin:

```bash
omarchy bar remove io.github.damiaojr.tunnelbear
omarchy plugin remove io.github.damiaojr.tunnelbear
```

Optionally remove your local credentials and any custom profile overrides:

```bash
rm -rf ~/.config/tunnelbear-vpn
```

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

MIT License — see [LICENSE](LICENSE).
