extends Node
## Inspect the book and entry prompts. This probe uses the test save.
class Entry extends "res://scripts/main.gd":
	func _ready() -> void:
		_open(-1)


func _press(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		get_viewport().push_input(event)
	await get_tree().process_frame
	await get_tree().process_frame


func _capture(key: String) -> void:
	var path := OS.get_environment("SHOT_DIR")
	await RenderingServer.frame_post_draw
	if not path.is_empty():
		var err := get_viewport().get_texture().get_image().save_png(path.path_join(key + ".png"))
		if err != OK:
			push_error("Cannot save " + key)
			get_tree().quit(1)


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	var entry := Entry.new()
	add_child(entry)
	await get_tree().process_frame
	await _capture("courtyard")
	await _press(KEY_B)
	await _capture("chapter1")
	# Inspect the ink effect on a real trace independently of the AI's timing.
	var input := entry._court.caster
	entry._trial.disrupt("ink", Tuning.f("creature.ink.accuracy_s"), Tuning.f("creature.ink.accuracy_minus"))
	input.begin(input.wand_hand())
	var path := GlyphBank.canonical_path("M")
	for p in path:
		input.pen_to(input.stroke.crosshair + (p - path[0]) * 190.0)
	await get_tree().process_frame
	await _capture("ink_line")
	input.cancel("button")
	await _press(KEY_TAB)
	await _press(KEY_RIGHT)
	await _capture("bestiary")
	await _press(KEY_ENTER)
	await _capture("lantern")
	get_tree().quit()
