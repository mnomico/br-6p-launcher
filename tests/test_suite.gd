class_name TestSuite
extends RefCounted
## Base of the test suites: checks that print one line each, and a temporary
## folder (root) that is emptied at the end, file by file.

var root := ""
var checks := 0
var failures := 0


func run() -> void:
	pass


func expect(actual, expected, label : String) -> void:
	checks += 1
	var ok : bool = typeof(actual) == typeof(expected) and actual == expected
	if not ok:
		failures += 1
	print("%s %s%s" % ["ok   " if ok else "FAIL ", label, "" if ok else " (got %s, expected %s)" % [actual, expected]])


func path(rel : String) -> String:
	return root.path_join(rel)


## Removes everything under root. Test-only: the launcher itself never deletes
## folders recursively.
func cleanup() -> void:
	_unlink(root)
	_empty(root)


## First every link goes (never what it points to), so none is left dangling.
func _unlink(dir : String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.include_hidden = true
	for entry in Array(d.get_files()) + Array(d.get_directories()):
		if FsLinks.is_link(dir.path_join(entry)):
			OS.execute("unlink", [dir.path_join(entry)])
		elif d.dir_exists(entry):
			_unlink(dir.path_join(entry))


func _empty(dir : String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	for sub in d.get_directories():
		_empty(dir.path_join(sub))
	DirAccess.remove_absolute(dir)
