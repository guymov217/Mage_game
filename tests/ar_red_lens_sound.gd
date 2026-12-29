extends "res://tests/ap_live_sound.gd"
## Reuse the AP playback and hold assertions without changing its roster.


func _ready() -> void:
	t = self
	var watch := Watch.new()
	OS.add_logger(watch)
	await get_tree().process_frame
	var passed := 0
	for form: String in ["bolt", "beam"]:
		for scene: String in ["duel", "ward", "toad"]:
			seed(1234)
			errors.clear()
			var result := await _case("red_lens", form, scene)
			var fault := watch.take()
			check(fault.is_empty(), fault)
			if not result.is_empty() and errors.is_empty():
				passed += 1
			print("RED SOUND ", form, " ", scene, " ", JSON.stringify(result), " errors=", errors)
	OS.remove_logger(watch)
	print("RED SOUND TOTAL ", passed, "/6")
	get_tree().quit(0 if passed == 6 else 1)
