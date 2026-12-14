<p align="center">
  <img src="docs/screenshots/01-compact-capsule.png" alt="SoftNotch — Compact Dynamic Island for macOS" width="760" />
</p>

<h1 align="center">SoftNotch</h1>

<p align="center">
  <strong>Native Dynamic Island & smart notch companion for macOS with adaptive halo glow, Live Activities, and bilingual Ukrainian / English UI.</strong>
</p>

<p align="center">
  <a href="README.md"><img src="https://img.shields.io/badge/Мова-Українська-1f2937?style=for-the-badge" alt="Українська" /></a>
  <img src="https://img.shields.io/badge/Apple_Silicon-arm64-000000?style=for-the-badge&logo=apple&logoColor=white" alt="Apple Silicon" />
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/License-MIT-3ddc97?style=for-the-badge" alt="MIT License" />
</p>

## Highlights

- **Compact Notch & Dynamic Island Capsule:** Automatically switches between the MacBook hardware notch (`NotchShape`) and a floating Dynamic Island capsule (`DynamicIslandShape`) on non-notched displays, with themes (*Obsidian*, *Glass*, *Neon*, *Midnight*) and full geometry customization.
- **Battery Percentage & Remaining Time:** Displays live charge percentage and estimated time remaining / time-to-full directly in compact and expanded views.
- **Glows & Hardware HUD:** Charging sweep/pulse glow, configurable RAM/CPU/Temperature (`AppleSMC` without root)/Battery alert glows, `ScreenCaptureKit` backdrop-adaptive `HaloBackdropSampler`, and Volume/Brightness HUD replacement.
- **Live Activities (`NotchEngine`):** Now Playing (with adaptive visualizer & opt-in LRCLIB lyrics), Timer, Calendar (`EventKit`), Downloads monitor, File Tray + AirDrop drag-and-drop, Quick Notes, opt-in RAM-only Clipboard History, and Wi-Fi/Bluetooth/VPN/External Drive alerts.
- **Privacy First:** No FaceID password-injection risks, no telemetry, no background update polling.

## Build & Test

```bash
swift test
python3 scripts/audit_release.py
./scripts/setup-signing.sh   # optional: persistent local codesign cert
./scripts/build.sh
./scripts/package.sh
```
