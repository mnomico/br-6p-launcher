class_name FakeGame
extends RefCounted
## Fake Steam installs and games for the tests, always inside a temporary folder.
## The fake game is a small executable with a pack embedded at its end, like
## Buckshot Roulette.exe: PCKPacker writes the pack, and its file_base is moved to
## an absolute offset inside the executable, as Godot 4.1's exporter does.

const FIXTURES := "res://tests/fixtures"

## Files of the fake game: res:// path -> bytes. scripts/a.gd and data/b.bin are
## the ones the fake mod modifies (fixtures text and binary).
static func game_files() -> Dictionary:
	return {
		"res://scripts/a.gd": fixture("text.src"),
		"res://data/b.bin": fixture("binary.src"),
		"res://keep.txt": "untouched game file\n".to_utf8_buffer(),
	}


static func fixture(name : String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(FIXTURES.path_join(name))


## Writes an executable with the files embedded as a pack. engine overrides the
## engine version written in the pack header ("4.1.1" by default).
static func write_exe(exe_path : String, files : Dictionary, engine := "") -> void:
	DirAccess.make_dir_recursive_absolute(exe_path.get_base_dir())
	var tmp := exe_path + ".pck"
	var packer := PCKPacker.new()
	packer.pck_start(tmp)
	var sources := []
	for path in files:
		var src := tmp + ".%d" % sources.size()
		write(src, files[path])
		sources.append(src)
		packer.add_file(path, src)
	packer.flush()
	var pck := FileAccess.get_file_as_bytes(tmp)
	for src in sources:
		DirAccess.remove_absolute(src)
	DirAccess.remove_absolute(tmp)
	var stub := "MZ fake game executable\n".to_utf8_buffer()
	stub.resize(4096)
	# Header: magic, format version, major, minor, patch, flags, file_base (offset 24).
	pck.encode_u64(24, pck.decode_u64(24) + stub.size())
	if engine != "":
		var v := engine.split(".")
		for i in 3:
			pck.encode_u32(8 + 4 * i, v[i].to_int())
	var out := stub
	out.append_array(pck)
	var trailer := PackedByteArray()
	trailer.resize(12)
	trailer.encode_u64(0, pck.size())
	trailer.encode_u32(8, PackReader.MAGIC)
	out.append_array(trailer)
	write(exe_path, out)


## Builds a mod package (zip) for the fake game: scripts/a.gd and data/b.bin
## modified with the fixture deltas, and one new file. overrides changes manifest
## fields (for example the format).
static func write_package(zip_path : String, overrides := {}) -> void:
	var zip := ZIPPacker.new()
	zip.open(zip_path)
	var add := func(name : String, bytes : PackedByteArray):
		zip.start_file(name)
		zip.write_file(bytes)
		zip.close_file()
	add.call("deltas/000.vcdiff", fixture("text.vcdiff"))
	add.call("deltas/001.vcdiff", fixture("binary.vcdiff"))
	var new_file := "extends Node\n# new file of the fake mod\n".to_utf8_buffer()
	add.call("files/scripts/new_class.gd", new_file)
	add.call("loader.gd", "extends Node\n# fake loader\n".to_utf8_buffer())
	var manifest := {
		"format": 1,
		"mod_version": "1.2.3",
		"engine_version": "4.1.1",
		"modified": [
			{"path": "res://scripts/a.gd", "original_md5": PackReader.md5_of(fixture("text.src")), "result_md5": PackReader.md5_of(fixture("text.tgt")), "delta": "deltas/000.vcdiff"},
			{"path": "res://data/b.bin", "original_md5": PackReader.md5_of(fixture("binary.src")), "result_md5": PackReader.md5_of(fixture("binary.tgt")), "delta": "deltas/001.vcdiff"},
		],
		"new": [{"path": "res://scripts/new_class.gd", "md5": PackReader.md5_of(new_file), "file": "files/scripts/new_class.gd"}],
		"global_script_classes": [{"base": "Node", "class": "NewClass", "icon": "", "language": "GDScript", "path": "res://scripts/new_class.gd"}],
		"settings": {"rendering/lights_and_shadows/positional_shadow/atlas_size": "2048"},
	}
	manifest.merge(overrides, true)
	add.call("manifest.json", JSON.stringify(manifest, "\t").to_utf8_buffer())
	zip.close()


static func write(path : String, bytes : PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
