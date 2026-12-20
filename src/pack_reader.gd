class_name PackReader
extends RefCounted
## Reads a Godot 4.1 resource pack (format v2), either a standalone .pck or the
## pack embedded at the end of an executable, like the one in
## Buckshot Roulette.exe. In format v2 the header's file_base is an absolute
## offset inside the file, and every entry carries the MD5 of its contents.

const MAGIC := 0x43504447  # "GDPC"
const FORMAT_VERSION := 2

var path := ""
## Engine version that wrote the pack, as "major.minor.patch".
var engine_version := ""
## res:// path -> {"offset": absolute offset in the file, "size", "md5": hex}
var entries := {}


## Returns null if the file can't be read or isn't a v2 pack.
static func open(file_path : String) -> PackReader:
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null or f.get_length() < 16:
		return null
	var start := 0
	f.seek_end(-4)
	if f.get_32() == MAGIC:
		f.seek_end(-12)
		start = f.get_length() - 12 - f.get_64()
	if start < 0:
		return null
	f.seek(start)
	if f.get_32() != MAGIC or f.get_32() != FORMAT_VERSION:
		return null
	var reader := PackReader.new()
	reader.path = file_path
	reader.engine_version = "%d.%d.%d" % [f.get_32(), f.get_32(), f.get_32()]
	f.get_32()  # flags
	var file_base := f.get_64()
	f.get_buffer(64)  # reserved
	var count := f.get_32()
	for i in count:
		var name := f.get_buffer(f.get_32()).get_string_from_utf8()
		var offset := f.get_64()
		var size := f.get_64()
		var md5 := f.get_buffer(16).hex_encode()
		f.get_32()  # flags
		if f.eof_reached():
			return null
		reader.entries[name] = {"offset": file_base + offset, "size": size, "md5": md5}
	return reader


func has(res_path : String) -> bool:
	return entries.has(res_path)


## MD5 that the index records for a file, in hex.
func md5(res_path : String) -> String:
	return entries[res_path]["md5"]


func read(res_path : String) -> PackedByteArray:
	var e : Dictionary = entries[res_path]
	var f := FileAccess.open(path, FileAccess.READ)
	f.seek(e["offset"])
	return f.get_buffer(e["size"])


static func md5_of(bytes : PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(bytes)
	return ctx.finish().hex_encode()
