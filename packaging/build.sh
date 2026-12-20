#!/usr/bin/env bash
# Exports the launcher for Windows (one .exe with the pack embedded) and Linux
# (an AppImage) into build/. Needs Godot 4.1.1 with its official export templates
# installed, rcedit and wine set in the editor settings (for the .exe icon),
# python3 with pefile, and appimagetool.
#   GODOT=godot APPIMAGETOOL=appimagetool packaging/build.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
APPIMAGETOOL="${APPIMAGETOOL:-appimagetool}"
rm -f build/windows/br-6p-launcher.exe build/linux/br-6p-launcher.x86_64 build/BR-6P-Launcher-x86_64.AppImage
mkdir -p build/windows build/linux
"$GODOT" --headless --editor --path . --quit > /dev/null 2>&1 || true   # imports the resources
"$GODOT" --headless --path . --export-release Windows build/windows/br-6p-launcher.exe
"$GODOT" --headless --path . --export-release Linux build/linux/br-6p-launcher.x86_64
[ -f build/windows/br-6p-launcher.exe ] && [ -f build/linux/br-6p-launcher.x86_64 ] || { echo "The export failed" >&2; exit 1; }
python3 packaging/fix_exe_icon.py build/windows/br-6p-launcher.exe

APPDIR="$(mktemp -d)/AppDir"
mkdir -p "$APPDIR/usr/bin"
cp build/linux/br-6p-launcher.x86_64 "$APPDIR/usr/bin/br-6p-launcher"
cp packaging/appimage/AppRun packaging/appimage/br-6p-launcher.desktop "$APPDIR/"
cp icon.png "$APPDIR/br-6p-launcher.png"
ARCH=x86_64 $APPIMAGETOOL "$APPDIR" build/BR-6P-Launcher-x86_64.AppImage
echo "Built build/windows/br-6p-launcher.exe and build/BR-6P-Launcher-x86_64.AppImage"
