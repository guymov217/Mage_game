extends "res://tests/film_furniture.gd"
## Bots throw each other (scripts/duel/bot/bot_throw.gd), filmed as it really happens: seeded fights between bots alone, nobody
## placed, nothing helped. Not a suite.
##   -- --probe film_bots film       ORDAN_FILM_BOTS=<JSON rows>   row: map, seats, rank, seed, which of that fight's throws (-1: none,
##                                   it only tells what there is; -2: every one), seconds kept after the crash
##                                   ORDAN_FILM_UNTIL: no fight is followed longer than this (s of its clock)
## It looks from the side of the line on which he is going to fly, from where thrower, man and thing are all in sight.
const Throws := preload("res://scripts/duel/bot/bot_throw.gd")
var s: RefCounted = null       # whose throw is being looked at
var him: Fighter = null
var trail := 0


func _film() -> void:
	quick = 9.0
	for row: Array in JSON.parse_string(OS.get_environment("ORDAN_FILM_BOTS")):
		await _fight(row)
	get_tree().quit()


func _fight(row: Array) -> void:
	get_viewport().disable_3d = true
	var sd := int(row[3])
	seed(sd)
	var m := DuelMatch.start(self, {"mode": "bot", "foe": "bot", "bot_tier": int(row[2]), "seed": sd, "arena": row[0], "party": true, "headless": false, "probe": true,
		"players": int(row[1]), "training": int(row[1]) > 2, "rounds_to_win": 2, "max_rounds": 1, "first_matches": false, "land_wait": true})
	while m._building or not is_instance_valid(m.court):
		await get_tree().physics_frame
	for overlay: CanvasLayer in m.find_children("*", "CanvasLayer", true, false):
		overlay.visible = false
	if not is_instance_valid(lens):
		lens = Camera3D.new()
		lens.near = 0.04
		lens.far = 60.0
		add_child(lens)
	lens.current = true
	DuelBot.drive(m.court, m.casters[0], int(row[2]), DuelMatch.round_seed(sd, 1))
	var broke := []
	m.court.knock.impact.connect(func(f: Fighter, what: Object, _J: float) -> void:
		if what is Breakable and what.broken and what.structure == null:
			broke.append([snappedf(m.clock, 0.01), f.slot, what.model]))
	m.court.knock.wall_slam.connect(func(_a: Vector3, _n: Vector3, v: float) -> void: broke.append([snappedf(m.clock, 0.01), -1, "wall %.1f" % v]))
	var n := -1
	var looking := {}     # bots that look at their thing right now (every look is counted, two at once too)
	var until := float(OS.get_environment("ORDAN_FILM_UNTIL")) if OS.has_environment("ORDAN_FILM_UNTIL") else 99.0
	while not m.phase in ["over", "match_over"] and m.clock < until:
		await Kit.steps(self, 1)
		for b in m.court.get_children():
			if not b is DuelBot or b._throws == null:
				continue
			var looks: bool = b._throws.state == Throws.LOOK
			if looks == looking.has(b):
				continue
			if not looks:
				looking.erase(b)
				continue
			looking[b] = true
			n += 1
			s = b._throws
			him = m.wizard(s.victim).f
			var e := _eye(m, b.wizard.f.torso.global_position, him.torso.global_position, s.goal.at)
			print("FILM look ", row[0], " seed ", sd, " throw ", n, " t ", snappedf(m.clock, 0.01), " by ", b.wizard.slot, " of ", him.slot, " into ", s.goal.kind, " ", s.goal.what.get("model") if is_instance_valid(s.goal.what) else "", " seen by ", e)
			if n == int(row[4]) or int(row[4]) == -2:
				_shot(e.at, b.wizard.f.torso.global_position.lerp(him.torso.global_position, 0.45), e.fov)
				_roll(true)
				print("FILM take ", row[0], " ", sd, " ", n)
				await _follow(m, row, broke)
				if int(row[4]) != -2:
					m.queue_free()
					await Kit.steps(self, 4)
					s = null
					return
	print("FILM end ", row[0], " seed ", sd, " at ", snappedf(m.clock, 0.1), " throws ", m.round_log.filter(func(e: Dictionary) -> bool: return e.what == "bot_throw").map(func(e: Dictionary) -> Array: return [e.step, e.slot, e.victim, e.kind]), " broke ", broke)
	m.queue_free()
	Engine.time_scale = 1.0
	await Kit.steps(self, 4)


## Draw, shot, grip, flight, crash, and him after it.
func _follow(m: DuelMatch, row: Array, broke: Array) -> void:
	var knock: Knockback = m.court.knock
	var was := broke.size()
	var hit := -1
	var let := -1
	for k in 1400:
		await Kit.steps(self, 1)
		if not is_instance_valid(him) or not is_instance_valid(him.torso) or m.phase == "match_over":
			break
		var held := knock.gripped(him)
		var me: Fighter = s.bot.wizard.f
		var at := him.torso.global_position
		if held and let < 0:
			let = 0
			print("FILM grip frame ", frame)
		if let == 0 and not held:
			let = k
			print("FILM goes frame ", frame, " to ", s.goal.kind)
		var aim := me.torso.global_position.lerp(at, 0.5)
		if let == 0:
			aim = at.lerp(s.goal.at, 0.3)
		elif let > 0:
			aim = at + him.torso.linear_velocity.slide(Vector3.UP).limit_length(9.0) * (0.2 if hit < 0 else 0.0)
			var off := (cam_at - at).slide(Vector3.UP)
			if off.length() > 2.9:
				var to := cam_at - off.normalized() * minf(off.length() - 2.9, 2.2 / 120.0)
				if _clear(m, to, at) and not _inside(m, to):
					cam_at = to
		cam_to = cam_to.lerp(aim + Vector3.UP * 0.05, 0.03 if let < 0 else (0.14 if hit < 0 and let > 0 else 0.05))
		if hit < 0 and let > 0 and broke.size() > was:
			hit = k
			print("FILM crash frame ", frame, " ", broke.slice(was))
		if hit > 0 and k - hit > float(row[5]) * 120.0 or (let < 0 and s.state == Throws.IDLE) or (let > 0 and hit < 0 and k - let > 260):
			break
	_roll(false)
	print("FILM done ", row[0], " ", row[3], " broke ", broke.slice(was), " alive ", is_instance_valid(him) and him.alive)
	cam_at = Vector3.ZERO


func _clear(m: DuelMatch, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD)
	return m.court.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _inside(m: DuelMatch, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = VoxelPart.LAYER_WORLD
	return not m.court.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() or Combat.current.fighters.any(func(f: Fighter) -> bool: return is_instance_valid(f) and is_instance_valid(f.torso) and f.torso.global_position.slide(Vector3.UP).distance_to(at.slide(Vector3.UP)) < 1.3)


func _eye(m: DuelMatch, a: Vector3, b: Vector3, goal: Vector3) -> Dictionary:
	var best := {"at": b + Vector3(0, 2, 3), "fov": 62.0, "score": -INF}
	var line := (goal - b).slide(Vector3.UP).normalized()
	var near := goal - line * 0.45
	var mid := (a + b + goal) / 3.0
	for i in 32:
		for far: float in [2.6, 3.2, 3.9, 4.6]:
			var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 32.0)
			var at := Vector3(mid.x, 1.5, mid.z) + way * far
			if _inside(m, at):
				continue
			var score := absf(line.cross(way).y) * 2.0 - absf(far - 3.2) * 0.35
			var wide := 0.0
			for p: Vector3 in [a, b, near]:
				score -= 0.0 if _clear(m, at, p + Vector3.UP * 0.1) else 2.5
				wide = maxf(wide, rad_to_deg((p - at).angle_to(mid + Vector3.UP * 0.2 - at)))
			score -= maxf(0.0, wide - 40.0) * 0.08
			for w: Wizard in m.court.wizards:      # (nobody else before the lens)
				if is_instance_valid(w) and is_instance_valid(w.f.torso) and w.f.torso.global_position.distance_to(at) < 1.8:
					score -= 1.5
			if score > best.score:
				best = {"at": at, "fov": clampf(wide * 1.35, 46.0, 62.0), "score": score}
	return best
