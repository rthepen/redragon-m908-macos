# M908 Studio — Redragon Impact M908 Configurator for macOS

> [!WARNING]
> **DISCLAIMER — USE AT YOUR OWN RISK**
>
> This is an **unofficial, independent open-source project** and is **not affiliated with, endorsed by, or supported by Redragon or Holtek Semiconductor**.
>
> `M908 Studio` and `m908ctl` communicate directly with the mouse's onboard flash memory using a **reverse-engineered USB HID protocol**. Writing invalid data or interrupting a flash write on unsupported firmware revisions can potentially misconfigure or brick your mouse.
>
> **Mandatory safety advice:**
> - Always keep a **spare mouse** (and ideally access to a Windows PC) on hand when testing onboard memory writes.
> - Always create and keep a **raw factory backup** before writing any changes (the app enforces this automatically before your first write).
> - Verify your USB VID:PID is **`04d9:fc4d`** (`m908ctl probe`) before writing. Newer hardware revisions (such as the M908 SE if it uses a different controller) are untested.
> - Provided under the MIT License **"AS IS", WITHOUT WARRANTY OF ANY KIND**.

---

## Overview

**M908 Studio** is a native macOS SwiftUI application and CLI (`m908ctl`) for programming the **Redragon Impact M908 (`04d9:fc4d`)** onboard memory directly from macOS (Apple Silicon & Intel, macOS 14+).

Unlike `libusb`-based Linux tools (which are blocked on modern macOS because `AppleUserHIDDrivers` claims USB HID interfaces exclusively), **M908 Studio** uses Apple's native **`IOKit` (`IOHIDManager` / `IOHIDDeviceSetReport` / `IOHIDDeviceGetReport`)** to talk directly to the mouse's vendor configuration interface (`Usage Page 0xFFA0, Usage 0x01`) — **with zero external dependencies, no `sudo`/root, and no Input Monitoring permission required** for onboard memory configuration.

## Features

- **Full Onboard Memory Control**:
  - **5 Onboard Profiles** (switch active profile + edit all 5)
  - **20 Programmable Inputs** per profile (Left, Right, Middle, Fire, DPI+, DPI−, 12 Side Thumb Buttons, Scroll Up, Scroll Down)
  - **5 DPI Stages** per profile (100–12,400 DPI across all 93 PAW3327 steps, independent X/Y support)
  - **USB Polling Rate** per profile (`125 Hz`, `250 Hz`, `500 Hz`, `1000 Hz`)
  - **RGB Lighting** per profile (`Off`, `Steady`, `Breathing`, `Rainbow`, `Wave`, `Alternating`, `Reactive`, `Flash`; RGB color, brightness `1–3`, speed `1–8`)
  - **15 Shared Onboard Macros** (up to 63 events each: key down/up, mouse button down/up, delays in 10 ms units)
- **Gemini-Friendly Copy & Paste JSON**:
  - **Copy Full Config** (all 5 profiles + macros) or **Copy Single Profile** to clipboard.
  - Every exported JSON includes an embedded **`_guide`** object explaining every field, valid enum values, button slots, key names, modifiers (`cmd`, `ctrl`, `opt`, `shift`), DPI rules, RGB modes, and macro syntax so AI assistants like **Gemini** can generate valid configurations on the first try.
  - **Paste JSON** automatically strips Markdown code fences (```` ```json ... ``` ````) even when surrounded by prose, validates every field with clear error messages, and shows a **Diff Preview** before writing.
- **Safety Guardrails**:
  - Automatic **raw EEPROM factory backup** saved to `~/Library/Application Support/M908Studio/backups/` before any write is permitted.
  - **Diff Preview** required before applying edits or pasted JSON.
  - **Left-Click Guard** prevents accidentally writing a profile without a `left_click` binding (unless explicitly overridden).
  - **Byte-for-Byte Read-Back Verification** after every write.
  - **Simulator Mode** when no M908 is plugged in so you can explore the UI and test JSON workflows safely.

---

## Verified Hardware

- **Read-only tested** on a physical **Redragon Impact M908 (`04d9:fc4d`)** connected to a Mac mini M4 (Apple Silicon):
  - `IOKit` cleanly opened interface `0xFFA0 / 0x01` without `sudo` or Input Monitoring.
  - Decoded active profile, polling rate, all 5 DPI stages, LED state, all 20 button bindings, and 13 onboard macros.
  - Saved a full raw factory backup.

---

## Quick Start

### Requirements
- macOS 14.0+ (Apple Silicon or Intel)
- Xcode / Swift 6.0+ (`swift --version`)

### Build & Run the SwiftUI App
```bash
git clone https://github.com/rthepen/redragon-m908-macos.git
cd redragon-m908-macos
swift run M908Studio
```

Or package a standalone `.app` bundle at `dist/M908 Studio.app`:
```bash
./scripts/build-app.sh
open "dist/M908 Studio.app"
```

### Run Unit Tests
```bash
swift test
```

---

## CLI Usage (`m908ctl`)

```bash
swift build --product m908ctl

# 1. Inspect matching HID interfaces (read-only)
.build/debug/m908ctl probe

# 2. Save a raw factory backup (read-only)
.build/debug/m908ctl backup

# 3. Show current onboard configuration (read-only)
.build/debug/m908ctl show
.build/debug/m908ctl show --profile 1

# 4. Export Gemini-ready JSON (with embedded _guide)
.build/debug/m908ctl export-json --copy
.build/debug/m908ctl export-json --profile 1 --copy

# 5. Validate & diff a JSON file before writing
.build/debug/m908ctl validate-json my-config.json
.build/debug/m908ctl diff-json my-config.json

# 6. Safely write JSON to onboard memory (automatic backup + read-back verify)
.build/debug/m908ctl apply-json my-config.json

# 7. Restore a raw backup
.build/debug/m908ctl restore ~/Library/Application\ Support/M908Studio/backups/m908-factory-*.json
```

Add `--sim` to `show`, `export-json`, `diff-json`, or `apply-json` to test against the in-memory simulator without a physical mouse attached.

---

## Gemini JSON Workflow

1. In **M908 Studio**, click **Copy JSON → Copy Full Config + Gemini Prompt** (or **Copy Profile 1 + Gemini Prompt**).
2. Paste into Gemini and describe what you want (e.g. *"Map side buttons 1–6 to Xcode build/run/debug shortcuts and set RGB to steady #00A8FF"*).
3. Copy Gemini's response (even with surrounding explanation and ```` ```json ... ``` ```` fences).
4. Click **Paste JSON** in M908 Studio, review the **Validation & Diff Preview**, and click **Stage & Write to Mouse**.

---

## Acknowledgements

Protocol memory addresses, PAW3327 DPI codes, and HID report formats were informed by public community reverse-engineering documentation from:
- [dokutan/mouse_m908](https://github.com/dokutan/mouse_m908)
- [polotto/salamandra](https://github.com/polotto/salamandra)

## License

MIT License — see [LICENSE](LICENSE).
