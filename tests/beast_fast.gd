extends Node
## Diagnostic only. The complete shards use the normal --test runner.
## --probe beast_fast --rooms alchemy_toad --ids warp_weft,plummet_bulk,hopvine
const Runner := preload("res://tests/runner.gd")
const Sweep := preload("res://tests/test_pair_beasts.gd")
const METHODS := {"alchemy_toad":"test_small","living_bell":"test_large",
	"pot_heart":"test_pot_heart","moth_mother":"test_moth_mother"}


func _select(text: String, allowed: Array) -> Array:
	if text == "*":
		return allowed.duplicate()
	var selected := []
	for item: String in text.split(",",true):
		if item.is_empty() or item not in allowed or item in selected:
			return []
		selected.append(item)
	return selected


func _ready() -> void:
	var cli := OS.get_cmdline_user_args()
	if cli.size() != 6 or cli[0] != "--probe" or cli[1] != "beast_fast" or cli[2] != "--rooms" or cli[4] != "--ids":
		printerr("Expected --probe beast_fast --rooms ROOM,... --ids ORDER,...")
		get_tree().quit(2)
		return
	var rooms := _select(cli[3],METHODS.keys())
	var ids := _select(cli[5],Sweep.BOOK.keys())
	if rooms.is_empty() or ids.is_empty() or Engine.physics_ticks_per_second != 120:
		printerr("Unknown or duplicate order/room, or wrong physics rate")
		get_tree().quit(2)
		return
	var watch := Runner.ScriptWatch.new()
	OS.add_logger(watch)
	Fighter._listed.clear()
	var runner := Runner.new()
	add_child(runner)
	var suite := Sweep.new()
	suite.t = runner
	runner.add_child(suite)
	var started := Time.get_ticks_msec()
	print("BEAST_DIAG_BEGIN ",Time.get_datetime_string_from_system(true),"Z ",JSON.stringify({"rooms":rooms,"ids":ids}))
	for key: String in rooms:
		runner.current = "test_pair_beasts."+String(METHODS[key])
		Save.reset()
		var previous := get_tree().root.world_3d
		get_tree().root.world_3d = World3D.new()
		previous = null
		seed(hash(runner.current))
		var begin := Time.get_ticks_msec()
		var prior := runner.failures
		print("BEAST_DIAG_ROOM ",key," ",runner.current," seed=",hash(runner.current))
		await suite.answers(key,["bolt"],ids)
		for child: Node in suite.get_children():
			child.queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
		var error := watch.take()
		runner.check(error.is_empty(),error)
		print("BEAST_DIAG_END_ROOM ",key," failures=",runner.failures-prior," ms=",Time.get_ticks_msec()-begin)
	suite.queue_free()
	await get_tree().process_frame
	var cleanup_error := watch.take()
	runner.check(cleanup_error.is_empty(),cleanup_error)
	OS.remove_logger(watch)
	print("BEAST_DIAG_TOTAL ",Time.get_datetime_string_from_system(true),"Z expected=",rooms.size()*ids.size(),
		" failures=",runner.failures," ms=",Time.get_ticks_msec()-started)
	get_tree().quit(0 if runner.failures==0 else 1)
