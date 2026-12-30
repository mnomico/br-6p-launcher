# Buckshot Roulette 6 Player Mod

Play Buckshot Roulette's multiplayer with **5 or 6 players** instead of 4, on a hexagonal table. The mod also replaces the jammer with a wine bottle you throw at a rival's head.

This launcher finds the game you installed with Steam, builds the mod on your machine and starts it. It never modifies the game's files and never distributes them: you need your own copy of Buckshot Roulette on Steam.

## Install

1. Download the launcher from the [latest release](https://github.com/mnomico/br-6p-launcher/releases/latest):
   - **Windows:** [`br-6p-launcher.exe`](https://github.com/mnomico/br-6p-launcher/releases/latest/download/br-6p-launcher.exe). It runs without installing anything.
   - **Linux:** [`BR-6P-Launcher-x86_64.AppImage`](https://github.com/mnomico/br-6p-launcher/releases/latest/download/BR-6P-Launcher-x86_64.AppImage). Make it executable (`chmod +x BR-6P-Launcher-x86_64.AppImage`, or from your file manager's properties) and open it. AppImages need FUSE: if it doesn't open, install `fuse2` (Arch), `libfuse2` (Debian, Ubuntu) or `fuse` (Fedora).
2. Open it. It finds Steam and the game by itself, also in a secondary Steam library. If it doesn't, pick the **Steam folder** or the **Game folder** by hand; it remembers them.
3. When the status lines at the bottom left are white (not red), click **PLAY WITH THE MOD**.

The launcher downloads every new version of the mod by itself. Without internet it keeps using the last one it downloaded.

### Windows SmartScreen

The `.exe` isn't signed, so Windows may show "Windows protected your PC". Click **More info** and then **Run anyway**. The launcher's code is all in this repo.

## Playing

- **Play with the mod** starts the game through Steam with the mod. On Linux the game runs under Proton, as usual.
- **Open the original** starts the normal game. Started from Steam as usual, it's the original game too: you can keep playing with people who don't have the mod.
- Everybody in a lobby needs the same version of the mod: the host rejects players with another version or with the original game. The game's main menu shows the mod version next to the game's, for example `v2.2.0.6 · 6P MOD v0.3.0`.
- If Steam updates the game and the update touches files the mod changes, the launcher won't start the mod until a new version of the mod comes out. You can still open the original.
- If you added `--mod6p` to the game's launch options in Steam and the mod is out of date, the game starts as the original and the menu tells you so.

## Uninstall

Use **Uninstall the mod** at the bottom right of the launcher. It removes only the files it installed (`override.cfg` and the `br6p` folder next to the game's `.exe`) and leaves anything that changed since. Then delete the launcher.

## Bug reports

Open an [issue](https://github.com/mnomico/br-6p-launcher/issues) with what happened, your system (Windows or Linux) and the versions the launcher and the game's menu show. If something failed during a match or in the lobby, attach the game's logs: **Save the game's logs**, at the bottom right of the launcher, leaves a `.txt` on your desktop. It replaces player names, Steam and lobby IDs, IP addresses and your system user name, but take a look before you post it. The game keeps only the last few sessions, so save them soon.

## Credits

- Buckshot Roulette by Mike Klubnika and CRITICAL REFLEX. This mod isn't affiliated with them.
- Wine bottle: [Wine Bottles 01](https://polyhaven.com/a/wine_bottles_01) by Poly Haven (CC0).
- Icon: a render of the game's shotgun and the mod's wine bottle.
- Built with [Godot Engine](https://godotengine.org).

## How it works

The mod packages in this repo's releases carry no bytes of the game: a manifest, one VCDIFF delta per game file the mod modifies, the mod's new files and a loader. The launcher:

1. reads the original files from the pack embedded in the game's `.exe` and checks their MD5;
2. applies the deltas and writes `mod.pck`;
3. writes, next to the game's `.exe`, an `override.cfg` and a `br6p/` folder with the loader, `mod.pck` and the install state.

The game loads the mod only when it starts with `--mod6p`, which the launcher adds.

## Development

The project must stay on **Godot 4.1** (4.1.1): `PCKPacker` has to write the pack format that the game reads.

- Headless commands (`install`, `prepare`, `locate`, `uninstall`, `launch`): see `main.gd`.
- Tests, over fake Steam and game folders in a temporary directory: `godot --headless --path . -s res://tests/run_tests.gd`
- VCDIFF fixtures, regenerated with `xdelta3`: `tests/fixtures/make_fixtures.sh`
- Screenshots of every state of the window, in English and Spanish (needs `xvfb-run`): `GODOT=godot tests/ui_states.sh OUT_DIR`
- Build the `.exe` and the AppImage: `packaging/build.sh` (needs the official 4.1.1 export templates and `appimagetool`).
- Releases: bump `LAUNCHER_VERSION` in `src/updater.gd`, push a `launcher-vX.Y.Z` tag, and GitHub Actions creates a draft release. Go through [the release checklist](docs/release-checklist.md) before publishing it. The latest launcher release is always the repo's **Latest** release, so the install links above keep working; mod releases are published with `--latest=false`.
