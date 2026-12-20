extends TestSuite
## The menu's look comes from the game the player has installed, never from the
## launcher: without a usable game the window falls back to plain defaults.


func run() -> void:
	test_no_game()
	test_other_engine()
	test_from_game()


func test_no_game() -> void:
	for exe in ["", path("missing/Buckshot Roulette.exe")]:
		var t := GameTheme.load_from(exe)
		expect([t.from_game, t.font == ThemeDB.fallback_font, t.hover_sound], [false, true, null], "theme: without the game, the default font and no sounds (%s)" % ("no path" if exe == "" else "missing exe"))


func test_other_engine() -> void:
	var exe := path("other_engine/Buckshot Roulette.exe")
	FakeGame.write_exe(exe, theme_files(), "4.2.0")
	expect(GameTheme.load_from(exe).from_game, false, "theme: a game on another engine version isn't mounted")
	expect(ResourceLoader.exists(GameTheme.FONT), false, "theme: nothing of that game becomes visible")


func test_from_game() -> void:
	var shadowing := path("shadowing/Buckshot Roulette.exe")
	var files := theme_files()
	files["res://src/cli.gd"] = "# the game's own file with the same path\n".to_utf8_buffer()
	FakeGame.write_exe(shadowing, files)
	expect(GameTheme.load_from(shadowing).from_game, false, "theme: a game with a file of the launcher's own isn't mounted")
	expect(FileAccess.get_file_as_string("res://src/cli.gd").begins_with("class_name Cli"), true, "theme: the launcher's own files stay its own")
	var exe := path("game/Buckshot Roulette.exe")
	files = theme_files()
	# Every game pack has these, and so does the exported launcher's.
	files["res://.godot/uid_cache.bin"] = PackedByteArray([0, 0, 0, 0])
	files["res://project.binary"] = PackedByteArray([0, 0, 0, 0])
	FakeGame.write_exe(exe, files)
	var t := GameTheme.load_from(exe)
	expect([t.from_game, t.font is FontFile, t.font != ThemeDB.fallback_font], [true, true, true], "theme: the menu font comes from the game (project.binary and the caches in .godot/ don't count as shadowing)")
	expect([t.hover_sound, t.cursor_hover], [null, null], "theme: what the game lacks stays empty")
	expect(GameTheme.load_from(exe).from_game, true, "theme: loading it again works")


## A game pack with only the menu font, imported the way Godot exports it.
func theme_files() -> Dictionary:
	var font_res := path("font.res")
	DirAccess.make_dir_recursive_absolute(root)
	ResourceSaver.save(FontFile.new(), font_res)
	var imported := "res://.godot/imported/fake receipt.otf-test.fontdata"
	var import := "[remap]\n\nimporter=\"font_data_dynamic\"\ntype=\"FontFile\"\npath=\"%s\"\n" % imported
	return {
		GameTheme.FONT + ".import": import.to_utf8_buffer(),
		imported: FileAccess.get_file_as_bytes(font_res),
	}
