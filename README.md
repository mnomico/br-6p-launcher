# BR 6P Launcher

Launcher for the Buckshot Roulette 6 player mod, for Windows and Linux. It finds the game you installed with Steam, builds the mod on your machine and starts it. It never modifies the game's `.exe` and never distributes game files.

> Work in progress: a guide for players comes with the first release.

## How it works

The mod packages published in this repo's releases carry no bytes of the game: a manifest, one VCDIFF delta per game file the mod modifies, the mod's new files and a loader. The launcher:

1. reads the original files from the pack embedded in the game's `.exe` and checks their MD5;
2. applies the deltas and writes `mod.pck` with `PCKPacker`;
3. writes, next to the game's `.exe`, an `override.cfg` and a `br6p/` folder with the loader, `mod.pck` and the install state.

The game only loads the mod when it starts with `--mod6p`. Started from Steam as usual, it is the original game.

## Development

The project must stay on **Godot 4.1** (4.1.1): `PCKPacker` has to write the pack format that the game reads.

- Headless install: `godot --headless --path . -- install --package=PACKAGE.zip --game=GAME_DIR [--exe=PACK_FILE] [--path-style=windows|proton|native]`
- Tests (fake Steam and game folders in a temporary directory): `godot --headless --path . -s res://tests/run_tests.gd`
- VCDIFF fixtures, regenerated with `xdelta3`: `tests/fixtures/make_fixtures.sh`
- Screenshots of every state of the window, in English and Spanish, over fake folders (needs `xvfb-run`): `GODOT=godot tests/ui_states.sh OUT_DIR`
