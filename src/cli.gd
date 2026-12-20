class_name Cli
extends RefCounted
## Headless commands. Each prints what it did and returns the exit code.

const PATH_STYLES := {
	"windows": Installer.PathStyle.WINDOWS,
	"proton": Installer.PathStyle.PROTON,
	"native": Installer.PathStyle.NATIVE,
}


static func run(args : PackedStringArray) -> int:
	var command := args[0]
	var opts := {}
	for a in args.slice(1):
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else ""
	match command:
		"install":
			return install(opts, false)
		"prepare":
			return install(opts, true)
		"locate":
			return locate()
		"uninstall":
			return uninstall(opts)
		"launch":
			return launch(opts)
		_:
			printerr("Unknown command: %s" % command)
			return 2


## install builds and installs always; prepare only when something changed.
static func install(opts : Dictionary, only_if_needed : bool) -> int:
	var package := ModPackage.open(opts.get("package", ""))
	if package == null:
		printerr("Can't read the mod package: %s" % opts.get("package", ""))
		return 1
	var style := Installer.default_path_style()
	if opts.has("path-style"):
		style = PATH_STYLES[opts["path-style"]]
	var game_dir := _game_dir(opts)
	if game_dir == "":
		return 1
	var r : ModBuilder.Result
	if only_if_needed:
		r = Installer.prepare(package, game_dir, opts.get("exe", ""), style)
	else:
		r = Installer.install(package, game_dir, opts.get("exe", ""), style)
	if not r.ok():
		printerr("Install failed: %s %s %s" % [r.error, r.detail, ", ".join(r.files)])
		return 1
	print("%s mod %s in %s" % ["Installed" if r.rebuilt else "Up to date:", package.version(), game_dir])
	return 0


## Prints the Steam and game folders that the launcher would use.
static func locate() -> int:
	var config := LauncherConfig.load_from()
	var steam := config.resolve_steam_dir()
	var game := config.resolve_game_dir()
	print("Steam: %s" % (steam if steam != "" else "not found"))
	print("Game: %s" % (game if game != "" else "not found"))
	return 0 if game != "" else 1


## Starts the game through Steam: launch [--with-mod].
static func launch(opts : Dictionary) -> int:
	var steam := LauncherConfig.load_from().resolve_steam_dir()
	if steam == "":
		printerr("Steam not found")
		return 1
	var cmd := GameLauncher.command(steam, opts.has("with-mod"))
	print("Running: %s %s" % [cmd[0], " ".join(cmd[1])])
	return 0 if GameLauncher.launch(steam, opts.has("with-mod")) else 1


## Removes the mod from the game folder: uninstall [--game=GAME_DIR].
static func uninstall(opts : Dictionary) -> int:
	var game_dir := _game_dir(opts)
	if game_dir == "":
		return 1
	var r := Uninstaller.uninstall(game_dir)
	for rel in r.removed:
		print("Removed %s" % rel)
	for s in r.skipped:
		printerr("Left %s (%s)" % [s["path"], s["reason"]])
	return 0 if r.ok() else 1


## The game folder: --game, or the one found in Steam. Never a relative path:
## that would write or delete next to the working directory.
static func _game_dir(opts : Dictionary) -> String:
	var game_dir : String = opts.get("game", "")
	if game_dir == "":
		game_dir = LauncherConfig.load_from().resolve_game_dir()
	if game_dir == "" or not game_dir.is_absolute_path():
		printerr("Game not found: pass --game=GAME_DIR with an absolute path")
		return ""
	return game_dir
