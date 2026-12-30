extends SceneTree
## Headless tests of the launcher core over fake folders in a temporary directory;
## they never touch a real Steam install. One line per check, then the result.
##   godot --headless --path . -s res://tests/run_tests.gd

const SUITES := [
	preload("res://tests/test_pack_reader.gd"),
	preload("res://tests/test_vcdiff.gd"),
	preload("res://tests/test_install.gd"),
	preload("res://tests/test_prepare.gd"),
	preload("res://tests/test_steam.gd"),
	preload("res://tests/test_uninstall.gd"),
	preload("res://tests/test_strings.gd"),
	preload("res://tests/test_updater.gd"),
	preload("res://tests/test_game_logs.gd"),
	preload("res://tests/test_game_theme.gd"),
]


func _init() -> void:
	_run.call_deferred()


## Runs after the main loop starts: some suites wait for the network.
func _run() -> void:
	var checks := 0
	var failures := 0
	var base := OS.get_cache_dir().path_join("br6p-tests-%d" % OS.get_process_id())
	for suite_script in SUITES:
		var suite : TestSuite = suite_script.new()
		suite.root = base.path_join(suite_script.resource_path.get_file().get_basename())
		if "tree" in suite:
			suite.tree = self
		DirAccess.make_dir_recursive_absolute(suite.root)
		await suite.run()
		suite.cleanup()
		checks += suite.checks
		failures += suite.failures
	DirAccess.remove_absolute(base)
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
