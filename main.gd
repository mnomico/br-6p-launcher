extends Node
## Entry point. With a command after "--" the launcher runs headless and quits;
## that is also how the tests drive it:
##   godot --headless --path . -- install|prepare --package=PACKAGE.zip --game=GAME_DIR
##         [--exe=PACK_FILE] [--path-style=windows|proton|native]
##   godot --headless --path . -- locate
##   godot --headless --path . -- uninstall [--game=GAME_DIR]
##   godot --headless --path . -- launch [--with-mod]
## install always builds; prepare only when the game or the mod changed. Without
## --game they use the game folder found in Steam.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return  # the window comes with the interface
	get_tree().quit(Cli.run(args))
