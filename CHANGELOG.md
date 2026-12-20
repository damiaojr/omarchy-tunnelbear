# Changelog

All notable changes to `omarchy-tunnelbear` are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), derived from repository git history.

## [Unreleased]

### Added
- Offline test suite (`tests/test_plugin.mjs`) covering `manifest.json`, `i18n/en.json`, CA certificate and 44 `.ovpn` profiles, QML safety invariants, `bash -n`, and isolated mocked `tunnelbear-ctl` checks.
- GitHub Actions CI workflow (`.github/workflows/ci.yml`).
- `CHANGELOG.md` and README badges, architecture/CLI table, safety & recovery notes, testing instructions, and troubleshooting guidance.

### Changed
- Improved marketplace description, license metadata, and updated `preview.png` to 16:9 (`208fc73`, 2026-12-15).

## [1.0.1] - 2026-12-10

### Changed
- Defaulted bar widget placement to the tray drawer (`defaultSection: "tray"`) (`1967bd3`).

## [1.0.0] - 2026-12-08

### Added
- Initial release of the TunnelBear VPN plugin for Omarchy (`io.github.damiaojr.tunnelbear`) with `BarWidget.qml`, `tunnelbear-ctl`, `i18n/en.json`, and preview screenshot (`d6bdfb0`, 2026-12-06).
- Bundled 44 TunnelBear OpenVPN profiles and `openvpn-server-ca.crt` under `profiles/` (`a779e0d`, 2026-12-06).
- Make-before-break location switching to preserve VPN coverage during server handoffs (`4819b87`, 2026-12-08).
- Serialized operations via `switch.lock`, preservation of pre-existing routes, and transition cleanup UI/retry support (`f0850ca`, 2026-12-08).

### Security
- Hardened credential handling (`0600` regular non-symlink ownership enforcement) and preserved active VPN on switch failures (`a779e0d`, 2026-12-06).
- Implemented 3-state fail-closed verification and write-ahead recovery journaling (`pending-cleanup.json`) (`4d3c8da`, 2026-12-08).
