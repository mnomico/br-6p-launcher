class_name GameTheme
extends RefCounted
## The look of the game's main menu, taken from the copy of the game the player
## has installed: the launcher mounts the game's pack and loads the menu's fonts,
## sounds, cursors and vignette from it. None of it ships with the launcher.
## A game with a file at the same path as one of the launcher's isn't mounted.
## Without a usable game, every font is the default one and the rest stays null.

const FONT := "res://fonts/fake receipt.otf"
const SUBTITLE_FONT := "res://fonts/DOTMATRI.TTF"
const HOVER_SOUND := "res://audio/button_hover.ogg"
const PRESS_SOUND := "res://audio/button press3.ogg"
const CURSOR_POINT := "res://misc/cursor xp_point.png"
const CURSOR_HOVER := "res://misc/cursor xp_hover.png"
const VIGNETTE := "res://misc/menu vignette1.png"
## Resources of another engine version may not load: only 4.1 packs are mounted.
const ENGINE_PREFIX := "4.1."
## The menu draws its labels scaled to 76 % of their width.
const CONDENSE := 0.76

## Whether the font came from the game.
var from_game := false
var font : Font = ThemeDB.fallback_font
var subtitle_font : Font = ThemeDB.fallback_font
var hover_sound : AudioStream
var press_sound : AudioStream
var cursor_point : Texture2D
var cursor_hover : Texture2D
var vignette : Texture2D

## Packs mounted in this run: a mounted pack can't be unmounted.
static var _mounted := {}


static func load_from(exe_path : String) -> GameTheme:
	var t := GameTheme.new()
	if exe_path == "" or not _mount(exe_path):
		return t
	t.font = _load(FONT, t.font)
	t.from_game = t.font != ThemeDB.fallback_font
	t.subtitle_font = _load(SUBTITLE_FONT, t.font)
	t.hover_sound = _load(HOVER_SOUND, null)
	t.press_sound = _load(PRESS_SOUND, null)
	t.cursor_point = _load(CURSOR_POINT, null)
	t.cursor_hover = _load(CURSOR_HOVER, null)
	t.vignette = _load(VIGNETTE, null)
	return t


static func _mount(exe_path : String) -> bool:
	if _mounted.has(exe_path):
		return true
	var pack := PackReader.open(exe_path)
	if pack == null or not pack.engine_version.begins_with(ENGINE_PREFIX) or not pack.has(FONT + ".import"):
		return false
	if _shadows_launcher(pack):
		return false
	if not ProjectSettings.load_resource_pack(exe_path, false):
		return false
	_mounted[exe_path] = true
	return true


## A mounted pack hides the launcher's loose files with the same path (when it
## runs from source), so a game that has one isn't mounted. The project settings
## and the engine's caches in .godot/ are read only at startup and don't count.
static func _shadows_launcher(pack : PackReader) -> bool:
	for res_path in pack.entries:
		if res_path == "res://project.binary" or res_path.begins_with("res://.godot/"):
			continue
		if FileAccess.file_exists(res_path):
			return true
	return false


static func _load(res_path : String, fallback : Resource) -> Resource:
	var r : Resource = ResourceLoader.load(res_path) if ResourceLoader.exists(res_path) else null
	return r if r != null else fallback
