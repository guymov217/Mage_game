extends SceneTree
## Check code loaded by name before starting long physics runs.
## godot --headless --path . -s tests/check_pair_batch.gd -- test_weld.gd test_pairs_wave3o.gd
## Additional test names can be comma-separated. No spells or gameplay tests run here.
const Suite := preload("res://tests/run_suites.gd")
const FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]
var issues := PackedStringArray()
var scripts := {}


func _load_script(path: String) -> void:
	if scripts.has(path):
		return
	scripts[path] = true
	if not FileAccess.file_exists(path):
		issues.append("Missing script " + path)
		return
	var code := load(path) as Script
	if code == null or not code.can_instantiate():
		issues.append("Cannot instantiate " + path)


func _data(path: String) -> Dictionary:
	var data := JSON.new()
	if data.parse(FileAccess.get_file_as_string(path)) != OK or not data.data is Dictionary:
		issues.append("%s line %d %s" % [path, data.get_error_line(), data.get_error_message()])
		return {}
	return data.data


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var start := Time.get_ticks_msec()
	var watch := Suite.CompileWatch.new()
	OS.add_logger(watch)
	var table := _data("res://data/pairs.json")
	var tuning := _data("res://data/tuning.json")
	table.erase("_about")
	var count := 0
	for key: String in table:
		var entry: Variant = table[key]
		if not entry is Dictionary or not entry.get("script") is String or not entry.get("forms") is Array:
			issues.append("Incomplete entry " + key)
			continue
		_load_script(entry.script)
		if not tuning.has(entry.get("tuning", "")):
			issues.append("Missing tuning for " + key)
		if key.ends_with("+"):
			continue  # a single-school extension
		count += 1
		# Fire + Nature is the outstanding five-form legacy entry.
		if key == "fire+nature" and entry.forms == ["bolt", "wall", "nova", "rune", "raise"]:
			continue
		if entry.forms.size() != FORMS.size() or not FORMS.all(func(form): return form in entry.forms):
			issues.append("Incomplete or duplicated forms in " + key)
		if not entry.get("bot") is Array or entry.bot.is_empty():
			issues.append("Missing bot tactics for " + key)
			continue
		for play in entry.bot:
			if not play is Dictionary or play.get("form", "") not in entry.forms:
				issues.append("Bad bot form in " + key)
	if count == 0:
		issues.append("No pairs found")
	for arg in OS.get_cmdline_user_args():
		for file: String in arg.split(",", false):
			if file.get_file() != file or not file.begins_with("test_") or not file.ends_with(".gd"):
				issues.append("Expected a test file name, got " + file)
			else:
				_load_script("res://tests/" + file)
	OS.remove_logger(watch)
	issues.append_array(PackedStringArray(watch.errors))
	for msg in issues:
		printerr(msg)
	print("PAIR CHECK %d orders, %d scripts, %d errors (%d ms)" % [
		count, scripts.size(), issues.size(), Time.get_ticks_msec() - start])
	quit(0 if issues.is_empty() else 1)
