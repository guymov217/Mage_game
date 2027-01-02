extends Node
## What every seat sees at the start, past the map's special thing (main.gd -- --probe shots_seats). Not in the gate.
## ARENA=map HALL=seats (five and more: the open arena) STILLS=folder: one picture from each seat's own camera. Measured: thing_kit.gd.
const Look := preload("res://tests/thing_kit.gd")


func _ready() -> void:
	get_viewport().disable_3d = true
	_run.call_deferred()


func _run() -> void:
	var hall := int(OS.get_environment("HALL"))
	var m := DuelMatch.start(self, {"mode": "bot", "foe": "bot", "training": true, "party": true, "players": hall, "open_arena": hall > 4, "arena": OS.get_environment("ARENA"), "seed": 12,
		"round_s": 45.0, "max_rounds": 1, "probe": true, "headless": DisplayServer.get_name() == "headless"})
	for bot: DuelBot in m.training_bots:
		bot.set_physics_process(false)
	if is_instance_valid(m.bot):
		m.bot.set_physics_process(false)
	m._fight()
	for layer in m.court.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for i in 50:
		await get_tree().physics_frame
	Look.mark(m.court.things.things[0])
	await get_tree().physics_frame
	for row: Array in Look.views(m, 0.11):
		print("SEEN hall %d: %d sees of %d %.2f by eye, %.2f by camera" % [hall, row[0], row[1], row[2], row[3]])
	get_viewport().disable_3d = false
	for k in hall:
		m.cams[k].current = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s%d_seat%d.jpg" % [OS.get_environment("STILLS"), OS.get_environment("ARENA"), hall, k], 0.92)
	get_tree().quit()
