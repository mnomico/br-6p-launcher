class_name Installer
extends RefCounted
## Installs the mod next to the game, never touching the game's .exe:
## - override.cfg, which Godot reads at startup: the loader as a new autoload
##   with an absolute path, the mod's new global classes and its project settings;
## - br6p/: loader.gd, mod.pck and install.json (the install state).
## The game only loads the mod when it starts with --mod6p. Without it, or if the
## loader is missing, it is the original game.

const MOD_DIR := "br6p"
const OVERRIDE := "override.cfg"
const STATE := "install.json"
const LOADER_AUTOLOAD := "BR6PLoader"
const EXE_NAME := "Buckshot Roulette.exe"

const ERR_FOREIGN_OVERRIDE := "foreign_override"
const ERR_NO_GAME := "no_game"

## How the override.cfg writes absolute paths: as they are on Windows; under
## Proton, the Linux path with Z: in front, because Wine maps Z: to /; native, for
## a Linux build of the game (only the tests use one).
enum PathStyle { WINDOWS, PROTON, NATIVE }


## On Windows the game runs natively; on Linux it only exists for Windows, so it
## runs under Proton.
static func default_path_style() -> PathStyle:
	return PathStyle.WINDOWS if OS.get_name() == "Windows" else PathStyle.PROTON


static func exe_path(game_dir : String) -> String:
	return game_dir.path_join(EXE_NAME)


## True when there is an override.cfg that this launcher didn't write.
static func has_foreign_override(game_dir : String) -> bool:
	var path := game_dir.path_join(OVERRIDE)
	if not FileAccess.file_exists(path):
		return false
	var cfg := ConfigFile.new()
	return cfg.load(path) != OK or not cfg.has_section_key("autoload", LOADER_AUTOLOAD)


## Builds and installs the package. exe is the file with the game's pack (by
## default the game's .exe in game_dir).
static func install(package : ModPackage, game_dir : String, exe := "", path_style := default_path_style()) -> ModBuilder.Result:
	var r := ModBuilder.Result.new()
	if exe == "":
		exe = exe_path(game_dir)
	if has_foreign_override(game_dir):
		r.error = ERR_FOREIGN_OVERRIDE
		r.detail = game_dir.path_join(OVERRIDE)
		return r
	var game := PackReader.open(exe)
	if game == null:
		r.error = ERR_NO_GAME
		r.detail = exe
		return r
	var mod_dir := game_dir.path_join(MOD_DIR)
	DirAccess.make_dir_recursive_absolute(mod_dir)
	r = ModBuilder.build(package, game, mod_dir.path_join("mod.pck"))
	if not r.ok():
		return r
	var loader := FileAccess.open(mod_dir.path_join("loader.gd"), FileAccess.WRITE)
	if loader == null:
		return _write_error(mod_dir.path_join("loader.gd"))
	loader.store_buffer(package.read("loader.gd"))
	loader.close()
	if not write_override(game_dir, path_style, package.global_script_classes(), package.settings()):
		return _write_error(game_dir.path_join(OVERRIDE))
	var state := {
		"mod_version": package.version(),
		"exe_size": FileAccess.open(exe, FileAccess.READ).get_length(),
		"exe_mtime": FileAccess.get_modified_time(exe),
		"path_style": path_style,
		"global_script_classes": package.manifest.get("global_script_classes", []),
		"settings": package.manifest.get("settings", {}),
		"files": {},
	}
	for rel in [OVERRIDE, MOD_DIR + "/loader.gd", MOD_DIR + "/mod.pck"]:
		state["files"][rel] = FileAccess.get_md5(game_dir.path_join(rel))
	var f := FileAccess.open(mod_dir.path_join(STATE), FileAccess.WRITE)
	if f == null:
		return _write_error(mod_dir.path_join(STATE))
	f.store_string(JSON.stringify(state, "\t"))
	f.close()
	r.rebuilt = true
	return r


## Leaves the mod ready to start, doing as little as possible: if the .exe has the
## size and date of the install state and the mod version didn't change, it's
## ready without reading the game's pack. Otherwise it reads the pack index, checks
## the MD5 of the files the mod touches and the engine version, and rebuilds.
## Strict: if anything doesn't match, it installs nothing.
static func prepare(package : ModPackage, game_dir : String, exe := "", path_style := default_path_style()) -> ModBuilder.Result:
	if exe == "":
		exe = exe_path(game_dir)
	refresh_override(game_dir, path_style)
	if is_up_to_date(package, game_dir, exe):
		return ModBuilder.Result.new()
	return install(package, game_dir, exe, path_style)


## If the game folder moved (for example, the Steam library), rewrites the
## override.cfg with the loader's new absolute path. Returns whether it rewrote it.
## Only touches an override.cfg that this launcher wrote.
static func refresh_override(game_dir : String, path_style : PathStyle) -> bool:
	var state := read_state(game_dir)
	var path := game_dir.path_join(OVERRIDE)
	if state.is_empty() or not FileAccess.file_exists(path) or has_foreign_override(game_dir):
		return false
	var cfg := ConfigFile.new()
	cfg.load(path)
	if cfg.get_value("autoload", LOADER_AUTOLOAD, "") == "*" + loader_path(game_dir, path_style):
		return false
	if not write_override(game_dir, path_style, ModPackage.classes_from(state.get("global_script_classes", [])), ModPackage.settings_from(state.get("settings", {}))):
		return false
	state["path_style"] = path_style
	state["files"][OVERRIDE] = FileAccess.get_md5(path)
	var f := FileAccess.open(game_dir.path_join(MOD_DIR).path_join(STATE), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state, "\t"))
	f.close()
	return true


static func is_up_to_date(package : ModPackage, game_dir : String, exe : String) -> bool:
	var state := read_state(game_dir)
	var f := FileAccess.open(exe, FileAccess.READ)
	if state.is_empty() or f == null:
		return false
	if f.get_length() != int(state.get("exe_size", -1)) or FileAccess.get_modified_time(exe) != int(state.get("exe_mtime", -1)):
		return false
	if state.get("mod_version", "") != package.version():
		return false
	var files : Dictionary = state.get("files", {})
	for rel in files:
		if not FileAccess.file_exists(game_dir.path_join(rel)):
			return false
	return true


## Install state of game_dir, or {} if the mod isn't installed there.
static func read_state(game_dir : String) -> Dictionary:
	var path := game_dir.path_join(MOD_DIR).path_join(STATE)
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Writes override.cfg with the loader's absolute path in the given style.
static func write_override(game_dir : String, path_style : PathStyle, classes : Array, settings : Dictionary) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("", "_global_script_classes", classes)
	cfg.set_value("autoload", LOADER_AUTOLOAD, "*" + loader_path(game_dir, path_style))
	for key in settings:
		var parts : PackedStringArray = key.split("/", true, 1)
		cfg.set_value(parts[0], parts[1], settings[key])
	return cfg.save(game_dir.path_join(OVERRIDE)) == OK


static func loader_path(game_dir : String, path_style : PathStyle) -> String:
	var path := game_dir.path_join(MOD_DIR).path_join("loader.gd")
	return "Z:" + path if path_style == PathStyle.PROTON else path


static func _write_error(path : String) -> ModBuilder.Result:
	var r := ModBuilder.Result.new()
	r.error = ModBuilder.ERR_WRITE
	r.detail = path
	return r
