class_name GameLauncher
extends RefCounted
## Starts the game through Steam, with or without the mod. On Linux the game goes
## through Proton, as when it's started from the Steam library.

const MOD_ARG := "--mod6p"

## Variables that an AppImage adds to the environment and that would break Steam
## if it inherited them.
const APPIMAGE_VARS := ["LD_LIBRARY_PATH", "LD_PRELOAD", "APPDIR", "APPIMAGE", "ARGV0", "OWD",
	"PYTHONHOME", "PYTHONPATH", "PERLLIB", "GSETTINGS_SCHEMA_DIR", "QT_PLUGIN_PATH", "GST_PLUGIN_SYSTEM_PATH",
	"GST_PLUGIN_SYSTEM_PATH_1_0", "GDK_PIXBUF_MODULEDIR", "GDK_PIXBUF_MODULE_FILE"]


## The command that starts the game: [program, args]. os is "Windows" or "Linux";
## from_appimage, whether the launcher runs as an AppImage.
static func command(steam_dir : String, with_mod : bool, os := OS.get_name(), from_appimage := OS.has_environment("APPIMAGE")) -> Array:
	var steam_args := ["-applaunch", str(SteamLocator.APP_ID)]
	if with_mod:
		steam_args.append_array(["--", MOD_ARG])
	if os == "Windows":
		return [steam_dir.path_join("steam.exe"), steam_args]
	var program := "steam"
	var args := steam_args
	if SteamLocator.is_flatpak(steam_dir):
		program = "flatpak"
		args = ["run", SteamLocator.FLATPAK_ID] + steam_args
	if from_appimage:
		var env_args := []
		for v in APPIMAGE_VARS:
			env_args.append_array(["-u", v])
		return ["env", env_args + [program] + args]
	return [program, args]


## Starts the game. Returns false if the process couldn't start.
static func launch(steam_dir : String, with_mod : bool) -> bool:
	var cmd := command(steam_dir, with_mod)
	return OS.create_process(cmd[0], cmd[1]) > 0
