# Privacy Policy — SoftNotch

SoftNotch runs locally on your Mac. There is **no telemetry, no analytics, no accounts, no cloud sync, no keyboard logging, no screen recording, and no FaceID / facial-unlock password storage**.

| Data | Storage | Purpose |
|---|---|---|
| Settings | Local `UserDefaults` (`com.softnotch.app`) | Persist layout, themes, alert thresholds |
| Quick notes & file tray links | Local `UserDefaults` | Restore user notes and shelf files |
| Clipboard history | Memory-only (opt-in, max 30 items) | Cleared immediately on disable or quit |
| Backdrop halo strip | Memory-only (256×24 via `ScreenCaptureKit`) | Adapts halo brightness behind notch; never saved |
| Song lyrics (opt-in) | Network request to `lrclib.net` only when enabled | Fetches synchronized lyrics for Now Playing |
