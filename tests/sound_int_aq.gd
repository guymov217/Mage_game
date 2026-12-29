extends "res://tests/ap_live_sound.gd"
const BATCH := ["balloon", "pinweight", "wrench", "wand_scale", "scale_vertigo", "sundial"]


func _ready() -> void:
	t = self
	var watch := Watch.new()
	OS.add_logger(watch)
	await get_tree().process_frame
	var passed := 0
	var total := 0
	for id: String in BATCH:
		if ONLY != "" and ONLY != id:
			continue
		for form: String in ["bolt","beam"]:
			for scene: String in ["duel","ward","toad"]:
				seed(1234)
				errors.clear()
				total += 1
				var result: Dictionary = await _case(id,form,scene)
				var fault := watch.take()
				check(fault.is_empty(),fault)
				if not result.is_empty() and errors.is_empty():
					passed += 1
				print("LIVE ",id," ",form," ",scene," ",JSON.stringify(result)," errors=",errors)
	OS.remove_logger(watch)
	print("LIVE_TOTAL ",passed,"/",total)
	get_tree().quit(0 if passed == total and total > 0 else 1)
