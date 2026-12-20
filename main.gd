extends Node
## Entry point. With a command after "--" the launcher runs headless and quits;
## that is also how the tests drive it:
##   godot --headless --path . -- install --package=PACKAGE.zip --game=GAME_DIR
##         [--exe=PACK_FILE] [--path-style=windows|proton|native]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return  # the window comes with the interface
	get_tree().quit(Cli.run(args))
