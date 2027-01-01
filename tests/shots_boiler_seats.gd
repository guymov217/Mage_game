extends Node
## Pictures of a special thing from every seat's own camera (main.gd -- --probe shots_boiler_seats). Not in the gate.
## HALL=seats (five and more: the open arena, as in the game) STILLS=folder AT=ages after the touch, s (negative: before it). BETWEEN=1: from halfway between each seat and the next too.
## NEAR=m: those between stand so far from it, not as far as the seats.
## ARENA=lake (and so on): another map's thing.
## LOW=1: the signs as high as all the others (what they hid before party.things signs_up_m).
const Sight := preload("res://tests/sign_sight_kit.gd")
var m: DuelMatch
var cam: Camera3D
var b: Variant


func _ready() -> void:
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	_run.call_deferred()


func _run() -> void:
	seed(12)
	var hall := int(OS.get_environment("HALL"))
	m = DuelMatch.start(self, {"mode": "bot", "foe": "bot", "training": true, "party": true, "players": hall, "open_arena": hall > 4, "arena": OS.get_environment("ARENA") if OS.get_environment("ARENA") != "" else "alchemy_lab", "seed": 12,
		"round_s": 45.0, "max_rounds": 1, "probe": true, "headless": DisplayServer.get_name() == "headless"})
	for bot: DuelBot in m.training_bots:
		bot.set_physics_process(false)
	if is_instance_valid(m.bot):
		m.bot.set_physics_process(false)
	m._fight()
	for layer in m.court.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.fov = Tuning.f("camera.fov_deg")
	b = m.court.things.things[0]
	m.court.get_node("PartyRules").set_physics_process(false)
	if OS.get_environment("LOW") != "" and m.court.relics != null:
		for s: Node3D in m.court.relics.signs:
			s.rehang(s.yaw, 0.0)
	for i in 60:
		await get_tree().physics_frame
	var seats: Array = m.court.spawns.map(func(s: Marker3D) -> Vector3: return s.position)
	var signs: bool = m.court.relics != null                 # (the lake has none)
	print("SIGHT hall %d: seats %s; signs %s" % [hall, seats, m.court.relics.signs.map(func(s): return s.home) if signs else []])
	for k in seats.size() if signs else 0:
		print("SIGHT hall %d seat %d %s" % [hall, k, Sight.hidden(m, b, seats[k], m.cams[k])])
	if OS.get_environment("BETWEEN") != "" and signs:
		for deg in range(0, 360, 5):
			var at: Vector3 = b.position + (seats[0] - b.position).rotated(Vector3.UP, deg_to_rad(deg))
			print("SIGHT hall %d round %d %s" % [hall, deg, Sight.hidden(m, b, at, m.cams[0])])
	var out := OS.get_environment("STILLS")
	if out == "":
		get_tree().quit()
		return
	var ages := Array(OS.get_environment("AT").split_floats(",", false))
	b.shells[0].struck(b.position + Vector3(0.5, 1.2, 0.5), 90.0, Vector3(-1, 0, -1).normalized())
	while not ages.is_empty():
		var age: float = m.court.things.age_of(b)
		if age < float(ages[0]):
			await get_tree().physics_frame
			continue
		var at := float(ages.pop_front())
		get_tree().paused = true
		get_viewport().disable_3d = false
		for k in seats.size() * (2 if OS.get_environment("BETWEEN") != "" else 1):
			var q := k % seats.size()
			var stand: Vector3 = seats[q]
			if k >= seats.size():
				stand = b.position + (stand - b.position).rotated(Vector3.UP, PI / seats.size())
				if OS.get_environment("NEAR") != "":
					stand = b.position + (stand - b.position).normalized() * float(OS.get_environment("NEAR"))
			var spot: Vector3 = (b.to_global(b.pot(m.court.things.age_of(b)).origin) if b.has_method("pot") else b.position) + Vector3.UP * 1.5
			cam.global_transform = Sight.eyes(m.cams[q], stand, spot)
			var pivot := Vector3(stand.x, Tuning.f("camera.pivot_h_m"), stand.z)
			m.cams[q].arm_k = m.cams[q].clear_k(pivot, cam.global_position)   # (furniture behind him pulls it in, as in play)
			cam.global_position = m.cams[q]._eye(pivot, cam.global_position)
			cam.cull_mask = m.cams[q].cull_mask
			cam.current = true
			for i in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/h%d_%05d_s%02d.jpg" % [out, hall, roundi(at * 100.0), k], 0.92)
		get_viewport().disable_3d = true
		get_tree().paused = false
	get_tree().quit()
