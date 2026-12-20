class_name SteamLocator
extends RefCounted
## Finds the Steam install and Buckshot Roulette in any of its libraries.
## Windows: Steam's folder comes from the registry. Linux: from the usual places,
## Flatpak and Snap included. On both, the libraries come from libraryfolders.vdf.
## Folders picked by hand take precedence.

const APP_ID := 2835570
const FLATPAK_ID := "com.valvesoftware.Steam"

## Steam folders on Linux, relative to the home folder, in order of preference.
const LINUX_STEAM_DIRS := [
	".steam/steam",
	".local/share/Steam",
	".steam/root",
	".var/app/com.valvesoftware.Steam/.local/share/Steam",
	".var/app/com.valvesoftware.Steam/data/Steam",
	"snap/steam/common/.local/share/Steam",
]


## The first Steam folder that exists. On Windows, from the registry (reg query);
## on Linux, from the usual places under home. "" if there is none.
static func find_steam(home := OS.get_environment("HOME")) -> String:
	if OS.get_name() == "Windows":
		for key in ["HKCU\\Software\\Valve\\Steam", "HKLM\\SOFTWARE\\WOW6432Node\\Valve\\Steam", "HKLM\\SOFTWARE\\Valve\\Steam"]:
			for value in ["SteamPath", "InstallPath"]:
				var out := []
				if OS.execute("reg", ["query", key, "/v", value], out) == 0:
					var path := parse_reg_query(out[0], value)
					if path != "" and is_steam_dir(path):
						return path
		return ""
	for rel in LINUX_STEAM_DIRS:
		var path := home.path_join(rel)
		if is_steam_dir(path):
			return path
	return ""


## The value of a REG_SZ in the output of `reg query KEY /v VALUE`, with forward
## slashes, or "".
static func parse_reg_query(output : String, value : String) -> String:
	for line in output.split("\n"):
		var parts := line.strip_edges().split("    ", false)
		if parts.size() >= 3 and parts[0] == value and parts[1].begins_with("REG_"):
			return parts[2].strip_edges().replace("\\", "/")
	return ""


static func is_steam_dir(path : String) -> bool:
	return DirAccess.dir_exists_absolute(path.path_join("steamapps"))


## Whether a Steam folder belongs to the Flatpak version of Steam: then the game
## has to be started through flatpak.
static func is_flatpak(steam_dir : String) -> bool:
	return steam_dir.contains("/.var/app/" + FLATPAK_ID + "/")


## Library folders of a Steam install, the main one first.
static func libraries(steam_dir : String) -> PackedStringArray:
	var found := PackedStringArray([steam_dir])
	for rel in ["steamapps/libraryfolders.vdf", "config/libraryfolders.vdf"]:
		var text := FileAccess.get_file_as_string(steam_dir.path_join(rel)) if FileAccess.file_exists(steam_dir.path_join(rel)) else ""
		for path in parse_library_paths(text):
			var normalized := path.replace("\\\\", "/").replace("\\", "/").trim_suffix("/")
			if not normalized in found:
				found.append(normalized)
	return found


## The "path" values of libraryfolders.vdf (Valve's KeyValues text format).
static func parse_library_paths(vdf : String) -> PackedStringArray:
	var paths := PackedStringArray()
	var tokens := tokenize_vdf(vdf)
	for i in tokens.size() - 1:
		if tokens[i].to_lower() == "path" and tokens[i + 1] != "{":
			paths.append(tokens[i + 1])
	return paths


static func tokenize_vdf(text : String) -> PackedStringArray:
	var tokens := PackedStringArray()
	var i := 0
	while i < text.length():
		var c := text[i]
		if c == "\"":
			var j := i + 1
			var token := ""
			while j < text.length() and text[j] != "\"":
				if text[j] == "\\" and j + 1 < text.length():
					token += text[j + 1]
					j += 2
					continue
				token += text[j]
				j += 1
			tokens.append(token)
			i = j + 1
		elif c == "{" or c == "}":
			tokens.append(c)
			i += 1
		else:
			i += 1
	return tokens


## Folder with Buckshot Roulette.exe inside a Steam install, looking through every
## library. "" if it isn't installed.
static func find_game(steam_dir : String) -> String:
	for library in libraries(steam_dir):
		var manifest := library.path_join("steamapps/appmanifest_%d.acf" % APP_ID)
		if not FileAccess.file_exists(manifest):
			continue
		var tokens := tokenize_vdf(FileAccess.get_file_as_string(manifest))
		var install_dir := ""
		for i in tokens.size() - 1:
			if tokens[i].to_lower() == "installdir":
				install_dir = tokens[i + 1]
		if install_dir == "":
			continue
		var game := game_dir_in(library.path_join("steamapps/common").path_join(install_dir))
		if game != "":
			return game
	return ""


## The folder that has Buckshot Roulette.exe: dir itself or one of its subfolders
## (Steam installs it in "Buckshot Roulette/Buckshot Roulette_windows"). "" if none.
static func game_dir_in(dir : String) -> String:
	if FileAccess.file_exists(Installer.exe_path(dir)):
		return dir
	var d := DirAccess.open(dir)
	if d == null:
		return ""
	for sub in d.get_directories():
		if FileAccess.file_exists(Installer.exe_path(dir.path_join(sub))):
			return dir.path_join(sub)
	return ""

