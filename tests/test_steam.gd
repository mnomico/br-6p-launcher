extends TestSuite
## Finding Steam and the game over fake Steam installs, remembering the folders
## picked by hand, the launch command, and the override.cfg after moving the game.

const VDF := '''"libraryfolders"
{
	"0"
	{
		"path"		"%s"
		"label"		""
		"apps"
		{
			"228980"		"1"
		}
	}
	"1"
	{
		"path"		"%s"
		"label"		"second disk"
		"apps"
		{
			"2835570"		"812345678"
		}
	}
}
'''

const ACF := '''"AppState"
{
	"appid"		"2835570"
	"name"		"Buckshot Roulette"
	"installdir"		"Buckshot Roulette"
}
'''


func run() -> void:
	test_main_library()
	test_secondary_library()
	test_linux_locations()
	test_registry()
	test_manual_folders()
	test_launch_command()
	test_moved_game()


## A fake Steam at steam_dir with the game in library (steam_dir itself or another
## folder). Returns the folder with the game's .exe.
func fake_steam(steam_dir : String, library : String) -> String:
	DirAccess.make_dir_recursive_absolute(steam_dir.path_join("steamapps"))
	DirAccess.make_dir_recursive_absolute(library.path_join("steamapps"))
	FakeGame.write(steam_dir.path_join("steamapps/libraryfolders.vdf"), (VDF % [steam_dir, library]).to_utf8_buffer())
	FakeGame.write(library.path_join("steamapps/appmanifest_2835570.acf"), ACF.to_utf8_buffer())
	var game_dir := library.path_join("steamapps/common/Buckshot Roulette/Buckshot Roulette_windows")
	FakeGame.write_exe(Installer.exe_path(game_dir), FakeGame.game_files())
	return game_dir


func test_main_library() -> void:
	var steam := path("main/home/.local/share/Steam")
	var game := fake_steam(steam, steam)
	expect(SteamLocator.find_game(steam), game, "steam: finds the game in the main library")


func test_secondary_library() -> void:
	var steam := path("second/home/.local/share/Steam")
	var game := fake_steam(steam, path("second/disk2/SteamLibrary"))
	expect(SteamLocator.libraries(steam), PackedStringArray([steam, path("second/disk2/SteamLibrary")]), "steam: reads the libraries of libraryfolders.vdf")
	expect(SteamLocator.find_game(steam), game, "steam: finds the game in a secondary library")
	var windows_vdf := VDF % ["C:\\\\Program Files (x86)\\\\Steam", "D:\\\\SteamLibrary"]
	expect(SteamLocator.parse_library_paths(windows_vdf), PackedStringArray(["C:\\Program Files (x86)\\Steam", "D:\\SteamLibrary"]), "steam: unescapes Windows paths of libraryfolders.vdf")


func test_linux_locations() -> void:
	for rel in [".local/share/Steam", ".var/app/com.valvesoftware.Steam/.local/share/Steam", "snap/steam/common/.local/share/Steam"]:
		var home := path("linux-" + rel.get_slice("/", 1))
		DirAccess.make_dir_recursive_absolute(home.path_join(rel).path_join("steamapps"))
		expect(SteamLocator.find_steam(home), home.path_join(rel), "steam: finds Steam in ~/%s" % rel)
	expect(SteamLocator.is_flatpak(path("linux-app").path_join(".var/app/com.valvesoftware.Steam/.local/share/Steam")), true, "steam: recognizes the Flatpak Steam")
	expect(SteamLocator.find_steam(path("nobody")), "", "steam: no Steam gives an empty folder")


func test_registry() -> void:
	var output := "\r\nHKEY_CURRENT_USER\\Software\\Valve\\Steam\r\n    SteamPath    REG_SZ    c:/program files (x86)/steam\r\n\r\n"
	expect(SteamLocator.parse_reg_query(output, "SteamPath"), "c:/program files (x86)/steam", "steam: reads SteamPath from the registry")
	var output2 := "\r\nHKEY_LOCAL_MACHINE\\SOFTWARE\\WOW6432Node\\Valve\\Steam\r\n    InstallPath    REG_SZ    D:\\Games\\Steam\r\n"
	expect(SteamLocator.parse_reg_query(output2, "InstallPath"), "D:/Games/Steam", "steam: reads InstallPath with backslashes")


func test_manual_folders() -> void:
	var odd_steam := path("manual/odd place/Steam")
	var game := fake_steam(odd_steam, odd_steam)
	var config := LauncherConfig.load_from(path("manual/user/config.cfg"))
	config.steam_dir = odd_steam
	expect(config.resolve_game_dir(path("manual/nohome")), game, "steam: finds the game in a Steam folder picked by hand")
	var odd_game := path("manual/elsewhere/Buckshot Roulette/Buckshot Roulette_windows")
	FakeGame.write_exe(Installer.exe_path(odd_game), FakeGame.game_files())
	config.game_dir = path("manual/elsewhere/Buckshot Roulette")
	expect(config.resolve_game_dir(path("manual/nohome")), odd_game, "steam: uses the game folder picked by hand, separate from Steam's")
	config.mod_version = "1.2.3"
	expect(config.save(), true, "steam: saves the configuration")
	var again := LauncherConfig.load_from(path("manual/user/config.cfg"))
	expect([again.steam_dir, again.game_dir, again.mod_version], [odd_steam, config.game_dir, "1.2.3"], "steam: remembers the folders picked by hand")


func test_launch_command() -> void:
	var linux := "/home/p/.local/share/Steam"
	var flatpak := "/home/p/.var/app/com.valvesoftware.Steam/.local/share/Steam"
	expect(GameLauncher.command(linux, true, "Linux", false), ["steam", ["-applaunch", "2835570", "--", "--mod6p"]], "launch: Linux with the mod")
	expect(GameLauncher.command(linux, false, "Linux", false), ["steam", ["-applaunch", "2835570"]], "launch: Linux original")
	expect(GameLauncher.command(flatpak, true, "Linux", false), ["flatpak", ["run", "com.valvesoftware.Steam", "-applaunch", "2835570", "--", "--mod6p"]], "launch: Flatpak with the mod")
	expect(GameLauncher.command("C:/Program Files (x86)/Steam", true, "Windows", false), ["C:/Program Files (x86)/Steam/steam.exe", ["-applaunch", "2835570", "--", "--mod6p"]], "launch: Windows with the mod")
	expect(GameLauncher.command("C:/Program Files (x86)/Steam", false, "Windows", false), ["C:/Program Files (x86)/Steam/steam.exe", ["-applaunch", "2835570"]], "launch: Windows original")
	var appimage := GameLauncher.command(linux, true, "Linux", true)
	expect(appimage[0], "env", "launch: from the AppImage it goes through env")
	var args : Array = appimage[1]
	expect(args.slice(args.size() - 5), ["steam", "-applaunch", "2835570", "--", "--mod6p"], "launch: from the AppImage, the same Steam command")
	expect(args.has("LD_LIBRARY_PATH") and args[args.find("LD_LIBRARY_PATH") - 1] == "-u", true, "launch: from the AppImage it drops LD_LIBRARY_PATH")


func test_moved_game() -> void:
	FakeGame.write_package(path("mod.zip"))
	var package := ModPackage.open(path("mod.zip"))
	var before := path("move/lib1/Buckshot Roulette_windows")
	FakeGame.write_exe(Installer.exe_path(before), FakeGame.game_files())
	Installer.prepare(package, before, "", Installer.PathStyle.PROTON)
	DirAccess.make_dir_recursive_absolute(path("move/lib2"))
	DirAccess.rename_absolute(before, path("move/lib2/Buckshot Roulette_windows"))
	var after := path("move/lib2/Buckshot Roulette_windows")
	var r := Installer.prepare(package, after, "", Installer.PathStyle.PROTON)
	expect([r.error, r.rebuilt], ["", false], "moved: the moved install is still up to date")
	var cfg := ConfigFile.new()
	cfg.load(after.path_join("override.cfg"))
	expect(cfg.get_value("autoload", "BR6PLoader"), "*Z:" + after.path_join("br6p/loader.gd"), "moved: override.cfg points to the new folder")
	expect(cfg.get_value("rendering", "lights_and_shadows/positional_shadow/atlas_size"), 2048, "moved: and keeps the mod's settings")
	var classes : Array = cfg.get_value("", "_global_script_classes", [])
	expect(classes.size() == 1 and typeof(classes[0]["class"]) == TYPE_STRING_NAME, true, "moved: and its classes")
	expect(Installer.read_state(after)["files"]["override.cfg"], FileAccess.get_md5(after.path_join("override.cfg")), "moved: the state records the new override.cfg")
