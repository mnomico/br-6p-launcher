extends TestSuite
## Installing a package over a fake game: the mod.pck, the override.cfg and what
## the installer refuses.


func run() -> void:
	FakeGame.write_package(path("mod.zip"))
	var package := ModPackage.open(path("mod.zip"))
	expect(package != null, true, "install: reads the package")
	test_install(package)
	test_path_styles(package)
	test_foreign_override(package)
	test_game_changed(package)
	test_engine_version(package)
	test_unknown_format()


func game(dir : String, files := FakeGame.game_files(), engine := "") -> String:
	var game_dir := path(dir)
	FakeGame.write_exe(Installer.exe_path(game_dir), files, engine)
	return game_dir


func test_install(package : ModPackage) -> void:
	var game_dir := game("ok")
	var r := Installer.install(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect(r.error, "", "install: installs over a matching game")
	var pck := PackReader.open(game_dir.path_join("br6p/mod.pck"))
	expect(pck != null, true, "install: writes br6p/mod.pck")
	if pck == null:
		return
	expect(pck.entries.keys().size(), 3, "install: mod.pck has the 2 modified files and the new one")
	expect(pck.md5("res://scripts/a.gd"), PackReader.md5_of(FakeGame.fixture("text.tgt")), "install: modified script with the mod's MD5")
	expect(pck.md5("res://data/b.bin"), PackReader.md5_of(FakeGame.fixture("binary.tgt")), "install: modified binary with the mod's MD5")
	expect(pck.has("res://scripts/new_class.gd"), true, "install: new file in mod.pck")
	expect(pck.has("res://keep.txt"), false, "install: untouched game files stay out of mod.pck")
	expect(FileAccess.file_exists(game_dir.path_join("br6p/loader.gd")), true, "install: writes the loader")
	var cfg := ConfigFile.new()
	expect(cfg.load(game_dir.path_join("override.cfg")), OK, "install: writes override.cfg")
	expect(cfg.get_value("autoload", "BR6PLoader"), "*" + game_dir.path_join("br6p/loader.gd"), "install: loader autoload with an absolute path")
	var classes : Array = cfg.get_value("", "_global_script_classes", [])
	expect(classes.size() == 1 and classes[0]["class"] == &"NewClass" and typeof(classes[0]["class"]) == TYPE_STRING_NAME, true, "install: new classes in _global_script_classes")
	expect(cfg.get_value("rendering", "lights_and_shadows/positional_shadow/atlas_size"), 2048, "install: project settings of the mod")
	var state := Installer.read_state(game_dir)
	expect(state.get("mod_version"), "1.2.3", "install: state with the mod version")
	expect(state.get("exe_size"), float(FileAccess.get_file_as_bytes(Installer.exe_path(game_dir)).size()), "install: state with the size of the .exe")
	expect(state.get("files", {}).get("br6p/mod.pck"), FileAccess.get_md5(game_dir.path_join("br6p/mod.pck")), "install: state with the hash of every file it wrote")
	r = Installer.install(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect(r.error, "", "install: installing again over its own override.cfg works")


func test_path_styles(package : ModPackage) -> void:
	var game_dir := game("styles")
	Installer.install(package, game_dir, "", Installer.PathStyle.PROTON)
	var cfg := ConfigFile.new()
	cfg.load(game_dir.path_join("override.cfg"))
	expect(cfg.get_value("autoload", "BR6PLoader"), "*Z:" + game_dir.path_join("br6p/loader.gd"), "install: under Proton the path starts with Z:")
	expect(Installer.loader_path("C:/Steam/steamapps/common/Buckshot Roulette/Buckshot Roulette_windows", Installer.PathStyle.WINDOWS),
		"C:/Steam/steamapps/common/Buckshot Roulette/Buckshot Roulette_windows/br6p/loader.gd", "install: on Windows the path stays as it is")


func test_foreign_override(package : ModPackage) -> void:
	var game_dir := game("foreign")
	var foreign := "[application]\n\nconfig/something=\"from another tool\"\n"
	FakeGame.write(game_dir.path_join("override.cfg"), foreign.to_utf8_buffer())
	var r := Installer.install(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect(r.error, Installer.ERR_FOREIGN_OVERRIDE, "install: refuses a foreign override.cfg")
	expect(FileAccess.get_file_as_string(game_dir.path_join("override.cfg")), foreign, "install: the foreign override.cfg stays as it was")
	expect(FileAccess.file_exists(game_dir.path_join("br6p/mod.pck")), false, "install: with a foreign override.cfg it writes nothing")


func test_game_changed(package : ModPackage) -> void:
	var files := FakeGame.game_files()
	files["res://data/b.bin"] = FakeGame.fixture("windows.src")
	var game_dir := game("changed", files)
	var r := Installer.install(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect(r.error, ModBuilder.ERR_GAME_CHANGED, "install: refuses a game whose files changed")
	expect(r.files, PackedStringArray(["res://data/b.bin"]), "install: names the file that changed")
	expect(FileAccess.file_exists(game_dir.path_join("override.cfg")), false, "install: with a changed game it writes no override.cfg")
	expect(FileAccess.file_exists(game_dir.path_join("br6p/mod.pck")), false, "install: with a changed game it writes no mod.pck")


func test_engine_version(package : ModPackage) -> void:
	var game_dir := game("engine", FakeGame.game_files(), "4.2.0")
	var r := Installer.install(package, game_dir, "", Installer.PathStyle.NATIVE)
	expect(r.error, ModBuilder.ERR_ENGINE_VERSION, "install: refuses a game on another engine version")


func test_unknown_format() -> void:
	FakeGame.write_package(path("future.zip"), {"format": 2})
	var game_dir := game("future")
	var r := Installer.install(ModPackage.open(path("future.zip")), game_dir, "", Installer.PathStyle.NATIVE)
	expect(r.error, ModBuilder.ERR_LAUNCHER_OUTDATED, "install: an unknown package format asks for a newer launcher")
