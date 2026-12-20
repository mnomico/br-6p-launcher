class_name MenuItem
extends Label
## A label of the menu that works as a button, like the ones of the game's menu:
## it dims to half while the mouse is over it or it has the focus.

signal pressed
## The mouse or the focus just came in (the window plays the hover sound).
signal hovered

const HOVER_ALPHA := 0.5
const DISABLED_ALPHA := 0.25

var disabled := false:
	set(value):
		disabled = value
		mouse_default_cursor_shape = CURSOR_ARROW if value else CURSOR_POINTING_HAND
		_update()
var _hover := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	focus_entered.connect(_set_hover.bind(true))
	focus_exited.connect(_set_hover.bind(false))
	# No focus box: the game marks the focused item only by dimming it.
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _gui_input(event : InputEvent) -> void:
	if disabled:
		return
	var click : bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if click or event.is_action_pressed("ui_accept"):
		accept_event()
		pressed.emit()


func _set_hover(value : bool) -> void:
	if value and not _hover and not disabled:
		hovered.emit()
	_hover = value
	_update()


func _update() -> void:
	modulate.a = DISABLED_ALPHA if disabled else (HOVER_ALPHA if _hover else 1.0)
