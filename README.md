<div align="center">
  <img src="app/assets/img/logo-128.png" alt="Quick Sender Logo" width="84" height="84" />
  <h1>Quick Sender</h1>
  <p><b>Fast, private, open-source file sharing over your local Wi-Fi — no internet or accounts needed.</b></p>

  <p>
    <a href="https://github.com/agneax/quick-sender/actions/workflows/ci.yml"><img src="https://github.com/agneax/quick-sender/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
    <a href="https://github.com/agneax/quick-sender/releases/latest"><img src="https://img.shields.io/github/v/release/agneax/quick-sender" alt="Release" /></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-blue.svg" alt="License" /></a>
  </p>

  <p>
    <a href="#features">Features</a> •
    <a href="#screenshots">Screenshots</a> •
    <a href="#download">Download</a> •
    <a href="#how-it-works">How It Works</a> •
    <a href="#build-from-source">Build from Source</a>
  </p>
</div>

---

## Features

- **No Internet Needed**: Works directly over your local Wi-Fi or hotspot.
- **Encrypted Transfers**: Uses HTTPS with on-device TLS certificates.
- **Nearby Device Radar**: Automatically discovers phones, tablets, and computers around you.
- **Send Anything**: Share files, photos/videos, folders, text, clipboard contents, or Android apps.
- **Receive / Share via Link**: Open a clean QR code and link so any browser can send or download files without installing the app.
- **Quick Save & Favorites**: Auto-accept transfers from everyone or only your favorite devices.
- **Cross-Platform**: Runs on Android, Linux, Windows, macOS, and iOS.

---

## Screenshots

### Desktop

| Receive & Quick Save | Send & Nearby Device Radar |
|---|---|
| ![Receive](docs/screenshots/01-receive-desktop.png) | ![Send Radar](docs/screenshots/02-send-radar.png) |

| Receive / Share via Link (Auto QR) | Settings (Dark Mode) |
|---|---|
| ![Receive via Link QR](docs/screenshots/03-receive-via-link-qr.png) | ![Settings Dark](docs/screenshots/04-settings-dark.png) |

### Mobile

| Receive | Send Radar | Receive via Link (Auto QR) | Settings (Dark) |
|---|---|---|---|
| ![Mobile Receive](docs/screenshots/05-mobile-receive.png) | ![Mobile Send Radar](docs/screenshots/06-mobile-send-radar.png) | ![Mobile Receive via Link](docs/screenshots/07-mobile-receive-via-link-qr.png) | ![Mobile Settings Dark](docs/screenshots/08-mobile-settings-dark.png) |

---

## Download

Get the latest installers and binaries from [GitHub Releases](https://github.com/agneax/quick-sender/releases/latest):

| Platform | Package |
|---|---|
| **Android** | `.apk` (`arm64-v8a`, `armeabi-v7a`, `x86_64`) |
| **Linux** | `.deb`, `.tar.gz`, CLI (`tar.gz`) |
| **Windows** | `.exe` installer, portable `.zip` |
| **macOS** | `.zip` (`.app` bundle) |

### Install `.deb` on Ubuntu / Debian

```bash
sudo apt install ./QuickSender-1.0.0-linux-x64.deb
```

---

## How It Works

1. **Discover**: Devices on the same Wi-Fi network announce themselves via UDP multicast (port `53317`) or manual IP entry.
2. **Connect**: Transfers run over a fast local HTTP/HTTPS server built in Rust.
3. **Save**: The receiver accepts (or auto-saves with Quick Save) and files go straight to your chosen folder.

---

## Command Line Interface (CLI)

Quick Sender includes a terminal client in [`cli/`](cli/):

```bash
cd cli
cargo run -- send
```

---

## Build from Source

### Prerequisites

- **Flutter** `3.41.9` (pinned in [`.fvmrc`](.fvmrc))
- **Rust** `1.97.1` (pinned in [`rust-toolchain.toml`](rust-toolchain.toml))

### Run the App

```bash
cd app
flutter pub get
flutter run
```

### Build Release Binaries

```bash
# Linux
flutter build linux --release

# Android APK
flutter build apk --split-per-abi

# Windows
flutter build windows --release

# macOS
flutter build macos --release
```

### Run Tests

```bash
# Rust core & signaling server
cd packages/core && cargo test --features full
cargo test --package server

# Flutter analyzer & tests
cd app && flutter analyze && flutter test
```

---

## Contributing

Contributions and bug fixes are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) to get started.

---

## License

Licensed under the [Apache License 2.0](LICENSE). Copyright 2026 AgneaX (Quick Sender).
