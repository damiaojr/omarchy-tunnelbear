# TunnelBear VPN for Omarchy

An Omarchy shell bar widget and keyboard-driven panel for connecting to TunnelBear OpenVPN servers through NetworkManager (`nmcli`).

![TunnelBear VPN preview](preview.png)

## Features

- Live bar indicator showing connection state and active country
- Keyboard-driven popup panel with instant country filtering (`Enter` connects to the top match, `Esc` clears or closes)
- One-click connect/switch between TunnelBear OpenVPN locations, or right-click the bar icon to quickly disconnect
- Follows Omarchy's active theme, fonts, animations, and translations live
- No `sudo` or `pkexec` is required at runtime — connections are managed via `nmcli` and temporary `0600` password files

## External Dependencies

Make sure the following packages are installed on your system:

- `networkmanager` (`nmcli`)
- `networkmanager-openvpn` (OpenVPN plugin for NetworkManager)
- `jq` (JSON formatting for widget status)

## Setup

1. Download TunnelBear's OpenVPN configuration archive (`openvpn.zip`) from your TunnelBear account and extract the `.ovpn` files and CA certificate into `~/.config/tunnelbear-vpn/profiles/`:

   ```bash
   mkdir -p ~/.config/tunnelbear-vpn/profiles
   unzip -o -j ~/Downloads/openvpn.zip "*.ovpn" "*.crt" -x "__MACOSX/*" -d ~/.config/tunnelbear-vpn/profiles/
   ```

2. Create `~/.config/tunnelbear-vpn/credentials` with your TunnelBear email on line 1 and password on line 2, restricted to your user:

   ```bash
   printf 'email@example.com\npassword\n' > ~/.config/tunnelbear-vpn/credentials
   chmod 600 ~/.config/tunnelbear-vpn/credentials
   ```

## Installation

Add the plugin to Omarchy and place it on the bar:

```bash
omarchy plugin add https://github.com/damiaojr/omarchy-tunnelbear --enable
omarchy bar put io.github.damiaojr.tunnelbear --section right
```

## Usage

- **Left-click** the shield icon in the bar to open the country picker panel.
- Type to filter countries, press **Enter** or click a country to connect.
- Click **Disconnect** (or **right-click** the bar icon) to disconnect the active VPN tunnel.

## Removal

Remove the widget from the bar and uninstall the plugin:

```bash
omarchy bar remove io.github.damiaojr.tunnelbear
omarchy plugin remove io.github.damiaojr.tunnelbear
```

Optionally remove your local profiles and credentials:

```bash
rm -rf ~/.config/tunnelbear-vpn
```

## License

MIT License — see [LICENSE](LICENSE).
