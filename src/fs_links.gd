class_name FsLinks
extends RefCounted
## Symbolic links (and, on Windows, junctions). Godot 4.1 can't tell a link from
## the file or folder it points to, so this asks the system.


## Whether path itself is a link. On Linux, `test -L`. On Windows, `dir /AL` of
## its folder, which lists symbolic links and junctions.
static func is_link(path : String) -> bool:
	path = path.trim_suffix("/")
	if OS.get_name() == "Windows":
		var out := []
		var parent := path.get_base_dir().replace("/", "\\")
		if OS.execute("cmd.exe", ["/c", "dir", "/AL", "/B", parent], out) != 0:
			return false
		for line in (out[0] as String).split("\n", false):
			if line.strip_edges().to_lower() == path.get_file().to_lower():
				return true
		return false
	return OS.execute("test", ["-L", path]) == 0


## Whether any part of path below base is a link: base/a, base/a/b, ... path.
static func has_link_below(base : String, path : String) -> bool:
	var rel := path.trim_prefix(base).trim_prefix("/")
	var current := base
	for part in rel.split("/", false):
		current = current.path_join(part)
		if is_link(current):
			return true
	return false
