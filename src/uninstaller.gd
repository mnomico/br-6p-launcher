class_name Uninstaller
extends RefCounted
## Removes the mod and leaves the game folder as it was, without being able to
## delete anything it didn't install. Hard rules:
## - It deletes files, never folders: there is no recursive delete anywhere in the
##   launcher. The mod folder goes only if it ended up empty.
## - It deletes only the files of its install list, and only inside the game
##   folder: override.cfg and the files directly in br6p/. A path that escapes
##   (.., an absolute path, a link anywhere below the game folder) is refused.
## - Before deleting a file it checks that its hash is the one it recorded when it
##   wrote it. If it changed, it leaves it and says so.
## - It never deletes nor modifies the .exe, even if it's on the list.
## No intermediate state breaks the game, so the order doesn't matter.

const REASON_CHANGED := "changed"
const REASON_OUTSIDE := "outside"
const REASON_LINK := "link"
const REASON_FOLDER := "folder"
const REASON_NOT_OURS := "not_ours"


## removed: files it deleted (relative to the game folder).
## skipped: [{path, reason}] of the files it refused or left.
class Result:
	var removed := PackedStringArray()
	var skipped := []

	func ok() -> bool:
		return skipped.is_empty()


static func uninstall(game_dir : String) -> Result:
	var r := Result.new()
	if not game_dir.is_absolute_path():
		return r
	game_dir = game_dir.simplify_path()
	var mod_dir := game_dir.path_join(Installer.MOD_DIR)
	var state := Installer.read_state(game_dir)
	var files : Dictionary = state.get("files", {})
	for rel in files:
		var reason := refusal(game_dir, rel, str(files[rel]))
		var path := game_dir.path_join(rel)
		if reason == "" and FileAccess.file_exists(path):
			if DirAccess.remove_absolute(path) == OK:
				r.removed.append(rel)
				continue
			reason = REASON_NOT_OURS
		if reason != "":
			r.skipped.append({"path": rel, "reason": reason})
	if r.ok():
		DirAccess.remove_absolute(mod_dir.path_join(Installer.STATE))
	# Only removes the folder if it's empty: remove_absolute never deletes contents.
	if DirAccess.dir_exists_absolute(mod_dir) and not FsLinks.is_link(mod_dir):
		DirAccess.remove_absolute(mod_dir)
	return r


## Why a file of the list can't be deleted, or "" if it can (or is already gone).
static func refusal(game_dir : String, rel : String, recorded_md5 : String) -> String:
	if rel.is_absolute_path() or rel.contains("\\") or rel.contains(":") or ".." in rel.split("/"):
		return REASON_OUTSIDE
	var path := game_dir.path_join(rel).simplify_path()
	if not path.begins_with(game_dir + "/"):
		return REASON_OUTSIDE
	if not (rel == Installer.OVERRIDE or (rel.get_base_dir() == Installer.MOD_DIR and rel.get_file() != "")):
		return REASON_NOT_OURS
	if rel.get_file().to_lower() == Installer.EXE_NAME.to_lower():
		return REASON_NOT_OURS
	if FsLinks.has_link_below(game_dir, path):
		return REASON_LINK
	if DirAccess.dir_exists_absolute(path):
		return REASON_FOLDER
	if not FileAccess.file_exists(path):
		return ""
	if FileAccess.get_md5(path) != recorded_md5:
		return REASON_CHANGED
	return ""
