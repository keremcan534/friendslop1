extends SceneTree

var _assertions: int = 0
var _failures: Array[String] = []
var _current_suite: String = ""

func assert_true(cond: bool, msg: String) -> void:
	_assertions += 1
	if not cond:
		_failures.append("[%s] FAIL: %s" % [_current_suite, msg])

func assert_eq(actual, expected, msg: String) -> void:
	_assertions += 1
	if actual != expected:
		_failures.append("[%s] FAIL: %s (expected=%s, got=%s)" % [_current_suite, msg, str(expected), str(actual)])

func assert_approx(actual: float, expected: float, eps: float, msg: String) -> void:
	_assertions += 1
	if absf(actual - expected) > eps:
		_failures.append("[%s] FAIL: %s (expected=%s +/- %s, got=%s)" % [_current_suite, msg, str(expected), str(eps), str(actual)])

func _initialize() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	var target_suite := ""
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--suite" and i + 1 < args.size():
			target_suite = args[i + 1]

	var suite_paths: Array[String] = []
	var dir := DirAccess.open("res://tests")
	if dir == null:
		push_error("Could not open res://tests")
		quit(1)
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.begins_with("test_") and fname.ends_with(".gd") and fname != "test_runner.gd":
			var base := fname.get_basename()
			if target_suite == "" or base == target_suite:
				suite_paths.append("res://tests/" + fname)
		fname = dir.get_next()
	dir.list_dir_end()
	suite_paths.sort()

	if suite_paths.is_empty():
		print("FAIL: No test suites matched target='%s'" % target_suite)
		quit(1)
		return

	var suites_run := 0
	for path in suite_paths:
		_current_suite = path.get_file().get_basename()
		var script_res := load(path)
		if script_res == null or not script_res.can_instantiate():
			_failures.append("[%s] FAIL: Could not load or instantiate script %s" % [_current_suite, path])
			continue
		var instance = script_res.new()
		if not instance.has_method("run"):
			_failures.append("[%s] FAIL: Missing run(t) method" % _current_suite)
			continue
		var before_fail := _failures.size()
		var res = instance.run(self)
		if res is Object and res.has_method("is_valid"):
			pass
		suites_run += 1
		if _failures.size() == before_fail:
			print("PASS: %s" % _current_suite)
		else:
			print("FAIL: %s (%d failures)" % [_current_suite, _failures.size() - before_fail])

	print("=== SUMMARY: %d suites, %d assertions, %d failures ===" % [suites_run, _assertions, _failures.size()])
	for line in _failures:
		print(line)
	await _settle_audio()
	quit(0 if _failures.is_empty() else 1)

## Lets the audio thread let go of sounds the suites started; otherwise they count as leaks.
## Real time on purpose: the first frame's delta contains the whole run, so a timer ends at once.
func _settle_audio() -> void:
	var audio := root.get_node_or_null("AudioManager")
	if audio != null:
		audio.shutdown()
	var until := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < until:
		await process_frame
