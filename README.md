# TunnelBear VPN for Omarchy

An Omarchy shell bar widget and keyboard-driven panel for connecting to TunnelBear OpenVPN servers through NetworkManager (`nmcli`).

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
- `jq` (JSON formatting for widget status)

## Setup

Create `~/.config/tunnelbear-vpn/credentials` with private permissions from the start, entering your TunnelBear email and password interactively so the password never appears in shell history:

```bash
install -d -m 700 ~/.config/tunnelbear-vpn
(umask 077 && read -rp 'TunnelBear email: ' tb_user && read -rsp 'TunnelBear password: ' tb_pass && printf '\n' && printf '%s\n%s\n' "$tb_user" "$tb_pass" > ~/.config/tunnelbear-vpn/credentials)
```

`tunnelbear-ctl` enforces that `~/.config/tunnelbear-vpn/credentials` is a regular file owned by your user with `0600` (or `0400`) permissions before reading it.

### Updating OpenVPN Profiles (Optional)

The plugin ships with TunnelBear's OpenVPN profiles and CA certificate under `profiles/`. If TunnelBear updates its server list or CA certificate in the future, you can override the bundled profiles by extracting a fresh `openvpn.zip` into `~/.config/tunnelbear-vpn/profiles/`:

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

## License

MIT License — see [LICENSE](LICENSE).
