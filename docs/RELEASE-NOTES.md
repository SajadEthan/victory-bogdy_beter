# cyberpunk-rdna2 Core 5 — Cyberpunk Launcher & F10 Theme (3.1.1)

Fifth installable build for the RX 6800 XT (RDNA 2) profile. It keeps the Core 1–4 stability/branding, glass/tree fixes, RX 6800 XT RT presets and FSR 4.1.2 / Frame Generation fixes, and adds the branded cyberpunk-rdna2 desktop launcher and a complete default cyberpunk-rdna2 theme for the F10 Bogdy Menu.

## What is in this release

- Full Windows x64 (x86-64-v3) package based on VIctory Bogdy 3.1.1 Deluxe.
- **cyberpunk-rdna2 Windows desktop launcher:**
  - `cyberpunk-rdna2-launcher.exe` (compiled WinExe stub with the cyberpunk-rdna2 icon/product metadata, launching the WPF PowerShell UI) and `CYBERPUNK-RDNA2-LAUNCHER.cmd` fallback.
  - Uniform `cyberpunk-rdna2` brand: window title, icon, header logo (neon V with palm and city skyline and `CYBERPUNK-RDNA2` wordmark), product/status labels.
  - Cyberpunk neon-city style: black/violet ground, neon magenta/violet/warm pink/cyan palette, animated city backdrop (scanlines, neon particles, pulsing glow), glass panels, digital `< value >` selectors, hover/press neon animations.
  - Full **English and Persian** interface (RTL Persian), switchable at runtime and persisted.
  - **Game folder detection:** saved launcher config, `VICTORY_GAME_DIR`, `game-folder.txt`, official launcher config, common drive/Epic/Steam paths, plus Browse folder picker.
  - **RX 6800 XT presets:** Xbox Series S (`ray_tracing=series-s`, clarity, FSR Balanced, 2x FG), PS5 (`ray_tracing=ps5`, highest, FSR Quality, 2x FG) and PS5 Pro (`ray_tracing=ps5-pro`, highest, FSR Ultra Quality, 2x FG), each also setting FSR 4/HUDless/sharpen 0.2/texture detail/motion blur/anisotropy coherently.
  - **Upscaling & Frame Generation controls:** upscaler (FSR/XeSS/default), FSR version (4/3.1), upscaler mode, sharpening, frame generation (off/2x/3x/4x/6x), frame generator (FSR/XeSS/Bogdy/DLSS), FSR HUDless.
  - **Ray tracing & quality controls:** ray tracing (off/lite/full/series-s/ps5/ps5-pro), image preset, texture detail, motion blur, anisotropy.
  - **Settings backup/restore:** every write preserves comments/other rows, makes a timestamped backup under `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\backups\`, and restore creates a safety backup first.
  - **Safe shader cache prepare:** runs `scripts\PREPARE_AMD.ps1 -GameDirectory ...` (existing cache preserved; uses the official start dependencies if PowerShell 7 is not installed).
  - **Run game:** runs `scripts\PLAY_AMD.ps1 -GameDirectory ...` without custom data/cache paths, so existing install paths, saves, `settings.ini` and shader cache remain untouched.
- **Complete default F10 Bogdy Menu theme `cyberpunk-rdna2`:**
  - Installed at `mods\BogdyMenu\themes\cyberpunk-rdna2.ini` with its logo/banner/background/selection images under `mods\BogdyMenu\themes\cyberpunk-rdna2\` (matching the engine's `menu_theme.rs` and the original package layout; a legacy `mods\BogdyMunu` folder is also handled if present).
  - Same neon palette, frosted glass panels/description, glowing frame, neon selection plate, new logo/banner, rain particles, 30 fps animation, smooth selection/open fades; every Bogdy Menu option and page stays visible.
  - Set as the shipped default for new packages (also when the menu has no `settings.ini` yet, and by the launcher when the current theme is still the old `bogdy_neon_rosa.ini`/`victory_deluxe.ini` default, with a `settings.ini.bak-cyberpunk-rdna2` backup); a player-chosen theme is never overwritten.
- **Core 2–4 kept:** FSR 4.1.2 input fit and mask defaults, HUDless default on AMD, temporal pause reset, FG input sizing/copies, pool/ring trim, FSR 3.1 FG fallback documentation, RDNA 2 LOD depth-reject tree shaders, descriptor-slot in-flight hold, three RX 6800 XT RT presets.
- Existing saves, settings paths, shader-cache paths, `BOGDY_*` technical identifiers and engine filenames preserved.

## Assets

- `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core5.zip` — extract and run `cyberpunk-rdna2-launcher.exe` (or `CYBERPUNK-RDNA2-LAUNCHER.cmd`), `RUN-CYBERPUNK-RDNA2.cmd`, `PLAY.cmd` or one of the `PLAY-RT-*.cmd` preset launchers.
- `SHA256SUMS.txt` — SHA-256 of the ZIP and `victory-amd.exe`.
- Package docs: `CYBERPUNK-RDNA2-README.md`, `LAUNCHER.md`, `FSR-FG-RDNA2.md`, `RT-PRESETS.md`, `ROLLBACK.md`, `TEST-REPORT.md`.

## Validation status

Built and tested on a Windows GitHub Actions runner: the launcher SelfTest runs on Windows PowerShell 5.1 (bilingual key parity, theme/asset presence, INI update/backup/restore with comments preserved, preset/choice validation, default-theme application without overwriting chosen themes); the .NET Framework `csc.exe` stub compiles with the generated icon; all Core 1–4 unit tests still run; the patched engine builds via `scripts/BUILD_AMD.ps1` and packages the Core 5 ZIP. No physical RX 6800 XT/Windows desktop was available in the build environment, so visual rendering of the WPF window/animations and F10 theme artwork on hardware was not inspected; those are validated by build + SelfTest only.

## Scope

This cumulative build covers the RDNA 2 core, branding/theme, glass/tree fixes, RDNA 2 RT presets, FSR 4.1.2 / Frame Generation fixes and the cyberpunk-rdna2 launcher with the default F10 theme. The benchmark/recovery/update center is a separate roadmap milestone.
