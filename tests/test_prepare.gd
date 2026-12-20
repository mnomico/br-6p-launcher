extends TestSuite
## The version check when the launcher opens: nothing to do when nothing changed,
## rebuild when the game changed but not the files of the mod, refuse otherwise.


func run() -> void:
	FakeGame.write_package(path("mod.zip"))
	var package := ModPackage.open(path("mod.zip"))
	var game_dir := path("game")
	var exe := Installer.exe_path(game_dir)
	FakeGame.write_exe(exe, FakeGame.game_files())

	var r := Installer.prepare(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect([r.error, r.rebuilt], ["", true], "prepare: first open builds and installs")

	# Same size and date, but a pack nobody can read: if the check read it, it would fail.
	var mtime := FileAccess.get_modified_time(exe)
	var bytes := FileAccess.get_file_as_bytes(exe)
	for i in range(bytes.size() - 12, bytes.size()):
		bytes[i] = 0
	FakeGame.write(exe, bytes)
	touch(exe, mtime)
	r = Installer.prepare(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect([r.error, r.rebuilt], ["", false], "prepare: with the same .exe it doesn't read the pack")

	var files := FakeGame.game_files()
	files["res://keep.txt"] = "the game got an update that the mod doesn't care about\n".to_utf8_buffer()
	FakeGame.write_exe(exe, files)
	r = Installer.prepare(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect([r.error, r.rebuilt], ["", true], "prepare: .exe changed but not the mod's files: rebuilds")
	expect(Installer.read_state(game_dir).get("exe_size"), float(FileAccess.get_file_as_bytes(exe).size()), "prepare: the state records the new .exe")
	r = Installer.prepare(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect([r.error, r.rebuilt], ["", false], "prepare: and then it's ready again")

	FakeGame.write_package(path("mod-next.zip"), {"mod_version": "1.2.4"})
	r = Installer.prepare(ModPackage.open(path("mod-next.zip")), game_dir, "", Installer.PathStyle.NATIVE)
	expect([r.error, r.rebuilt], ["", true], "prepare: a new mod version rebuilds")

	DirAccess.remove_absolute(game_dir.path_join("br6p/mod.pck"))
	r = Installer.prepare(ModPackage.open(path("mod-next.zip")), game_dir, "", Installer.PathStyle.NATIVE)
	expect([r.error, r.rebuilt], ["", true], "prepare: a missing mod file rebuilds")

	files["res://scripts/a.gd"] = "extends Node\n# the game changed a file of the mod\n".to_utf8_buffer()
	FakeGame.write_exe(exe, files)
	r = Installer.prepare(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect(r.error, ModBuilder.ERR_GAME_CHANGED, "prepare: a changed file of the mod refuses to install")
	expect(r.files, PackedStringArray(["res://scripts/a.gd"]), "prepare: and names it")

	FakeGame.write_exe(exe, FakeGame.game_files(), "4.1.2")
	r = Installer.prepare(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect(r.error, ModBuilder.ERR_ENGINE_VERSION, "prepare: another engine version refuses to install")
	expect(r.detail.contains("4.1.2"), true, "prepare: and says which one (%s)" % r.detail)


func touch(file : String, unix_time : int) -> void:
	OS.execute("touch", ["-d", "@%d" % unix_time, file])
