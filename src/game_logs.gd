class_name GameLogs
extends RefCounted
## Collects the logs the game writes into a .zip to attach to a bug report. Steam
## IDs, lobby IDs, player names, IP addresses and the system's user name are
## replaced: the same player gets the same alias in every file.

const USER_DATA := "Godot/app_userdata/Buckshot Roulette/logs"
## Under the game's Steam library, when the game runs with Proton.
const PROTON_ROAMING := "steamapps/compatdata/%d/pfx/drive_c/users/steamuser/AppData/Roaming" % SteamLocator.APP_ID
const STEAM_ID := "\\b7656119\\d{10}\\b"
const LOBBY_ID := "\\b10977\\d{13}\\b"
## Where the game writes player names, one group per name.
const NAME_PATTERNS := [
	"\"(?:steam_name|user_name)\": \"((?:[^\"\\\\]|\\\\.)+)\"",
	"(?m)^(.+?) has (?:joined the lobby|left the lobby|been (?:kicked|banned) from the lobby)\\.",
	"(?m)^(.+?) did\\.\\.\\. something\\.",
	"(?m)^(.+?) is requesting a P2P session",
	"(?m)^(.+?) is the host\\. running user end turn routine",
	"(?m)^Joining (.+)'s lobby\\.\\.\\.",
]
## Placeholders the game uses as names.
const NOT_NAMES := ["empty", "user"]


## The folder with the game's logs, or "" if there is none.
static func find(game_dir : String, os_name := OS.get_name(), appdata := OS.get_environment("APPDATA")) -> String:
	var dir := ""
	if os_name == "Windows":
		dir = appdata.replace("\\", "/").path_join(USER_DATA)
	else:
		var i := game_dir.find("/steamapps/")
		if i == -1:
			return ""
		dir = game_dir.left(i).path_join(PROTON_ROAMING).path_join(USER_DATA)
	return dir if DirAccess.dir_exists_absolute(dir) else ""


## Writes every log of logs_dir into the .zip at zip_path. Returns how many it
## wrote: 0 if there are none, -1 if the file can't be written.
static func export_zip(logs_dir : String, zip_path : String) -> int:
	var texts := {}
	for file in DirAccess.get_files_at(logs_dir):
		if file.ends_with(".log"):
			texts[file] = FileAccess.get_file_as_string(logs_dir.path_join(file))
	if texts.is_empty():
		return 0
	var clean := anonymize(texts)
	var zip := ZIPPacker.new()
	if zip.open(zip_path) != OK:
		return -1
	for file in clean:
		if zip.start_file(file) != OK or zip.write_file(clean[file].to_utf8_buffer()) != OK or zip.close_file() != OK:
			zip.close()
			return -1
	return clean.size() if zip.close() == OK else -1


## The same texts (file name -> text) without personal data.
static func anonymize(texts : Dictionary) -> Dictionary:
	var everything := "\n".join(texts.values())
	var ids := _aliases(everything, [STEAM_ID], "PLAYER-ID-")
	ids.merge(_aliases(everything, [LOBBY_ID], "LOBBY-"))
	var names := _aliases(everything, NAME_PATTERNS, "PLAYER-NAME-")
	for word in NOT_NAMES:
		names.erase(word)
	# Longest first, so that a name inside another one doesn't break it.
	var sorted_names := names.keys()
	sorted_names.sort_custom(func(a, b): return a.length() > b.length())
	var clean := {}
	for file in texts:
		var text : String = texts[file]
		for id in ids:
			text = text.replace(id, ids[id])
		for name in sorted_names:
			text = _replace_word(text, name, names[name])
		text = RegEx.create_from_string("(?i)([\\\\/](?:users|home)[\\\\/])(?!steamuser)[^\\\\/\\s\"']+").sub(text, "$1USER", true)
		# Not after a "v" or a digit: the game's version looks like an address.
		text = RegEx.create_from_string("(?<![v\\d.])(?:\\d{1,3}\\.){3}\\d{1,3}(?![\\d.])").sub(text, "IP", true)
		clean[file] = text
	return clean


## What the patterns find (their first group, or everything) -> prefix + number,
## in order of appearance.
static func _aliases(text : String, patterns : Array, prefix : String) -> Dictionary:
	var found := {}
	for pattern in patterns:
		for m in RegEx.create_from_string(pattern).search_all(text):
			var value := m.get_string(1 if m.get_group_count() > 0 else 0)
			if not found.has(value):
				found[value] = prefix + str(found.size() + 1)
	return found


## Replaces a name where it stands alone, not inside a longer word.
static func _replace_word(text : String, word : String, alias : String) -> String:
	var escaped := ""
	for c in word:
		escaped += "\\" + c if c in "\\^$.|?*+()[]{}-/#" else c
	return RegEx.create_from_string("(?<![\\p{L}\\p{N}_])" + escaped + "(?![\\p{L}\\p{N}_])").sub(text, alias, true)
