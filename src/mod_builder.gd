class_name ModBuilder
extends RefCounted
## Builds mod.pck on the player's machine: reads the original files from the
## game's pack, checks their MD5, applies the package's deltas and writes the
## result, together with the mod's new files, with PCKPacker.

## Result of a check or a build.
## error: "" when it worked, otherwise one of the ERR_* codes.
## files: game files whose MD5 doesn't match (ERR_GAME_CHANGED).
## detail: free text for the log.
class Result:
	var error := ""
	var files := PackedStringArray()
	var detail := ""
	## Whether mod.pck was built (Installer.prepare leaves it as it was when nothing changed).
	var rebuilt := false

	func ok() -> bool:
		return error == ""

const ERR_LAUNCHER_OUTDATED := "launcher_outdated"
const ERR_ENGINE_VERSION := "engine_version"
const ERR_GAME_CHANGED := "game_changed"
const ERR_BROKEN_PACKAGE := "broken_package"
const ERR_WRITE := "write"


## Whether the package can be built over this game: the package format, the
## engine version and the MD5 that the pack index records for every modified file.
## Only reads the index.
static func check(package : ModPackage, game : PackReader) -> Result:
	var r := Result.new()
	if not package.is_supported():
		r.error = ERR_LAUNCHER_OUTDATED
		r.detail = "package format %d" % package.format()
		return r
	if game.engine_version != package.engine_version():
		r.error = ERR_ENGINE_VERSION
		r.detail = "game engine %s, the mod needs %s" % [game.engine_version, package.engine_version()]
		return r
	for m in package.modified():
		if not game.has(m["path"]) or game.md5(m["path"]) != m["original_md5"]:
			r.files.append(m["path"])
	if not r.files.is_empty():
		r.error = ERR_GAME_CHANGED
	return r


## Builds pck_path. Checks first, and checks again the bytes it reads and writes.
static func build(package : ModPackage, game : PackReader, pck_path : String) -> Result:
	var r := check(package, game)
	if not r.ok():
		return r
	var files := {}  # res:// path -> bytes
	for m in package.modified():
		var original := game.read(m["path"])
		if PackReader.md5_of(original) != m["original_md5"]:
			r.error = ERR_GAME_CHANGED
			r.files.append(m["path"])
			continue
		var decoded := VCDiff.decode(original, package.read(m["delta"]))
		if decoded["error"] != "" or PackReader.md5_of(decoded["data"]) != m["result_md5"]:
			r.error = ERR_BROKEN_PACKAGE
			r.detail = "%s: %s" % [m["path"], decoded["error"] if decoded["error"] != "" else "wrong result"]
			return r
		files[m["path"]] = decoded["data"]
	if not r.ok():
		return r
	for n in package.new_files():
		var bytes := package.read(n["file"])
		if PackReader.md5_of(bytes) != n["md5"]:
			r.error = ERR_BROKEN_PACKAGE
			r.detail = "%s: wrong MD5" % n["path"]
			return r
		files[n["path"]] = bytes
	return write_pack(files, pck_path)


static func write_pack(files : Dictionary, pck_path : String) -> Result:
	var r := Result.new()
	var tmp := pck_path.get_base_dir().path_join(".br6p-build-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(tmp)
	var packer := PCKPacker.new()
	var partial := pck_path + ".partial"
	var err := packer.pck_start(partial)
	var paths := files.keys()
	paths.sort()
	var written := PackedStringArray()
	for i in paths.size():
		if err != OK:
			break
		var src := tmp.path_join(str(i))
		var f := FileAccess.open(src, FileAccess.WRITE)
		if f == null:
			err = FileAccess.get_open_error()
			break
		f.store_buffer(files[paths[i]])
		f.close()
		written.append(src)
		err = packer.add_file(paths[i], src)
	if err == OK:
		err = packer.flush()
	for src in written:
		DirAccess.remove_absolute(src)
	DirAccess.remove_absolute(tmp)
	if err == OK:
		err = DirAccess.rename_absolute(partial, pck_path)
	if err != OK:
		DirAccess.remove_absolute(partial)
		r.error = ERR_WRITE
		r.detail = "%s: %s" % [pck_path, error_string(err)]
	return r
