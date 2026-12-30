extends TestSuite
## Finding the game's logs and saving them without personal data.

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

	var txt_path := path("logs/out.txt")
	expect(GameLogs.export_txt(dir, txt_path), 0, "logs: nothing to save")
	FakeGame.write(dir.path_join("godot.log"), LOG.to_utf8_buffer())
	FakeGame.write(dir.path_join("godot2026-12-01T10.00.00.log"), "Al has left the lobby.\n".to_utf8_buffer())
	expect(GameLogs.export_txt(dir, txt_path), 2, "logs: saves every session")
	expect(GameLogs.export_txt(dir, path("logs/missing/out.txt")), -1, "logs: says when it can't write")
	var text := FileAccess.get_file_as_string(txt_path)
	expect(text.find("===== godot2026-12-01T10.00.00.log =====") < text.find("===== godot.log ====="), true, "logs: the last session at the end")
	expect(GameLogs.export_txt(dir, path("logs/short.txt"), 10), 1, "logs: if they don't fit, only the last session")
	expect(FileAccess.get_file_as_string(path("logs/short.txt")).begins_with("===== godot.log ====="), true, "logs: which is godot.log")
	for secret in ["76561190000000001", "76561190000000002", "109775240000000001", "Capone", "Bob", "Jane", "203.0.113.7"]:
		expect(text.contains(secret), false, "logs: without %s" % secret)
	expect(text.contains("v2.2.0.6-mod6p-0.4.0"), true, "logs: keeps the version")
	expect(text.contains("version check with PLAYER-ID-1 successful."), true, "logs: keeps what happened")
	expect(text.contains("\"empty\"") and text.contains("Also fine"), true, "logs: keeps the words that aren't names")
	var alias := text.get_slice("members: [{ \"steam_id\": PLAYER-ID-1, \"steam_name\": \"", 1).get_slice("\"", 0)
	expect(alias.begins_with("PLAYER-NAME-") and text.contains(alias + " has joined the lobby."), true, "logs: the same player, always the same alias")
	var al := text.get_slice(" has left the lobby.", 0).get_slice("\n", 1)
	expect(al.begins_with("PLAYER-NAME-") and text.contains("\"steam_name\": \"%s\"" % al), true, "logs: also in another session")
