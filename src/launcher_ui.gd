class_name LauncherUI
extends Control
## The launcher's only screen, a thin layer over the core: it finds the game,
## prepares the mod and starts it. Every text comes from Strings.

const REPO_URL := "https://github.com/mnomico/br-6p-launcher"
const RELEASES_URL := REPO_URL + "/releases"
const BACKGROUND := Color("141414")
const TEXT := Color("e8e2d6")
const DIM := Color("8c867c")
const OK_COLOR := Color("7fc77f")
const FAIL_COLOR := Color("e0544c")
const ACCENT := Color("9e1b17")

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

var _game_icon : Label
var _game_text : Label
var _mod_icon : Label
var _mod_text : Label
var _play : Button
var _original : Button
var _steam_path : Label
var _game_path : Label
var _uninstall : LinkButton
var _update : LinkButton
var _table : TextureRect
var _dialog : FileDialog
var _confirm : ConfirmationDialog
var _picking := ""


func _init(launcher_config := LauncherConfig.load_from(), mod_store := ModStore.new()) -> void:
	config = launcher_config
	store = mod_store


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	add_child(updater)
	refresh()


## Checks everything again and updates the screen.
func refresh() -> void:
	_set_line(_game_icon, _game_text, "", Strings.t("checking"))
	_set_line(_mod_icon, _mod_text, "", Strings.t("checking"))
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
	_steam_path.text = steam_dir
	_game_path.text = game_dir
	_original.disabled = steam_dir == "" or game_dir == ""
	if steam_dir == "":
		_set_line(_game_icon, _game_text, "fail", Strings.t("steam_not_found"))
	elif game_dir == "":
		_set_line(_game_icon, _game_text, "fail", Strings.t("game_not_found"))
	else:
		_set_line(_game_icon, _game_text, "ok", Strings.t("game_found"))
	var texture := store.screenshot()
	if texture != null:
		_table.texture = texture
	_uninstall.visible = game_dir != "" and not Installer.read_state(game_dir).is_empty()
	if game_dir == "":
		_set_line(_mod_icon, _mod_text, "fail", Strings.t("mod_no_game"))
		return
	if _launcher_outdated:
		_set_line(_mod_icon, _mod_text, "fail", Strings.t("mod_launcher_outdated"))
		return
	var package := store.package()
	if package == null:
		_set_line(_mod_icon, _mod_text, "fail", Strings.t("mod_no_package"))
		return
	var r := Installer.prepare(package, game_dir, "", path_style)
	if r.ok():
		_set_line(_mod_icon, _mod_text, "ok", Strings.t("mod_ready") % package.version())
		_play.disabled = steam_dir == ""
	else:
		_set_line(_mod_icon, _mod_text, "fail", error_text(r.error))
		_mod_text.tooltip_text = "\n".join(r.files) if not r.files.is_empty() else r.detail
		if r.error == ModBuilder.ERR_BROKEN_PACKAGE:
			# Forget the damaged download: the next time the updater downloads it again.
			package = null
			DirAccess.remove_absolute(store.package_path())
			config.mod_version = ""
			config.save()
	_uninstall.visible = not Installer.read_state(game_dir).is_empty()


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


func _set_line(icon : Label, text : Label, state : String, message : String) -> void:
	icon.text = {"ok": "✔", "fail": "✘"}.get(state, "")
	icon.add_theme_color_override("font_color", OK_COLOR if state == "ok" else FAIL_COLOR)
	text.text = message
	text.tooltip_text = ""


func _launch(with_mod : bool) -> void:
	if GameLauncher.launch(steam_dir, with_mod):
		get_tree().quit()
	else:
		_set_line(_mod_icon, _mod_text, "fail", Strings.t("launch_failed"))


func _pick(which : String) -> void:
	_picking = which
	_dialog.title = Strings.t("pick_steam" if which == "steam" else "pick_game")
	_dialog.current_dir = (steam_dir if which == "steam" else game_dir) if (steam_dir if which == "steam" else game_dir) != "" else home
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
		_set_line(_mod_icon, _mod_text, "ok", Strings.t("mod_uninstalled"))
	else:
		_set_line(_mod_icon, _mod_text, "fail", Strings.t("mod_uninstall_left") % ", ".join(r.skipped.map(func(s): return s["path"])))
	_play.disabled = true


## Shows the discreet notice of a newer launcher (#39).
func show_launcher_update(url : String) -> void:
	_update.uri = url
	_update.visible = true


# --- Layout ---------------------------------------------------------------

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = BACKGROUND
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)

	var title := _label(Strings.t("title"), 34, TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	column.add_child(body)

	_table = TextureRect.new()
	_table.texture = TablePlaceholder.make()
	_table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_table.size_flags_horizontal = SIZE_EXPAND_FILL
	_table.size_flags_stretch_ratio = 1.2
	body.add_child(_table)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 14)
	body.add_child(side)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	side.add_child(grid)
	for line in [["game", "_game_icon", "_game_text"], ["mod", "_mod_icon", "_mod_text"]]:
		grid.add_child(_label(Strings.t(line[0]), 20, DIM))
		var icon := _label("", 22, OK_COLOR)
		icon.custom_minimum_size.x = 22
		grid.add_child(icon)
		var text := _label("", 18, TEXT)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.mouse_filter = MOUSE_FILTER_PASS
		grid.add_child(text)
		set(line[1], icon)
		set(line[2], text)

	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	side.add_child(spacer)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	side.add_child(buttons)
	_play = _button(Strings.t("play_mod"), 22, true)
	_play.size_flags_horizontal = SIZE_EXPAND_FILL
	_play.size_flags_stretch_ratio = 1.6
	_play.custom_minimum_size.y = 68
	_play.pressed.connect(_launch.bind(true))
	buttons.add_child(_play)
	_original = _button(Strings.t("play_original"), 17, false)
	_original.size_flags_horizontal = SIZE_EXPAND_FILL
	_original.pressed.connect(_launch.bind(false))
	buttons.add_child(_original)

	for folder in [["steam", "steam_folder", "_steam_path"], ["game", "game_folder", "_game_path"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var pick := _button(Strings.t(folder[1]), 14, false)
		pick.custom_minimum_size.x = 150
		pick.pressed.connect(_pick.bind(folder[0]))
		row.add_child(pick)
		var path_label := _label("", 13, DIM)
		path_label.size_flags_horizontal = SIZE_EXPAND_FILL
		path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		path_label.clip_text = true
		row.add_child(path_label)
		set(folder[2], path_label)
		side.add_child(row)

	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 18)
	column.add_child(links)
	links.add_child(_link(Strings.t("release_notes"), func(): OS.shell_open(release_url)))
	links.add_child(_link(Strings.t("repo"), func(): OS.shell_open(REPO_URL)))
	_update = _link(Strings.t("launcher_update"), func(): OS.shell_open(_update.uri))
	_update.add_theme_color_override("font_color", Color("e0b04c"))
	_update.visible = false
	links.add_child(_update)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	links.add_child(gap)
	_uninstall = _link(Strings.t("uninstall"), func(): _confirm.popup_centered())
	links.add_child(_uninstall)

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


func _label(text : String, size : int, color : Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text : String, size : int, primary : bool) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = (ACCENT if primary else Color("2a2724")).lightened(0.12 if state == "hover" else 0.0)
		if state == "disabled":
			box.bg_color = Color("2a2724").darkened(0.3)
		if state == "focus":
			box.draw_center = false
			box.border_color = TEXT
			box.set_border_width_all(1)
		box.set_corner_radius_all(4)
		box.set_content_margin_all(10)
		b.add_theme_stylebox_override(state, box)
	b.add_theme_color_override("font_disabled_color", DIM.darkened(0.3))
	return b


func _link(text : String, action : Callable) -> LinkButton:
	var l := LinkButton.new()
	l.text = text
	l.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", DIM)
	l.pressed.connect(action)
	return l
