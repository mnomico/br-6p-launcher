class_name LauncherConfig
extends RefCounted
## What the launcher remembers between runs, in user://config.cfg: the Steam and
## game folders picked by hand (empty to find them on their own) and the last mod
## version it downloaded.

const DEFAULT_PATH := "user://config.cfg"

var path := DEFAULT_PATH
var steam_dir := ""
var game_dir := ""
var mod_version := ""


static func load_from(file := DEFAULT_PATH) -> LauncherConfig:
	var config := LauncherConfig.new()
	config.path = file
	var cfg := ConfigFile.new()
	if cfg.load(file) == OK:
		config.steam_dir = cfg.get_value("folders", "steam", "")
		config.game_dir = cfg.get_value("folders", "game", "")
		config.mod_version = cfg.get_value("mod", "version", "")
	return config


func save() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("folders", "steam", steam_dir)
	cfg.set_value("folders", "game", game_dir)
	cfg.set_value("mod", "version", mod_version)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return cfg.save(path) == OK


## The game folder: the one picked by hand if it has the game, otherwise the one
## found in the Steam folder picked by hand, otherwise in the Steam found on its own.
func resolve_game_dir(home := OS.get_environment("HOME")) -> String:
	if game_dir != "":
		var picked := SteamLocator.game_dir_in(game_dir)
		if picked != "":
			return picked
	var steam := resolve_steam_dir(home)
	return SteamLocator.find_game(steam) if steam != "" else ""


func resolve_steam_dir(home := OS.get_environment("HOME")) -> String:
	if steam_dir != "" and SteamLocator.is_steam_dir(steam_dir):
		return steam_dir
	return SteamLocator.find_steam(home)
