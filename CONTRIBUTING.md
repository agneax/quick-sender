# Contributing to Quick Sender

Thank you for helping improve **Quick Sender**! This guide keeps setup and testing simple.

---

## Project Layout

| Folder | Purpose |
|---|---|
| `app/` | Flutter UI, state management (Refena), settings, and platform code |
| `packages/quick_sender_isolates/` | Dart isolate layer + `flutter_rust_bridge` bindings |
| `packages/core/` | Rust core library (HTTP server/client, TLS, multicast discovery, WebRTC) |
| `packages/typed_isolates/` | Typed Dart isolate wrapper |
| `cli/` | Rust terminal client (`quick_sender-cli`) |
| `server/` | WebSocket signaling server for WebRTC |

---

## Setup

1. Install **Flutter** (`3.41.9`, see `.fvmrc`) and **Rust** (`1.97.1`, see `rust-toolchain.toml`).
2. Fetch dependencies:

```bash
cd app
flutter pub get
```

3. Run the app:

```bash
flutter run
```

---

## Code Generation

If you edit models or translations:

```bash
# From app/
dart run build_runner build
dart run slang
```

If you edit Rust bridge APIs in `packages/quick_sender_isolates/rust/`:

```bash
cd packages/quick_sender_isolates
flutter_rust_bridge_codegen generate
```

---

## Checks Before Submitting a PR

```bash
# Format & analyze Dart
cd app
dart format --set-exit-if-changed lib test
flutter analyze
flutter test

# Test Rust core
cd ../packages/core
cargo clippy --features full --all-targets
cargo test --features full
```

---

## Releasing a New Version

1. Update the version in:
   - `app/pubspec.yaml`
   - `cli/Cargo.toml`
   - `support/scripts/compile_windows_exe-inno.iss`
   - `support/build/msix/content/AppxManifest.xml`
   - `support/build/appimage/AppImageBuilder_x86_64.yml`
   - `support/build/appimage/AppImageBuilder_arm_64.yml`
2. Push a tag (e.g. `v1.0.0`) or run the **Build & Release All Platforms** workflow in GitHub Actions.
