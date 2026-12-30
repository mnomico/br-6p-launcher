class_name GameLogs
extends RefCounted
## Collects the logs the game writes into a text file to attach to a bug report. Steam
## IDs, lobby IDs, player names, IP addresses and the system's user name are
## replaced: the same player gets the same alias in every file.

const USER_DATA := "Godot/app_userdata/Buckshot Roulette/logs"
## Under the game's Steam library, when the game runs with Proton.
const PROTON_ROAMING := "steamapps/compatdata/%d/pfx/drive_c/users/steamuser/AppData/Roaming" % SteamLocator.APP_ID
const LAST_LOG := "godot.log"
## So that it fits in a chat message (Discord takes up to 10 MB).
const MAX_SIZE := 8_000_000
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


## Writes the logs of logs_dir into one text file, the oldest session first. If they
## don't fit in max_size characters, it leaves the oldest ones out. Returns how many
## sessions it wrote: 0 if there are none, -1 if the file can't be written.
static func export_txt(logs_dir : String, txt_path : String, max_size := MAX_SIZE) -> int:
	var files := Array(DirAccess.get_files_at(logs_dir)).filter(func(f): return f.ends_with(".log"))
	files.sort()
	# The game renames the older ones to godot<date>.log: godot.log is the last session.
	if files.has(LAST_LOG):
		files.erase(LAST_LOG)
		files.append(LAST_LOG)
	var texts := {}
	for file in files:
		texts[file] = FileAccess.get_file_as_string(logs_dir.path_join(file))
	if texts.is_empty():
		return 0
	var clean := anonymize(texts)
	var sections := PackedStringArray()
	var size := 0
	files.reverse()
	for file in files:
		var section := "===== %s =====\n%s\n" % [file, clean[file]]
		size += section.length()
		if size > max_size and not sections.is_empty():
			break
		sections.insert(0, section)
	var out := FileAccess.open(txt_path, FileAccess.WRITE)
	if out == null:
		return -1
	out.store_string("\n".join(sections))
	return sections.size() if out.get_error() == OK else -1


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
