<p align="center">
  <img src="assets/macndowsfan.png" width="128" alt="macndowsfan app icon">
</p>

<h1 align="center">macndowsfan</h1>

<p align="center">
  <strong>Native fan control and SMC temperature monitoring for Apple Macs running Windows.</strong><br>
  A Rust + Flutter replacement for Macs Fan Control — no Macs Fan Control installation required.
</p>

<p align="center">
  <a href="https://github.com/skmmdr/macndowsfan/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/skmmdr/macndowsfan?style=flat-square&color=2ea043"></a>
  <img alt="Windows 10 and 11 x64" src="https://img.shields.io/badge/Windows-10%20%7C%2011%20x64-0078D4?style=flat-square&logo=windows11&logoColor=white">
  <img alt="Rust" src="https://img.shields.io/badge/Rust-core-000000?style=flat-square&logo=rust&logoColor=white">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-UI-02569B?style=flat-square&logo=flutter&logoColor=white">
  <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-2ea043?style=flat-square">
  <img alt="GitHub downloads" src="https://img.shields.io/github/downloads/skmmdr/macndowsfan/total?style=flat-square">
</p>

Boot Camp leaves the fans under the SMC's firmware policy, which is tuned for
macOS and often lets an iMac run hot under Windows. **macndowsfan** opens the
Apple SMC driver directly, exposes every temperature sensor the SMC reports,
and lets you pin each fan to a fixed speed or drive it from a sensor curve.

The app is a small, self-contained Rust core with a native Flutter dashboard.
It installs the signed `applesmc.sys` driver itself, starts hidden in the
notification area, and stays out of the way. Verified on an **iMac14,2**
(Late 2013 27-inch, Core i7-4771, GTX 780M) running **Windows 10 Pro 19045**.

## Highlights

- **Fan control** — Automatic, constant RPM, and sensor-based curves with
  one-click Quiet, Balanced, Gaming, and Max presets.
- **Full SMC visibility** — all 23 valid temperature sensors on an iMac14,2,
  with friendly names, tooltips, sparklines, and per-sensor min/avg/max.
- **System monitor** — CPU load, live CPU clock, and memory usage alongside
  the thermal data.
- **History that survives restarts** — up to 3,600 samples per series (about an
  hour at the 1 s cadence), persisted to disk.
- **Session statistics and full-history viewer** — ranges from 1 minute to All,
  hover crosshair, min/avg/max/σ, trends, peak age, and CSV export.
- **Compact always-on-top widget** — three sizes, persistent position, and
  around 0.6 % of one core.
- **Tray-first behavior** — closing the window hides it; Quit restores firmware
  fan control.
- **Self-contained installer** — bundles the VC++ runtime and the signed Apple
  SMC driver, provisions the driver service, and needs no Macs Fan Control.

## Download

[**Download the latest release →**](https://github.com/skmmdr/macndowsfan/releases/latest)

- **Installer (recommended):** `macndowsfan-setup-<version>.exe` — installs to
  `C:\Program Files\macndowsfan`, sets up shortcuts, the driver service, and
  the login entry, and registers an uninstaller.
- **Portable ZIP:** for machines where the `AppleSMC` service and driver are
  already provisioned (for example, after a previous install). The installer is
  the only supported way to set up the driver from scratch.

> The installer is currently **not code-signed**, so Windows SmartScreen may
> show "Windows protected your PC". Choose **More info → Run anyway**.

### Requirements

| | |
|---|---|
| OS | Windows 10 or Windows 11, x64 |
| Hardware | Intel-based Mac with Boot Camp and the Apple SMC device |
| Install | Administrator rights (UAC) for the installer only |
| Runtime | Nothing else — the VC++ runtime and SMC driver are bundled |
| Tested | iMac14,2, Windows 10 Pro 19045 |

Apple Silicon Macs do not support Boot Camp; this project targets Intel Macs.
Other Intel models should work when the SMC exposes the standard fan and sensor
keys, but only the iMac14,2 is verified.

### What the installer does

- Installs the app and the **Microsoft Visual C++ 2015–2022 x64 runtime** (local
  DLLs plus the system installer).
- Ships the **signed 32 KB `applesmc.sys`** kernel driver and creates the
  `AppleSMC` service pointing at the local copy, set to **AUTO_START**, so the
  app can open the SMC at login **without UAC prompts**.
- Disables conflicting Macs Fan Control background instances and startup
  entries so macndowsfan has exclusive SMC access.
- Adds Start Menu and Desktop shortcuts, an Apps & features entry, and an
  uninstaller.
- Adds `HKCU\...\CurrentVersion\Run\macndowsfan` with `--startup`, so the app
  starts hidden in the notification area.
- Launches the app when an interactive install finishes.

Upgrades and uninstall require the app to be quit from its tray menu first; the
installer never force-kills it. Uninstalling keeps your settings by default and
removes the `AppleSMC` service only when it points at macndowsfan's own driver
copy.

## Quick start

1. Install and launch **macndowsfan**.
2. Pick a preset in the **PROFILE** row, or choose a mode and sensor manually.
3. Close the window with **X** — the app keeps running in the tray and keeps
   applying your profile.
4. Use **Quit** (header or tray menu) to hand the fans back to firmware.

**Restore auto** in the tray menu, or the header button, returns to firmware fan
control immediately without closing the app.

## Fan control

| Mode | Behavior |
|------|----------|
| Automatic | Firmware fan control |
| Constant | Fixed RPM, clamped to the fan's SMC-reported safe min/max |
| Sensor | Start/full-speed temperatures mapped onto a live fan curve |

The control loop samples the SMC and evaluates sensor curves **every second**.
The control sensor is smoothed with an EMA and the fan target uses a 30 RPM
deadband, so the fan does not chase SMC noise. Forced targets are checked
against the SMC on every tick and reapplied if they drift. If the control sensor
is missing or invalid, sensor mode commands maximum fan speed until a valid
reading returns.

### Fan profiles

The PROFILE row is a one-click preset selector. The selection is stored in
`settings.json`; changing the mode, sensor, or a slider afterwards switches the
profile to **Custom**.

| Profile | Behavior |
|---------|----------|
| Auto | Firmware fan control |
| Quiet | Sensor curve, CPU proximity (TC0P) 65 → 90 °C |
| Balanced | Sensor curve, CPU proximity (TC0P) 55 → 85 °C |
| Gaming | Sensor curve, GPU core (TG0d) 65 → 85 °C |
| Max | Constant maximum RPM (2640) |
| Custom | Your own mode, sensor, and temperatures |

At idle the Gaming profile leaves the fan at 1200 RPM; during a game the GPU die
temperature rises and the target ramps toward 2640 RPM. Presets check for their
required sensor before applying: Quiet and Balanced need `TC0P`, Gaming needs
`TG0d`. Unavailable presets are disabled and explain why instead of silently
falling back.

## Monitoring and history

- The bento dashboard has a live RPM gauge with fill bar and target, a hottest
  sensor feature tile, temperature cards with sparklines, and system metric
  tiles for **CPU load**, **CPU clock**, and **memory** use.
- Temperature sensors are shown with friendly names and keep the raw SMC key
  underneath; hovering a card explains the sensor. Click a sensor to follow it
  in the profile and compact widget.
- Every series keeps up to **3,600 samples** and is restored from
  `activity.json` on startup. Sparklines show the most recent window; the
  full-history viewer shows the rest.
- Right-click a temperature, fan, or system graph (or use the header menu) to
  open the **full-history viewer**: 1 m / 5 m / 15 m / 1 h / All ranges, a time
  axis, hover crosshair with readout, min/avg/max/σ, range, peak age, and
  per-minute trend. Fan RPM history overlays the commanded target as a dashed
  line.
- **Session statistics** summarize the whole run: peak temperature and its
  sensor, average fan RPM, average CPU load and memory use, uptime, retained
  sample count, and per-sensor / per-fan / per-metric statistics.
- History can be cleared from the statistics dialog, and any range can be
  exported to **CSV** under `%APPDATA%\MacndowsFan\exports\` with Windows CRLF
  line endings.

## Compact always-on-top widget

The **Widget** button turns the window into a small, frameless panel that stays
above other windows. It has no title bar: drag anywhere on the panel to move it.

- large fan RPM with a fill bar against the fan's min/max range, plus the current
  commanded target;
- the temperature of the sensor selected in the dropdown, coloured green /
  amber / red by the same thresholds as the dashboard;
- a dot and an `AUTO` / `FIX <rpm>` / `SENSOR` label for the active mode;
- a fan picker when the Mac has more than one fan.

The top-right buttons cycle three sizes — **S** 280×118, **M** 330×136, and
**L** 390×160 — expand back to the dashboard, or hide to the notification area.
Expanding restores the dashboard's previous size, position, and maximized state,
and turns always-on-top off. Size, selected sensor, and panel position persist
in `%APPDATA%\MacndowsFan\widget_prefs.json`; without a saved sensor the widget
falls back to the one used by the fan's control profile.

The widget lives inside the main window rather than in a second process, so it
shares the single SMC session and keeps the fan profile running. It paints a
static gradient and rebuilds once per SMC sample, with no charts, animations, or
timers of its own.

## Tray and window behavior

- **Closing the window (X) hides it in the notification area.** The app keeps
  running and keeps applying the current fan profile.
- The tray menu has **Open macndowsfan**, **Restore automatic**, and **Quit
  macndowsfan**. Left-clicking the icon reopens the window.
- The tray tooltip shows RPM, control mode, and the hottest temperature with its
  sensor label and SMC key.
- **Quit** restores firmware fan control (while keeping the saved profile for
  the next launch), destroys the tray icon, and exits.
- Only one instance runs. Launching `macndowsfan.exe` again brings the existing
  window back instead of starting a second copy that would fight over the SMC.
- The installer's startup entry uses `--startup`, so a login launch stays hidden
  in the tray. Run the app without that flag for a visible window.
- Windows may place the new tray icon in the notification overflow (the `^`
  chevron). Drag it onto the taskbar to keep it always visible.

## Settings and data

Everything lives in `%APPDATA%\MacndowsFan\`:

| Path | Contents |
|------|----------|
| `settings.json` | Per-fan profile, mode, sensor, and curve temperatures |
| `activity.json` | Persisted graph history (up to 3,600 samples per series) |
| `widget_prefs.json` | Compact widget size, sensor, and position |
| `macndowsfan.log` | Application log |
| `tray.log` | Tray diagnostics |
| `exports\*.csv` | Exported history ranges |

## Performance

Measured on the iMac14,2 (Core i7-4771):

- one SMC sample and one control tick per second, instead of sampling twice;
- no always-on animations — the gauge and status update once per second rather
  than running at 60 fps forever;
- about **1.7 % of one core** hidden in the tray and **2.3 %** with the
  dashboard visible (previously 52–62 %);
- the compact widget uses about **0.6 % of one core**, against ~10 % for the
  full dashboard.

## Build from source

### Prerequisites

- Windows 10/11 x64, PowerShell 5.1+
- [Flutter](https://docs.flutter.dev/get-started/install/windows) 3.50 or newer
  on `PATH`
- Visual Studio 2022 Build Tools with the **Desktop development with C++**
  workload
- Rust stable, MSVC toolchain:
  `rustup default stable-x86_64-pc-windows-msvc`
- [NSIS](https://nsis.sourceforge.io/) 3.11 for the installer
- For the egui fallback only: the GNU Rust target and MinGW-w64 binutils
  (`dlltool` and `as`)

### App and portable bundle

```powershell
# Build the Rust core DLL, the Flutter app, and the portable bundle in dist\
.\scripts\build_flutter.ps1

# Build and launch it
.\scripts\build_flutter.ps1 -Run
```

The script builds `macndowsfan_core.dll` with MSVC, runs
`flutter build windows --release`, copies the DLL next to the runner, and
assembles the portable bundle in `dist\`. The window is 1180×880 with a dark DWM
title bar, the app icon from `assets\macndowsfan.ico`, and the native title
**macndowsfan**.

### Installer

Build the app first, then:

```powershell
.\scripts\build_installer.ps1
```

The script verifies the prerequisites in `installer\redist\`, ensures the VC++
runtime DLLs and `applesmc.sys` are present in `dist\`, invokes NSIS, and writes
the setup binary to `installer\output\` and `dist\`.

### egui fallback and diagnostics

The original lightweight egui frontend and the `--probe` / `--selftest` CLI
tools build with the GNU Windows target, no Visual Studio required:

```powershell
.\build.ps1 -Release
```

`build.ps1` adds MinGW-w64 binutils (expected in
`%TEMP%\kilo\winlibs\mingw64\bin`) to `PATH`; the `windows` crate's
`raw-dylib` output needs `dlltool` and `as`.

### Icon

```powershell
.\scripts\make_icon.ps1
```

Regenerates `assets\macndowsfan.ico` (16–256 px) and `assets\macndowsfan.png`.
Copy the ICO to `flutter_ui\windows\runner\resources\app_icon.ico` and rebuild to
update the executable and window icon.

### Tests

```powershell
cargo test
cd flutter_ui; flutter test
```

The Rust suite covers SMC codecs, fan-machine restoration and safety behavior,
host metrics, and FFI lifecycle. The Flutter suite covers the dashboard at
1180×880 and its 900×620 minimum, compact widget sizes, history statistics,
activity persistence, and preset availability.

## Architecture

```text
src/                    Rust core + egui frontend
  smc.rs                APPLESMC IOCTL protocol, value codecs
  machine.rs            fan discovery, modes, targets, safety clamps
  sensors.rs            curated temperature key detection
  sysmon.rs             CPU load/clock and memory metrics
  config.rs             %APPDATA% settings + log
  ffi.rs                C ABI (mf_*) used by Flutter
  worker.rs             sampling and control thread
  win.rs                Win32 helpers
  lib.rs                shared core
  main.rs / app.rs      egui frontend + --probe / --selftest
flutter_ui/             Flutter UI (Dart, Windows runner)
  lib/dashboard.dart    bento dashboard
  lib/compact_monitor.dart  always-on-top widget
  lib/activity_store.dart   persisted graph history
  lib/history_stats.dart    min/avg/max, σ, trend
  lib/widgets/          gauge, charts, cards, dialogs
installer/              NSIS script + redist driver/runtime
assets/                 app icon and PNG mark
scripts/                build_flutter.ps1, build_installer.ps1, make_icon.ps1
dist/                   portable app + installer (build output, not tracked)
```

Flutter calls the core through `dart:ffi` (`flutter_ui/lib/core_ffi.dart`):

| Function | Purpose |
|----------|---------|
| `mf_create` / `mf_destroy` | open/close an SMC session |
| `mf_version` | report the core version |
| `mf_sample` | JSON snapshot: fans (RPM, target, min/max, forced), temperatures |
| `mf_sys_metrics` | JSON snapshot: CPU load, CPU clock, memory |
| `mf_tick` | run one control tick |
| `mf_get_settings` / `mf_apply` | load/apply the per-fan profile |
| `mf_restore_auto` | clear forced modes **and** reset the profile to Automatic |
| `mf_suspend` | clear forced modes but keep the saved profile (used on Quit) |
| `mf_reconnect` | reopen `\\.\APPLESMC` after errors |
| `mf_free_string` | free returned UTF-8 strings |

## How the SMC is accessed

The IOCTL protocol and the `\\.\APPLESMC` device were recovered from
`applesmc.sys` (CrystalBit Solutions, signed) and `MacsFanControl.exe`:

| IOCTL | Input | Output |
|-------|-------|--------|
| `0x00220000` | `u32 key, u8 size` | up to 32 data bytes |
| `0x00220004` | `u32 key, u8 size, u8 data[]` | 1 status byte |
| `0x00220008` | `u32 index` | 4 key characters |
| `0x0022000C` | `u32 key` | `u8 size, u8 type[4], u8 attrs` |
| `0x00220020` | — | 1 byte (init/wake) |

iMac14,2 uses a single fan (`Main`) and the global `FS!` forced bitmask (the
fourth character of that SMC key is a space). Fan keys: `FNum`, `F<i>ID`,
`F<i>Ac`, `F<i>Mn`, `F<i>Mx`, `F<i>Tg`; per-fan `F<i>Md` is used on Macs that
have it. If a counted fan's per-fan mode key cannot be verified, the app reports
an error rather than assuming a shared key. Encodings: `fpe2` (14.2 fixed
point), `flt` (big-endian IEEE-754, with a trailing space in the SMC key), and
`sp78` (8.8 signed temperatures).

### Temperature sensor audit (iMac14,2)

A full 632-key SMC scan (`scripts/scan_smc_temps.ps1`, run with the app closed)
identified 23 valid temperature keys:

- **CPU:** `TC0P` CPU area, cores `TC0c`/`TC1c`/`TC2c`/`TC3c`, package `TCXc`,
  graphics `TCGc`, uncore `TCSc`;
- **GPU:** `TG0P` GPU area, `TG0d` GPU core, `TG0D`/`TG0E`/`TG0F` GPU secondary
  1–3;
- `TM0P`–`TM3P` RAM slots 1–4, `TA0P` room air, `Tp2H` power supply,
  `TH1A`/`TH1B` drive bay 1/2, `TL0P` screen panel, `Tb0P` Thunderbolt.

Key case matters: the CPU cores are lowercase `TC0c`…`TC3c`; the uppercase
`TC0C` keys do not exist on this model. `TC0E`, `TC0F`, `TH0P`, and several other
`TH*` keys exist but return unpopulated values (−7/−26/−127 °C) and are filtered.
The runtime filter also rejects anything outside 0…110 °C.

Cross-check: `TG0d` (GPU die) reads ~55 °C while `nvidia-smi` reports 54 °C;
`TG0P` (GPU proximity) is a few degrees below. `TG0D`/`TG0E`/`TG0F` are
different GPU sensors (≈61–65 °C), so their labels are intentionally neutral.

## Diagnostics

```powershell
.\target\debug\macndowsfan.exe --probe      # writes %APPDATA%\MacndowsFan\probe.txt
.\target\debug\macndowsfan.exe --selftest   # 1500 RPM for 6 s, then Automatic
```

`--probe --stop-mfc --elevate` force-closes Macs Fan Control and dumps the SMC
state when its tray icon is hard to reach.

## Troubleshooting

- **"SMC unavailable" on launch.** Confirm the driver service is installed and
  running (`sc query AppleSMC`), close Macs Fan Control and other fan tools, and
  use **Retry connection**. The log at `%APPDATA%\MacndowsFan\macndowsfan.log`
  has the underlying error.
- **Upgrade or uninstall fails.** Quit macndowsfan from its tray menu first; the
  installer refuses to force-kill the app because that could leave a forced fan
  target behind.
- **Fans stay at the last forced speed after a crash.** Reboot, or reopen the
  app and choose **Automatic**.
- **Tray icon hidden.** Check the notification overflow (`^`) and drag the icon
  onto the taskbar.
- **Start over.** Quit the app, remove `%APPDATA%\MacndowsFan\settings.json` (and
  optionally `activity.json`), and relaunch.

## Safety

- Manual control requires finite, positive SMC-reported min/max limits and a
  supported target key. If these cannot be verified, the app refuses to force
  that fan; reconnect after the SMC is available.
- All fans counted by `FNum` must have their mode restored and verified before
  Quit reports success. If `FNum` cannot be read, the app cannot confirm that
  firmware control has been restored.
- Forced fan targets are checked against the SMC on each control tick and
  reapplied if they drift from the last commanded value.
- Closing the window only hides it to the tray and keeps the active profile.
  Use **Quit** (tray or header) to restore Automatic fan control.
- If the control sensor is unavailable or returns an invalid reading, sensor
  mode commands maximum fan speed until a valid reading returns.
- Quit reports a failure and keeps the app running if it cannot confirm that
  firmware control was restored. Restore the SMC connection and retry.
- If the process is killed (Task Manager), a forced target can remain in the
  SMC. Reboot or reopen the app and choose Automatic.
- Forcing fans bypasses firmware thermal policy — use sane values.

## License

MIT — see [LICENSE](LICENSE).

macndowsfan is not affiliated with Crystalidea. The project does not bundle or
redistribute Macs Fan Control. The installer bundles the signed `applesmc.sys`
driver from `installer/redist/` and provisions the SMC service from that local
copy, so Macs Fan Control is not required.

See [CHANGELOG.md](CHANGELOG.md) for release notes.
