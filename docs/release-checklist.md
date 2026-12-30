# Launcher release checklist

The tests cover the launcher's core over fake folders. Real Steam, Proton, native Windows and the window aren't automated: go through this list on **Windows** and on **Linux** with every launcher release, using the files of the draft release, before publishing it.

## Setup

- [ ] The game is installed with Steam and has been opened once without the mod.
- [ ] There's no `override.cfg` and no `br6p` folder next to `Buckshot Roulette.exe`.

## Opening

- [ ] Windows: `br-6p-launcher.exe` opens (after "More info" → "Run anyway" in SmartScreen).
- [ ] Linux: the AppImage opens.
- [ ] The window is in Spanish with the system in Spanish, and in English otherwise.
- [ ] The window looks like the game's main menu: its font, its hover and click sounds and its cursor. Both status lines at the bottom left are white (not red), the table behind the menu is the one of the latest mod release, and "What's new" opens that release.

## Playing

- [ ] **Play with the mod** closes the launcher and starts the game through Steam (on Linux, under Proton).
- [ ] The menu shows the mod version next to the game's.
- [ ] A 6 player lobby works with the mod.
- [ ] **Open the original** starts the game without the mod: no mod version in the menu.
- [ ] Started from the Steam library as usual, it's the original game.

## Logs

- [ ] After playing, **Save the game's logs** leaves a `.txt` on the desktop and opens that folder.
- [ ] The file has the last session at the end, with no player names, Steam or lobby IDs, IP addresses or system user name.

## Game updated

- [ ] Simulate an update: copy `Buckshot Roulette.exe` aside, then `touch` it (Linux) or change its date (Windows). The launcher rebuilds the mod and both status lines are white.
- [ ] With `--mod6p` in the game's launch options in Steam and the date changed again without opening the launcher, the game starts as the original and the menu shows the "the game was updated" notice, in the game's language (Spanish or English).
- [ ] Remove `--mod6p` from the launch options.

## Uninstall

- [ ] **Uninstall the mod** asks first, then removes `override.cfg` and the `br6p` folder; nothing else in the game folder changes.
- [ ] The game opens from Steam as the original.

## Publishing

- [ ] Publish the draft with **Set as the latest release** checked: the README's install links point to `releases/latest`.
- [ ] The previous launcher shows "A new launcher is available", and it opens this release.
