class_name ModPackage
extends RefCounted
## A mod package as published in the mod-v* releases: a zip with manifest.json,
## one VCDIFF delta per game file the mod modifies, the mod's new files and the
## loader. It carries no bytes of the game.

## Package formats this launcher understands.
const SUPPORTED_FORMAT := 1

var manifest := {}
var _zip : ZIPReader


## Returns null if the file isn't a readable package.
static func open(zip_path : String) -> ModPackage:
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		return null
	var parsed = JSON.parse_string(zip.read_file("manifest.json").get_string_from_utf8())
	if not parsed is Dictionary:
		return null
	var package := ModPackage.new()
	package._zip = zip
	package.manifest = parsed
	return package


func format() -> int:
	return int(manifest.get("format", 0))


func is_supported() -> bool:
	return format() <= SUPPORTED_FORMAT


func version() -> String:
	return str(manifest.get("mod_version", ""))


func engine_version() -> String:
	return str(manifest.get("engine_version", ""))


## Game files the mod modifies: [{path, original_md5, result_md5, delta}].
func modified() -> Array:
	return manifest.get("modified", [])


## New files of the mod: [{path, md5, file}].
func new_files() -> Array:
	return manifest.get("new", [])


## Global classes for _global_script_classes, with the StringName fields that
## Godot writes in its own class cache.
func global_script_classes() -> Array:
	return classes_from(manifest.get("global_script_classes", []))


static func classes_from(raw : Array) -> Array:
	var classes := []
	for c in raw:
		classes.append({
			"base": StringName(c["base"]),
			"class": StringName(c["class"]),
			"icon": c.get("icon", ""),
			"language": StringName(c["language"]),
			"path": c["path"],
		})
	return classes


## Project settings the mod changes: "section/key" -> value.
func settings() -> Dictionary:
	return settings_from(manifest.get("settings", {}))


static func settings_from(raw : Dictionary) -> Dictionary:
	var out := {}
	for key in raw:
		out[key] = str_to_var(raw[key])
	return out


func read(entry : String) -> PackedByteArray:
	return _zip.read_file(entry)
