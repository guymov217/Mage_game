extends "res://tests/glyph_reading_film.gd"
## Whose spell is named (docs/tech/glyph_reading.md D3, D4), as pictures: the player's own cast and then the foe's, in practice
## (PRACTICE=1: both named) and in any other fight (PRACTICE=0: only his own). SHOT_DIR=<dir> ... -- --probe names_look
var practice := OS.get_environment("PRACTICE") != "0"


func _ready() -> void:
	m = Kit.start(self, {"mode": "bot", "foe": "bot", "bot_tier": 1, "practice": practice, "probe": true, "headless": false,
		"clear_lane": true, "round_s": 160.0, "final_test_at_s": 150.0, "seed": 7})
	note = Label.new()   # (never shown: the pictures speak)
	add_child(note)
	note.hide()
	get_viewport().disable_3d = true
	_film()


func _film() -> void:
	if not await Kit.fight(self, m):
		get_tree().quit(1)
		return
	m.bot.set_physics_process(false)
	for slot in 2:
		m.inputs[slot].frame_clock = true
		m.inputs[slot].human = false
	await _wait(0.4)
	var hand = HumanHand.new(SEED)
	for slot in 2:
		var cs: Caster = m.casters[slot]
		cs.charged.connect(func(_ev: CastEvent) -> void: _shot("mine" if slot == 0 else "his"), CONNECT_ONE_SHOT)
		await _cast(slot, hand, "M" if slot == 0 else "wave", "bolt", "")
	print("DONE names_look")
	get_tree().quit()


func _shot(nm: String) -> void:
	get_viewport().disable_3d = false
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join("names_%s_%s.png" % ["practice" if practice else "real", nm]))
	get_viewport().disable_3d = true
