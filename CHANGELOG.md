# Changelog

All notable changes to macndowsfan are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
semantic versioning.

## [0.3.6] - 2026-12-06

### Added

- **Session statistics** panel and dialog: peak temperature with its sensor,
  average fan RPM, average CPU load and memory use, session uptime, retained
  samples, and per-sensor/per-fan/per-metric min, average, max, span and trend.
- **Full-history viewer** with 1 m / 5 m / 15 m / 1 h / All range selection, a
  hover crosshair with value readout, a time axis, min/avg/max/σ, range, peak
  age and per-minute trend, plus CSV export to
  `%APPDATA%\MacndowsFan\exports\`.
- Fan RPM history can be opened from the RPM trend and now overlays the
  commanded target as a dashed line.
- Temperature cards show min/avg/max and a trend indicator, and system metric
  cards show min/avg/max for their recent window.
- Header and right-click menu entries open session statistics; history can be
  cleared from the statistics dialog.

### Changed

- Graph history now retains **3600 samples per series (about one hour at the
  1 s cadence)** and persists across restarts; the sample interval is measured
  so range labels stay accurate.
- The full-history dialog replaces the old simple chart dialog for every
  temperature, fan, and system graph.
- Polished dialogs, popup menus, snackbars, tabs, scrollbars, card hover
  shadows, and pointer feedback across the dashboard.

### Fixed

- Exported history CSV uses Windows `CRLF` line endings.

## [0.3.5] - 2026-12-04

### Added

- New **System monitor** panel with its own graphs for CPU load, current CPU
  clock speed, and memory usage, backed by a new `mf_sys_metrics` core call
  (CPU load and memory via the Windows API, clock via PDH).
- **Right-click any temperature or system graph** to open a full-history view
  with min/avg/max, a large chart, and the retained sample count.
- Temperature, fan, and system history now retain up to 600 samples (sparklines
  still show the most recent 72) and persist across restarts.

## [0.3.4] - 2026-12-04

### Added

- Graph history (temperature sparklines and per-fan RPM/target trends) is now
  saved to `%APPDATA%\MacndowsFan\activity.json` and restored on startup, so
  activity graphs survive restarts.
- The tray icon hover tooltip now shows the hottest temperature and where it is
  (sensor label and key) alongside RPM and control mode.

### Changed

- Every temperature graph now has a fixed, permanent slot: sensors render in a
  stable key order with uniform card heights, so sparklines no longer move or
  resize when the hottest sensor changes.
- The profile card reserves a fixed-height line for availability notes so the
  graphs above it never shift vertically.

## [0.3.3] - 2026-12-04

### Fixed

- Hardened fan restoration, FFI lifecycle cleanup, tray shutdown, compact-window transitions, and installer service recovery.
- Added regression coverage for unreadable fan modes, failed restores, FFI null handles, and elevated argument quoting.
- Updated release packaging and documentation for Flutter 3.50.0 and the 0.3.3 installer artifacts.

## [0.3.2] - 2026-11-19

### Fixed

- Installer no longer fails with "Error opening file for writing:
  applesmc.sys" when upgrading: conflicting fan apps are closed and the
  AppleSMC driver service is stopped (and confirmed STOPPED) before files
  are extracted, so Windows releases the lock on the loaded driver image.
- Dashboard sensors column no longer renders garbled/overlapping charts:
  the hottest-sensor sparkline now has a bounded height inside the scroll
  view, fixing a layout overflow that broke the whole right column in
  release builds.

## [0.3.1] - 2026-11-19

### Changed

- Decluttered the dashboard: tighter header/footer, compact controls, reduced
  non-essential labels, and cleaner status/error copy.
- Enhanced sensor visualizations with richer sparkline graphs (guides, range
  context, selected-sensor cue) and a stronger hottest-sensor view.
- Enhanced fan control graphs with a per-fan RPM trend chart (target line) and
  an improved sensor curve chart showing axis labels, current operating point,
  and actual RPM marker.
- Updated Flutter packaging dependencies for current Dart/Flutter SDK
  compatibility (`tray_manager`, `window_manager`, `cupertino_icons`).

### Fixed

- Removed unsupported `Wrap.crossAlignment` usage that broke release builds on
  newer Flutter SDKs.

## [0.3.0] - 2026-11-12

### Changed

- Redesigned the Flutter dashboard as a bento grid: a compact header bar, a
  hero fan tile with the live RPM gauge, target/peak/load stat tiles, and
  separate profile and control-mode tiles.
- Promoted the hottest temperature sensor to a wide feature tile with a
  `HOTTEST` badge and larger sparkline; the remaining sensors stay in the
  responsive grid.
- Restyled the compact always-on-top widget with rounded reading tiles and a
  tile-style app mark.
- Moved the UI to a dark moss palette with a shared tile gradient, a subtle
  background glow, and tighter chips, sliders and section labels.
- Redrew the app icon as a bento mark: a lime fan tile, teal speed bars, a
  sparkline tile and a gauge-arc tile. Sizes below 48 px drop the fine detail
  and keep the fan hub so the icon stays legible in the tray.

### Added

- Fan presets check for their required sensor before applying. Quiet and
  Balanced need `TC0P`, Gaming needs `TG0d`; unavailable presets are disabled
  and explain why instead of silently falling back.
- Widget tests covering the dashboard at 1180×880 and its 900×620 minimum, plus
  compact S/M/L sizes, and preset availability.

### Fixed

- Header and temperature-header overflows on narrow windows.
- Compact widget clipping at all three sizes.
