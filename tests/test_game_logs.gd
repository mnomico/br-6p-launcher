extends TestSuite
## Finding the game's logs and packing them without personal data.

const LOG := '''running full version name: v2.2.0.6-mod6p-0.4.0
command line args: ["C:\\Users\\Jane\\game.exe"]
Al Capone has joined the lobby.
Al has joined the lobby.
Bob is requesting a P2P session
version check with 76561190000000001 successful.
members: [{ "steam_id": 76561190000000001, "steam_name": "Al Capone" }, { "steam_id": 76561190000000002, "steam_name": "Al" }]
created lobby 109775240000000001 at 203.0.113.7
user dict: { "user_name": "empty", "alias": "Also fine" }
'''


func run() -> void:
	var steam := path("logs/Steam")
	var game := steam.path_join("steamapps/common/Buckshot Roulette/Buckshot Roulette_windows")
	expect(GameLogs.find(game, "Linux"), "", "logs: none before the game ran")
	var dir := steam.path_join("steamapps/compatdata/2835570/pfx/drive_c/users/steamuser/AppData/Roaming/Godot/app_userdata/Buckshot Roulette/logs")
	DirAccess.make_dir_recursive_absolute(dir)
	expect(GameLogs.find(game, "Linux"), dir, "logs: under Proton, in the game's library")
	var appdata := path("logs/AppData/Roaming")
	DirAccess.make_dir_recursive_absolute(appdata.path_join(GameLogs.USER_DATA))
	expect(GameLogs.find("C:/anywhere", "Windows", appdata.replace("/", "\\")), appdata.path_join(GameLogs.USER_DATA), "logs: on Windows, in AppData")

	var zip_path := path("logs/out.zip")
	expect(GameLogs.export_zip(dir, zip_path), 0, "logs: nothing to pack")
	FakeGame.write(dir.path_join("godot.log"), LOG.to_utf8_buffer())
	FakeGame.write(dir.path_join("godot2026.log"), "Al has left the lobby.\n".to_utf8_buffer())
	expect(GameLogs.export_zip(dir, zip_path), 2, "logs: packs every log")
	expect(GameLogs.export_zip(dir, path("logs/missing/out.zip")), -1, "logs: says when it can't write")
	var zip := ZIPReader.new()
	expect(zip.open(zip_path), OK, "logs: the .zip opens")
	var text := zip.read_file("godot.log").get_string_from_utf8()
	var other := zip.read_file("godot2026.log").get_string_from_utf8()
	zip.close()
	for secret in ["76561190000000001", "76561190000000002", "109775240000000001", "Capone", "Bob", "Jane", "203.0.113.7"]:
		expect(text.contains(secret), false, "logs: without %s" % secret)
	expect(text.contains("v2.2.0.6-mod6p-0.4.0"), true, "logs: keeps the version")
	expect(text.contains("version check with PLAYER-ID-1 successful."), true, "logs: keeps what happened")
	expect(text.contains("\"empty\"") and text.contains("Also fine"), true, "logs: keeps the words that aren't names")
	var alias := text.get_slice("\n", 3).get_slice(" ", 0)
	expect(alias.begins_with("PLAYER-NAME-") and other.begins_with(alias + " has left"), true, "logs: the same player, the same alias in every file")
