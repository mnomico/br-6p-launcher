class_name LauncherUI
extends Control
## The launcher's only screen, a thin layer over the core: it finds the game,
## prepares the mod and starts it. It looks like the game's main menu, with the
## fonts, sounds and cursors of the installed game (GameTheme). Every text comes
## from Strings.

const REPO_URL := "https://github.com/mnomico/br-6p-launcher"
const RELEASES_URL := REPO_URL + "/releases"
const TEXT := Color(1, 1, 1)
const FAIL_COLOR := Color("e0544c")
const UPDATE_COLOR := Color("e0b04c")
## The game's menu: labels of size 26 with a black shadow; the version below at
## 56 % opacity.
const MENU_SIZE := 26
const SMALL_SIZE := 14
const SMALL_ALPHA := 0.56
## Hotspots of the game's cursors, as its CursorManager sets them.
const CURSOR_POINT_HOTSPOT := Vector2(12, 0)
const CURSOR_HOVER_HOTSPOT := Vector2(9, 0)
const BACKGROUND_SHADER := preload("res://src/menu_background.gdshader")

var config : LauncherConfig
var store : ModStore
var home := OS.get_environment("HOME")
var path_style := Installer.default_path_style()
## The release notes of the downloaded version, once the updater knows them.
var release_url := RELEASES_URL
## Whether to look for a new mod version when the window opens (off in screenshots).
var check_updates := true
var updater := Updater.new()
var _update_checked := false
## The latest mod version needs a newer launcher.
var _launcher_outdated := false

var steam_dir := ""
var game_dir := ""

var game_theme := GameTheme.new()
var _ui_theme := Theme.new()
var _game_text : Label
var _mod_text : Label
var _play : MenuItem
var _original : MenuItem
var _steam_item : MenuItem
var _game_item : MenuItem
var _uninstall : MenuItem
var _update : MenuItem
var _table : TextureRect
var _vignette : TextureRect
var _hover_player : AudioStreamPlayer
var _press_player : AudioStreamPlayer
var _dialog : FileDialog
var _confirm : ConfirmationDialog
var _picking := ""


func _init(launcher_config := LauncherConfig.load_from(), mod_store := ModStore.new()) -> void:
	config = launcher_config
	store = mod_store


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = _ui_theme
	_build()
	add_child(updater)
	refresh()


## Checks everything again and updates the screen.
func refresh() -> void:
	_set_line(_game_text, "game", "", Strings.t("checking"))
	_set_line(_mod_text, "mod", "", Strings.t("checking"))
	_play.disabled = true
	_original.disabled = true
	await get_tree().process_frame
	if check_updates and not _update_checked:
		_update_checked = true
		var u : Updater.Result = await updater.update(store, config)
		if u.release_url != "":
			release_url = u.release_url
		if u.launcher_url != "":
			show_launcher_update(u.launcher_url)
		if u.status == Updater.STATUS_LAUNCHER_OUTDATED:
			_launcher_outdated = true
	steam_dir = config.resolve_steam_dir(home)
	game_dir = config.resolve_game_dir(home)
	if game_dir != "" and not game_theme.from_game:
		apply_theme(GameTheme.load_from(Installer.exe_path(game_dir)))
	_steam_item.tooltip_text = steam_dir
	_game_item.tooltip_text = game_dir
	_original.disabled = steam_dir == "" or game_dir == ""
	if steam_dir == "":
		_set_line(_game_text, "game", "fail", Strings.t("steam_not_found"))
	elif game_dir == "":
		_set_line(_game_text, "game", "fail", Strings.t("game_not_found"))
	else:
		_set_line(_game_text, "game", "ok", Strings.t("game_found"))
	var texture := store.screenshot()
	if texture != null:
		_table.texture = texture
	_uninstall.visible = game_dir != "" and not Installer.read_state(game_dir).is_empty()
	if game_dir == "":
		_set_line(_mod_text, "mod", "fail", Strings.t("mod_no_game"))
		return
	if _launcher_outdated:
		_set_line(_mod_text, "mod", "fail", Strings.t("mod_launcher_outdated"))
		return
	var package := store.package()
	if package == null:
		_set_line(_mod_text, "mod", "fail", Strings.t("mod_no_package"))
		return
	var r := Installer.prepare(package, game_dir, "", path_style)
	if r.ok():
		_set_line(_mod_text, "mod", "ok", Strings.t("mod_ready") % package.version())
		_play.disabled = steam_dir == ""
	else:
		_set_line(_mod_text, "mod", "fail", error_text(r.error))
		_mod_text.tooltip_text = "\n".join(r.files) if not r.files.is_empty() else r.detail
		if r.error == ModBuilder.ERR_BROKEN_PACKAGE:
			# Forget the damaged download: the next time the updater downloads it again.
			package = null
			DirAccess.remove_absolute(store.package_path())
			config.mod_version = ""
			config.save()
	_uninstall.visible = not Installer.read_state(game_dir).is_empty()


## Dresses the window with the game's fonts, sounds, cursors and vignette.
func apply_theme(t : GameTheme) -> void:
	game_theme = t
	_ui_theme.default_font = t.font
	_ui_theme.default_font_size = 16
	_ui_theme.set_font("font", "MenuItem", t.font)
	_ui_theme.set_font_size("font_size", "MenuItem", MENU_SIZE)
	_ui_theme.set_font("font", "Title", t.font)
	_ui_theme.set_font("font", "Subtitle", t.subtitle_font)
	_ui_theme.set_font("font", "Small", t.font)
	_hover_player.stream = t.hover_sound
	_press_player.stream = t.press_sound
	if t.vignette != null:
		_vignette.texture = t.vignette
	if t.cursor_point != null:
		Input.set_custom_mouse_cursor(t.cursor_point, Input.CURSOR_ARROW, CURSOR_POINT_HOTSPOT)
	if t.cursor_hover != null:
		Input.set_custom_mouse_cursor(t.cursor_hover, Input.CURSOR_POINTING_HAND, CURSOR_HOVER_HOTSPOT)


static func error_text(error : String) -> String:
	match error:
		ModBuilder.ERR_GAME_CHANGED:
			return Strings.t("mod_game_changed")
		ModBuilder.ERR_ENGINE_VERSION:
			return Strings.t("mod_engine")
		ModBuilder.ERR_LAUNCHER_OUTDATED:
			return Strings.t("mod_launcher_outdated")
		Installer.ERR_FOREIGN_OVERRIDE:
			return Strings.t("mod_foreign_override")
		ModBuilder.ERR_BROKEN_PACKAGE:
			return Strings.t("mod_broken")
		Installer.ERR_NO_GAME:
			return Strings.t("game_not_found")
		_:
			return Strings.t("mod_write")


## A status line, in the style of the menu's version label: "GAME: FOUND."
func _set_line(label : Label, key : String, state : String, message : String) -> void:
	label.text = (Strings.t(key) + ": " + message).to_upper()
	label.self_modulate = Color(FAIL_COLOR, 1.0) if state == "fail" else Color(TEXT, SMALL_ALPHA)
	label.tooltip_text = ""


func _launch(with_mod : bool) -> void:
	if GameLauncher.launch(steam_dir, with_mod):
		# Let the press sound play before the window closes.
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()
	else:
		_set_line(_mod_text, "mod", "fail", Strings.t("launch_failed"))


func _pick(which : String) -> void:
	_picking = which
	var current := steam_dir if which == "steam" else game_dir
	_dialog.title = Strings.t("pick_steam" if which == "steam" else "pick_game")
	_dialog.current_dir = current if current != "" else home
	_dialog.popup_centered_ratio(0.8)


func _on_folder_picked(dir : String) -> void:
	if _picking == "steam":
		config.steam_dir = dir
	else:
		config.game_dir = dir
	config.save()
	refresh()


func _on_uninstall_confirmed() -> void:
	var r := Uninstaller.uninstall(game_dir)
	_uninstall.visible = not Installer.read_state(game_dir).is_empty()
	if r.ok():
		_set_line(_mod_text, "mod", "ok", Strings.t("mod_uninstalled"))
	else:
		_set_line(_mod_text, "mod", "fail", Strings.t("mod_uninstall_left") % ", ".join(r.skipped.map(func(s): return s["path"])))
	_play.disabled = true


## Saves the game's logs on the desktop, for a bug report, and opens that folder.
func _save_logs() -> void:
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	var file := "buckshot-logs-%s.txt" % Time.get_datetime_string_from_system().replace(":", "-")
	var logs := GameLogs.find(game_dir)
	var saved := GameLogs.export_txt(logs, dir.path_join(file)) if logs != "" else 0
	if saved > 0:
		_set_line(_mod_text, "mod", "ok", Strings.t("logs_saved") % file)
		OS.shell_open(dir)
	else:
		_set_line(_mod_text, "mod", "fail", Strings.t("logs_none" if saved == 0 else "logs_failed"))


## Shows the discreet notice of a newer launcher (#39).
func show_launcher_update(url : String) -> void:
	_update.tooltip_text = url
	_update.visible = true


# --- Layout ---------------------------------------------------------------
# Like the game's menu: the title on top, the options centered below it, the
# state in small letters at the bottom left and the rest at the bottom right.

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_table = TextureRect.new()
	_table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_table.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = BACKGROUND_SHADER
	_table.material = material
	add_child(_table)
	_vignette = TextureRect.new()
	_vignette.texture = _default_vignette()
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vignette.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_vignette)

	var title := _text(Strings.t("title"), "Title", 64)
	title.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	title.position.y = 70
	add_child(title)
	var subtitle := _text(Strings.t("subtitle"), "Subtitle", 22)
	subtitle.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	subtitle.position.y = 150
	add_child(subtitle)
	for l in [title, subtitle]:
		l.grow_horizontal = GROW_DIRECTION_BOTH
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_condense(title)

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 0)
	menu.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	menu.grow_horizontal = GROW_DIRECTION_BOTH
	menu.position.y = 300
	add_child(menu)
	_play = _item(menu, Strings.t("play_mod"), "MenuItem", _launch.bind(true))
	_original = _item(menu, Strings.t("play_original"), "MenuItem", _launch.bind(false))
	_item(menu, Strings.t("release_notes"), "MenuItem", func(): OS.shell_open(release_url))
	_uninstall = _item(menu, Strings.t("uninstall"), "MenuItem", func(): _confirm.popup_centered())
	_item(menu, Strings.t("exit"), "MenuItem", func(): get_tree().quit())
	# A container resets its children's scale: the whole column is narrowed.
	_condense(menu)

	var status := VBoxContainer.new()
	status.add_theme_constant_override("separation", 2)
	status.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	status.grow_vertical = GROW_DIRECTION_BEGIN
	status.offset_left = 24
	status.offset_bottom = -20
	status.offset_right = 560
	add_child(status)
	_game_text = _text("", "Small", SMALL_SIZE)
	_mod_text = _text("", "Small", SMALL_SIZE)
	for l in [_game_text, _mod_text]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = MOUSE_FILTER_PASS
		status.add_child(l)

	var corner := VBoxContainer.new()
	corner.add_theme_constant_override("separation", 2)
	corner.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	corner.grow_horizontal = GROW_DIRECTION_BEGIN
	corner.grow_vertical = GROW_DIRECTION_BEGIN
	corner.offset_right = -24
	corner.offset_bottom = -20
	add_child(corner)
	_update = _item(corner, Strings.t("launcher_update"), "Small", func(): OS.shell_open(_update.tooltip_text))
	_update.add_theme_color_override("font_color", UPDATE_COLOR)
	_update.visible = false
	_steam_item = _item(corner, Strings.t("steam_folder"), "Small", _pick.bind("steam"))
	_game_item = _item(corner, Strings.t("game_folder"), "Small", _pick.bind("game"))
	_item(corner, Strings.t("logs"), "Small", _save_logs)
	_item(corner, Strings.t("repo"), "Small", func(): OS.shell_open(REPO_URL))
	for item in corner.get_children():
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		item.self_modulate.a = SMALL_ALPHA

	_hover_player = AudioStreamPlayer.new()
	_hover_player.volume_db = 3.0
	add_child(_hover_player)
	_press_player = AudioStreamPlayer.new()
	add_child(_press_player)

	_dialog = FileDialog.new()
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.dir_selected.connect(_on_folder_picked)
	add_child(_dialog)
	_confirm = ConfirmationDialog.new()
	_confirm.title = Strings.t("uninstall")
	_confirm.dialog_text = Strings.t("uninstall_confirm")
	_confirm.ok_button_text = Strings.t("uninstall")
	_confirm.cancel_button_text = Strings.t("cancel")
	_confirm.confirmed.connect(_on_uninstall_confirmed)
	add_child(_confirm)
	apply_theme(game_theme)


## Narrows a label like the game's menu does, around its center.
func _condense(l : Control) -> void:
	var center := func(): l.pivot_offset = l.size / 2
	l.resized.connect(center)
	center.call_deferred()
	l.scale.x = GameTheme.CONDENSE


func _text(text : String, variation : String, size : int) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.theme_type_variation = variation
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_shadow_color", Color.BLACK)
	return l


func _item(parent : Control, text : String, variation : String, action : Callable) -> MenuItem:
	var item := MenuItem.new()
	item.text = text.to_upper()
	item.theme_type_variation = variation
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_color_override("font_shadow_color", Color.BLACK)
	if variation == "Small":
		item.add_theme_font_size_override("font_size", SMALL_SIZE)
	item.hovered.connect(_play_sound.bind(true))
	item.pressed.connect(func():
		_play_sound(false)
		action.call())
	parent.add_child(item)
	return item


func _play_sound(hover : bool) -> void:
	var player := _hover_player if hover else _press_player
	if player.stream == null:
		return
	if hover:
		player.pitch_scale = randf_range(0.95, 1.0)
	player.play()


## Dark corners for when the game's vignette isn't available.
static func _default_vignette() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0))
	gradient.set_color(1, Color(0, 0, 0, 0.85))
	gradient.set_offset(0, 0.45)
	var t := GradientTexture2D.new()
	t.gradient = gradient
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 1.0)
	return t
