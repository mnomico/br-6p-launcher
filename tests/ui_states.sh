#!/usr/bin/env bash
# Screenshots of every state of the interface, in English and Spanish, over fake
# folders (needs xvfb-run). Leaves them in OUT_DIR. With THEME_EXE, the look of
# that game (a Buckshot Roulette.exe); the folders stay fake.
#   [THEME_EXE=GAME_EXE] tests/ui_states.sh OUT_DIR
set -euo pipefail
GODOT="${GODOT:-godot}"
OUT="$(realpath -m "${1:?Usage: tests/ui_states.sh OUT_DIR}")"
cd "$(dirname "$0")/.."
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"
"$GODOT" --headless --path . -s res://tests/make_ui_states.gd -- "$WORK" > /dev/null 2>&1
for state in ok no_game game_changed foreign_override; do
	for lang in en es; do
		xvfb-run -a -s "-screen 0 1280x800x24" "$GODOT" --rendering-driver opengl3 --path . -- ui \
			--home="$WORK/$state/home" --config="$WORK/$state/config.cfg" --store="$WORK/$state/store" \
			--language="$lang" --path-style=native --no-update ${THEME_EXE:+--theme-exe="$THEME_EXE"} --screenshot="$OUT/$state-$lang.png" > /dev/null 2>&1
	done
done
ls "$OUT"
