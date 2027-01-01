extends "res://tests/film_furniture.gd"
## Pictures and the film of the wizard who truly grows (scripts/ordan/growing_wizard.gd). Not a suite.
##   -- --probe film_grow scout      (headless) what hangs low enough for a 2.9 m man to meet, in each social court
##   -- --probe film_grow drawing    what is meant, from real frames: ORDAN_FILM_OUT
##   -- --probe film_grow film       the film
const Growing := preload("res://scripts/ordan/growing_wizard.gd")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	if OS.has_environment("ORDAN_FILM_OUT"):
		out = OS.get_environment("ORDAN_FILM_OUT")
	var args := OS.get_cmdline_user_args()
	stills = args.has("drawing")
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 1.0
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	Engine.max_physics_steps_per_frame = 8
	if args.has("scout"):
		_scout.call_deferred()
	elif stills:
		_drawing.call_deferred()
	else:
		_grow_film.call_deferred()


func _scout() -> void:
	for arena: String in ["courtyard", "bell_market", "graveyard", "alchemy_lab", "greenhouse", "lake"]:
		var m := await _court(arena, 4 if arena == "lake" else 2)
		var space: PhysicsDirectSpaceState3D = Match.dss(m.wizard(0).f.torso)
		var seen := {}
		for ix in range(-36, 37):
			for iz in range(-28, 29):
				var at := Vector3(ix * 0.3, 1.5, iz * 0.3)
				var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - UP_ * 1.6, VoxelPart.LAYER_WORLD))
				if down.is_empty() or down.position.y > 0.2:
					continue
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + UP_ * 1.5, VoxelPart.LAYER_WORLD))
				if hit.is_empty():
					continue
				var n := "%s %s" % [hit.collider.name, hit.collider.get("model") if hit.collider is Breakable else hit.collider.get_class()]
				if not seen.has(n):
					seen[n] = [hit.position, hit.collider.get("hp"), 0]
				seen[n][2] += 1
		for n: String in seen:
			print("OVER ", arena, " ", n, " ", seen[n])
		print("FURN ", arena, " ", Breakable.all.filter(func(b): return is_instance_valid(b) and m.court.is_ancestor_of(b) and b.is_in_group("party_furniture")).map(func(b): return [b.name, b.model, b.global_position]))
		await Kit.close(self, m)
	get_tree().quit()


const UP_ := Vector3.UP


func _tick(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Four real frames beside one another: a dwarf, himself, a giant, and the one great hand.
func _drawing() -> void:
	var m := await _court("courtyard")
	get_viewport().disable_3d = false
	var a := m.wizard(0)
	var b := m.wizard(1)
	for row: Array in [["1", 0.9, 0.0], ["2", 1.8, 0.0], ["3", 2.9, 0.0], ["4", 1.8, 5.0]]:
		_stand(m, 0, Vector3(4.2, 0, -3.0), Vector3(4.2, 0, 4.0))
		_stand(m, 1, Vector3(5.7, 0, -3.0), Vector3(5.7, 0, 4.0))
		await _tick(70)
		if absf(row[1] - 1.8) > 0.05:
			Growing.grow(b, row[1], {"by": self})
		if row[2] > 0.0:
			Growing.hand(b, "L", row[2], {"by": self})
		await _tick(150)
		_see(Vector3(5.0, 1.5, 3.2), Vector3(5.0, 1.4, -3.0), 34.0)
		await _snap("grow_" + row[0])
		Growing.let_go(b, self)
		Growing.hand_go(b, "L", self)
		await _tick(90)
		print("BACK ", b.f.grown, " ", b.f.growing)
	get_tree().quit()


func _grow_film() -> void:
	get_tree().quit()
