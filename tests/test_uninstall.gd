extends TestSuite
## Uninstalling with the hard rules, one test per rule.

var package : ModPackage


func run() -> void:
	FakeGame.write_package(path("mod.zip"))
	package = ModPackage.open(path("mod.zip"))
	test_clean_roundtrip()
	test_changed_file()
	test_dot_dot()
	test_link_outside()
	test_folder_in_list()
	test_exe_in_list()
	test_foreign_file_in_mod_dir()
	test_foreign_override()
	test_relative_game_dir()


func installed(name : String) -> String:
	var game_dir := path(name + "/game")
	FakeGame.write_exe(Installer.exe_path(game_dir), FakeGame.game_files())
	FakeGame.write(game_dir.path_join("steam_api64.dll"), "a game file".to_utf8_buffer())
	Installer.install(package, game_dir, "", Installer.PathStyle.NATIVE)
	return game_dir


## Adds an entry to the install list, as if someone had edited install.json.
func add_to_list(game_dir : String, rel : String, md5 : String) -> void:
	var state := Installer.read_state(game_dir)
	state["files"][rel] = md5
	FakeGame.write(game_dir.path_join("br6p/install.json"), JSON.stringify(state).to_utf8_buffer())


## Every file under dir, as relative path -> MD5 (links listed, never followed).
func snapshot(dir : String, rel := "") -> Dictionary:
	var out := {}
	var d := DirAccess.open(dir.path_join(rel))
	if d == null:
		return out
	d.include_hidden = true
	for f in d.get_files():
		out[rel.path_join(f)] = FileAccess.get_md5(dir.path_join(rel).path_join(f))
	for sub in d.get_directories():
		if FsLinks.is_link(dir.path_join(rel).path_join(sub)):
			out[rel.path_join(sub)] = "link"
		else:
			out[rel.path_join(sub) + "/"] = "dir"
			out.merge(snapshot(dir, rel.path_join(sub)))
	return out


func reasons(r : Uninstaller.Result) -> Dictionary:
	var out := {}
	for s in r.skipped:
		out[s["path"]] = s["reason"]
	return out


func test_clean_roundtrip() -> void:
	var game_dir := path("clean/game")
	FakeGame.write_exe(Installer.exe_path(game_dir), FakeGame.game_files())
	FakeGame.write(game_dir.path_join("steam_api64.dll"), "a game file".to_utf8_buffer())
	var before := snapshot(game_dir)
	Installer.install(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect(snapshot(game_dir).size() > before.size(), true, "uninstall: (the install added files)")
	var r := Uninstaller.uninstall(game_dir)
	expect(r.ok(), true, "uninstall: removes a clean install without skipping anything")
	expect(snapshot(game_dir), before, "uninstall: after install and uninstall the folder is identical")


func test_changed_file() -> void:
	var game_dir := installed("changed")
	FakeGame.write(game_dir.path_join("br6p/loader.gd"), "edited by someone else".to_utf8_buffer())
	var r := Uninstaller.uninstall(game_dir)
	expect(reasons(r).get("br6p/loader.gd"), Uninstaller.REASON_CHANGED, "uninstall: refuses a file modified by someone else")
	expect(FileAccess.get_file_as_string(game_dir.path_join("br6p/loader.gd")), "edited by someone else", "uninstall: and leaves it as it is")
	expect(FileAccess.file_exists(game_dir.path_join("br6p/install.json")), true, "uninstall: keeps the state when it left something")


func test_dot_dot() -> void:
	var game_dir := installed("dotdot")
	FakeGame.write(path("dotdot/precious.txt"), "outside the game".to_utf8_buffer())
	add_to_list(game_dir, "../precious.txt", FileAccess.get_md5(path("dotdot/precious.txt")))
	add_to_list(game_dir, "br6p/../../precious.txt", FileAccess.get_md5(path("dotdot/precious.txt")))
	add_to_list(game_dir, path("dotdot/precious.txt"), FileAccess.get_md5(path("dotdot/precious.txt")))
	var r := Uninstaller.uninstall(game_dir)
	expect(reasons(r).get("../precious.txt"), Uninstaller.REASON_OUTSIDE, "uninstall: refuses a path with ..")
	expect(reasons(r).get("br6p/../../precious.txt"), Uninstaller.REASON_OUTSIDE, "uninstall: refuses a path that escapes through br6p/..")
	expect(reasons(r).get(path("dotdot/precious.txt")), Uninstaller.REASON_OUTSIDE, "uninstall: refuses an absolute path")
	expect(FileAccess.file_exists(path("dotdot/precious.txt")), true, "uninstall: the file outside stays")


func test_link_outside() -> void:
	var game_dir := installed("link")
	var outside := path("link/outside")
	FakeGame.write(outside.path_join("precious.txt"), "outside the game".to_utf8_buffer())
	var md5 := FileAccess.get_md5(outside.path_join("precious.txt"))
	OS.execute("ln", ["-s", outside.path_join("precious.txt"), game_dir.path_join("br6p/evil.txt")])
	OS.execute("ln", ["-s", outside, game_dir.path_join("br6p/evil_dir")])
	add_to_list(game_dir, "br6p/evil.txt", md5)
	add_to_list(game_dir, "br6p/evil_dir/precious.txt", md5)
	var r := Uninstaller.uninstall(game_dir)
	expect(reasons(r).get("br6p/evil.txt"), Uninstaller.REASON_LINK, "uninstall: refuses a link to a file outside")
	expect(reasons(r).get("br6p/evil_dir/precious.txt") != null, true, "uninstall: refuses a file through a link to a folder outside")
	expect(FileAccess.file_exists(outside.path_join("precious.txt")), true, "uninstall: the file outside stays")
	var moved := path("link2/game")
	FakeGame.write_exe(Installer.exe_path(moved), FakeGame.game_files())
	DirAccess.make_dir_recursive_absolute(path("link2/elsewhere"))
	OS.execute("ln", ["-s", path("link2/elsewhere"), moved.path_join("br6p")])
	FakeGame.write(path("link2/elsewhere/mod.pck"), "not the mod".to_utf8_buffer())
	FakeGame.write(path("link2/elsewhere/install.json"), JSON.stringify({"files": {"br6p/mod.pck": FileAccess.get_md5(path("link2/elsewhere/mod.pck"))}}).to_utf8_buffer())
	r = Uninstaller.uninstall(moved)
	expect(reasons(r).get("br6p/mod.pck"), Uninstaller.REASON_LINK, "uninstall: refuses files when br6p itself is a link")
	expect(FileAccess.file_exists(path("link2/elsewhere/mod.pck")), true, "uninstall: and leaves what the link points to")


func test_folder_in_list() -> void:
	var game_dir := installed("folder")
	DirAccess.make_dir_recursive_absolute(game_dir.path_join("br6p/somedir"))
	FakeGame.write(game_dir.path_join("br6p/somedir/inside.txt"), "x".to_utf8_buffer())
	add_to_list(game_dir, "br6p/somedir", "")
	add_to_list(game_dir, "br6p", "")
	var r := Uninstaller.uninstall(game_dir)
	expect(reasons(r).get("br6p/somedir"), Uninstaller.REASON_FOLDER, "uninstall: refuses a folder on the list")
	expect(reasons(r).get("br6p"), Uninstaller.REASON_NOT_OURS, "uninstall: refuses the mod folder itself on the list")
	expect(FileAccess.file_exists(game_dir.path_join("br6p/somedir/inside.txt")), true, "uninstall: the folder keeps its contents")


func test_exe_in_list() -> void:
	var game_dir := installed("exe")
	var exe := Installer.exe_path(game_dir)
	add_to_list(game_dir, Installer.EXE_NAME, FileAccess.get_md5(exe))
	add_to_list(game_dir, "steam_api64.dll", FileAccess.get_md5(game_dir.path_join("steam_api64.dll")))
	var size := FileAccess.get_file_as_bytes(exe).size()
	var r := Uninstaller.uninstall(game_dir)
	expect(reasons(r).get(Installer.EXE_NAME), Uninstaller.REASON_NOT_OURS, "uninstall: refuses the .exe on the list")
	expect(FileAccess.get_file_as_bytes(exe).size(), size, "uninstall: the .exe stays untouched")
	expect(reasons(r).get("steam_api64.dll"), Uninstaller.REASON_NOT_OURS, "uninstall: refuses another game file on the list")
	expect(FileAccess.file_exists(game_dir.path_join("steam_api64.dll")), true, "uninstall: the game file stays")


func test_foreign_file_in_mod_dir() -> void:
	var game_dir := installed("foreign_file")
	FakeGame.write(game_dir.path_join("br6p/notes.txt"), "the player's notes".to_utf8_buffer())
	var r := Uninstaller.uninstall(game_dir)
	expect(r.ok(), true, "uninstall: removes its own files with a foreign file in br6p")
	expect(FileAccess.file_exists(game_dir.path_join("br6p/notes.txt")), true, "uninstall: the foreign file in br6p stays")
	expect(DirAccess.dir_exists_absolute(game_dir.path_join("br6p")), true, "uninstall: and so does br6p, which isn't empty")
	expect(FileAccess.file_exists(game_dir.path_join("br6p/mod.pck")), false, "uninstall: mod.pck is gone")


func test_foreign_override() -> void:
	var game_dir := installed("override")
	var foreign := "[application]\n\nconfig/something=\"from another tool\"\n"
	FakeGame.write(game_dir.path_join("override.cfg"), foreign.to_utf8_buffer())
	var r := Uninstaller.uninstall(game_dir)
	expect(reasons(r).get("override.cfg"), Uninstaller.REASON_CHANGED, "uninstall: never deletes an override.cfg it didn't write")
	expect(FileAccess.get_file_as_string(game_dir.path_join("override.cfg")), foreign, "uninstall: the foreign override.cfg stays as it is")


func test_relative_game_dir() -> void:
	var r := Uninstaller.uninstall("br6p-relative-game")
	expect([r.removed.size(), r.skipped.size()], [0, 0], "uninstall: a relative game folder does nothing")
