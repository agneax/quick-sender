# Code Signing

This document explains how **Quick Sender** handles signing for release builds.

| Platform | Signing Behavior |
|---|---|
| **Android** | Signed with `ANDROID_KEY_STORE` and `ANDROID_KEY_PROPERTIES` secrets when configured; otherwise CI generates a release keystore so APKs remain installable. |
| **Linux** | Distributed as `.deb`, `.tar.gz`, and CLI archives built directly from source in GitHub Actions. |
| **Windows** | Distributed as an Inno Setup `.exe` installer and portable `.zip` built in GitHub Actions. |
| **macOS** | Distributed as a `.zip` `.app` bundle built on `macos-latest`. |
