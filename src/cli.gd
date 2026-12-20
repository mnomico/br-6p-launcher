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
	var game_dir : String = opts.get("game", "")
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
