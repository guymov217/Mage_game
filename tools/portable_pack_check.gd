extends SceneTree
## Run this verifier in an empty project. Mount each finished pack in a fresh
## process. Do not instantiate its game, load native libraries or import assets.
var failures := 0


func _check(ok: bool, path: String) -> void:
	if not ok:
		failures += 1
		if failures <= 15:
			print("ORDAN_MISSING ", path)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://expected.json"))
	if args.size() != 1 or not ProjectSettings.load_resource_pack(args[0]):
		printerr("Could not mount the private playtest pack")
		quit(1)
		return
	for rel: String in ["project.binary", ".godot/global_script_class_cache.cfg", ".godot/extension_list.cfg"]:
		_check(FileAccess.file_exists("res://" + rel), rel)
	for rel: String in expected.raw:
		var path := "res://" + rel
		if expected.hashes.has(rel):
			_check(FileAccess.get_sha256(path) == expected.hashes[rel], rel)
		elif FileAccess.file_exists(path + ".remap"):
			var conf := ConfigFile.new()
			_check(conf.load(path + ".remap") == OK and FileAccess.file_exists(conf.get_value("remap", "path", "")), rel)
		else:
			_check(FileAccess.file_exists(path), rel)
	var mapped := {}
	for rel: String in expected.imports:
		var to: String = expected.imports[rel]
		var conf := ConfigFile.new()
		var source := "res://" + rel + ".import"
		_check(conf.load(source) == OK and conf.get_value("remap", "path", "") == "res://" + to, source)
		_check(FileAccess.file_exists("res://" + to), to)
		if expected.hashes.has(to):
			_check(FileAccess.get_sha256("res://" + to) == expected.hashes[to], "changed music " + to)
		mapped[to.get_file()] = true
	# Reject stale imports even if the original source was .gdignored.
	for name: String in DirAccess.get_files_at("res://.godot/imported"):
		if name.get_extension() in ["oggvorbisstr", "mp3str", "sample"]:
			_check(mapped.has(name), "undeclared audio " + name)
	for name: String in DirAccess.get_files_at("res://art/music/ours"):
		_check(expected.score.has("art/music/ours/" + name.trim_suffix(".import")), name)
	for dir: String in ["art/audio/music", "art/music/ours/stems", "art/music/eleven", "tests", "tools", "screens", "shots"]:
		_check(not DirAccess.dir_exists_absolute("res://" + dir), "unexpected " + dir)
	if failures == 0:
		print("ORDAN_PACK_OK %d resources, %d import remaps, %d score cues" % [expected.raw.size(), expected.imports.size(), expected.score.size()])
	else:
		print("ORDAN_PACK_REJECTED %d incomplete or unexpected entries" % failures)
	quit(int(failures > 0))
