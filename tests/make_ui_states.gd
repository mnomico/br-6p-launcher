extends SceneTree
## Prepares fake folders for each state of the interface, to look at them with
## tests/ui_states.sh:  godot --headless --path . -s res://tests/make_ui_states.gd -- ROOT
## Each state ROOT/NAME has home/ (a fake Steam with the game, or nothing) and
## store/ (the downloaded package).


func _init() -> void:
	var root : String = OS.get_cmdline_user_args()[0]
	for state in ["ok", "no_game", "game_changed", "foreign_override"]:
		var dir := root.path_join(state)
		DirAccess.make_dir_recursive_absolute(dir.path_join("store"))
		FakeGame.write_package(dir.path_join("store/package.zip"))
		if state == "no_game":
			DirAccess.make_dir_recursive_absolute(dir.path_join("home"))
			continue
		var steam := dir.path_join("home/.local/share/Steam")
		var files := FakeGame.game_files()
		if state == "game_changed":
			files["res://scripts/a.gd"] = "extends Node\n# updated by Steam\n".to_utf8_buffer()
		var game := steam.path_join("steamapps/common/Buckshot Roulette/Buckshot Roulette_windows")
		FakeGame.write_exe(Installer.exe_path(game), files)
		FakeGame.write(steam.path_join("steamapps/appmanifest_2835570.acf"), "\"AppState\"\n{\n\t\"installdir\"\t\t\"Buckshot Roulette\"\n}\n".to_utf8_buffer())
		if state == "foreign_override":
			FakeGame.write(game.path_join("override.cfg"), "[application]\n\nconfig/x=1\n".to_utf8_buffer())
	quit()
