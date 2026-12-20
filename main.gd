extends Node
## Entry point. Without arguments it shows the launcher's window. With a command
## after "--" it runs headless and quits; that is also how the tests drive it:
##   godot --headless --path . -- install|prepare --package=PACKAGE.zip [--game=GAME_DIR]
##         [--exe=PACK_FILE] [--path-style=windows|proton|native]
##   godot --headless --path . -- locate
##   godot --headless --path . -- uninstall [--game=GAME_DIR]
##   godot --headless --path . -- launch [--with-mod]
## install always builds; prepare only when the game or the mod changed. Without
## --game they use the game folder found in Steam.
## For development, the window over other folders, optionally saving a screenshot:
##   godot --path . -- ui [--home=DIR] [--config=FILE] [--store=DIR] [--language=en|es]
##         [--path-style=...] [--api=RELEASES_URL | --no-update] [--screenshot=FILE.png]
##         [--theme-exe=GAME_EXE] (the look of that game, also when the folders are fake)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		add_child(LauncherUI.new())
	elif args[0] == "ui":
		_dev_ui(args.slice(1))
	else:
		get_tree().quit(Cli.run(args))


func _dev_ui(args : PackedStringArray) -> void:
	var opts := {}
	for a in args:
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else ""
	if opts.has("language"):
		Strings.language = opts["language"]
	var ui := LauncherUI.new(LauncherConfig.load_from(opts.get("config", LauncherConfig.DEFAULT_PATH)), ModStore.new(opts.get("store", ModStore.DIR)))
	if opts.has("home"):
		ui.home = opts["home"]
	if opts.has("path-style"):
		ui.path_style = Cli.PATH_STYLES[opts["path-style"]]
	ui.check_updates = not opts.has("no-update")
	if opts.has("theme-exe"):
		ui.game_theme = GameTheme.load_from(opts["theme-exe"])
	if opts.has("api"):
		ui.updater.api_url = opts["api"]
	add_child(ui)
	if opts.has("screenshot"):
		for i in 30:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(opts["screenshot"])
		get_tree().quit()
