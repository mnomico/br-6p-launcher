extends TestSuite
## Reading the index of a pack embedded in an executable, and extracting files.


func run() -> void:
	var exe := path("game/Buckshot Roulette.exe")
	var files := FakeGame.game_files()
	FakeGame.write_exe(exe, files)
	var pack := PackReader.open(exe)
	expect(pack != null, true, "pack: reads the pack embedded in the executable")
	if pack == null:
		return
	expect(pack.engine_version, "4.1.1", "pack: engine version from the header")
	expect(pack.entries.size(), files.size(), "pack: every file is in the index")
	for p in files:
		expect(pack.md5(p), PackReader.md5_of(files[p]), "pack: index MD5 of %s" % p)
		expect(pack.read(p) == files[p], true, "pack: extracts %s" % p)
	FakeGame.write(path("not_a_game.exe"), "MZ nothing here".to_utf8_buffer())
	expect(PackReader.open(path("not_a_game.exe")) == null, true, "pack: a file without a pack gives null")
	expect(PackReader.open(path("missing.exe")) == null, true, "pack: a missing file gives null")
