extends "res://tests/film_furniture.gd"
## Bots throw each other (scripts/duel/bot/bot_throw.gd), filmed as it really happens: seeded fights between bots alone, nobody
## placed, nothing helped. Not a suite.
##   -- --probe film_bots film       ORDAN_FILM_BOTS=<JSON rows>   row: map, seats, rank, seed, whose throw (-1: nobody's, it only tells
##                                   what there is; -2: the first with nobody else near its line, two such takes at most), the clock (s) from which it is drawn, seconds kept after the crash
##                                   ORDAN_FILM_UNTIL: no fight is followed longer than this (s of its clock)
## First look for throws with -1, then draw one: a process of its own for each fight, the same size of window and the same
## --write-movie both times (headless, or in another window, the same seed is another fight).
## Thrower and man from the side; once he hangs, a cut to the side of the line on which he is going to fly; after the crash the lens
## comes nearer, and looks from elsewhere when something stands before him.
const Throws := preload("res://scripts/duel/bot/bot_throw.gd")
var s: RefCounted = null       # whose throw is being looked at
var him: Fighter = null
var clean := 0                 # takes of such a throw, with a crash at the end


func _film() -> void:
	quick = 9.0
	for row: Array in JSON.parse_string(OS.get_environment("ORDAN_FILM_BOTS")):
		if int(row[4]) != -2 or clean < 2:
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
	var looking := {}
	var hangs := {}
	var until := float(OS.get_environment("ORDAN_FILM_UNTIL")) if OS.has_environment("ORDAN_FILM_UNTIL") else 99.0
	while not m.phase in ["over", "match_over"] and m.clock < until:
		await Kit.steps(self, 1)
		for w: Wizard in m.court.wizards:
			var held: bool = is_instance_valid(w) and m.court.knock.gripped(w.f)
			if held != hangs.get(w.f.slot, false):
				hangs[w.f.slot] = held
				print("FILM ", "grip" if held else "goes", " ", row[0], " seed ", sd, " t ", snappedf(m.clock, 0.01), " man ", w.f.slot)
		for b in m.court.get_children():
			if not b is DuelBot or b._throws == null:
				continue
			if (b._throws.state == Throws.LOOK) != looking.has(b):
				if looking.has(b):
					looking.erase(b)
				else:
					looking[b] = true
					print("FILM look ", row[0], " seed ", sd, " t ", snappedf(m.clock, 0.01), " by ", b.wizard.slot, " of ", b._throws.victim, " into ", b._throws.goal.kind, " ",
						b._throws.goal.what.get("model") if is_instance_valid(b._throws.goal.what) else "")
			if b.wizard.slot == int(row[4]) and m.clock >= float(row[5]) and b._throws.state != Throws.IDLE or int(row[4]) == -2 and m.clock >= float(row[5]) and b._throws.state == Throws.LOOK and _free(m, b):
				s = b._throws
				him = m.wizard(s.victim).f
				_roll(true)
				await _follow(m, row, broke)
				m.queue_free()
				await Kit.steps(self, 4)
				s = null
				return
	print("FILM end ", row[0], " seed ", sd, " at ", snappedf(m.clock, 0.1), " throws ", m.round_log.filter(func(e: Dictionary) -> bool: return e.what == "bot_throw").map(func(e: Dictionary) -> Array: return [e.step, e.slot, e.victim, e.kind]), " broke ", broke)
	m.queue_free()
	Engine.time_scale = 1.0
	await Kit.steps(self, 4)


## Nobody but the two near the way from him who throws to his man, and from there to the thing.
func _free(m: DuelMatch, b: DuelBot) -> bool:
	var man: Fighter = m.wizard(b._throws.victim).f
	var at := [b.wizard.f.torso.global_position, man.torso.global_position, b._throws.goal.at]
	return is_instance_valid(b._throws.goal.what) and Combat.current.fighters.all(func(f: Fighter) -> bool:
		if not is_instance_valid(f) or not is_instance_valid(f.torso) or f == man or f == b.wizard.f:
			return true
		var p := f.torso.global_position
		return range(2).all(func(i: int) -> bool: return Geometry3D.get_closest_point_to_segment(p, at[i], at[i + 1]).distance_to(p) > 1.5))


func _from(m: DuelMatch, points: Array, line: Vector3, near: float, whom: Array) -> void:
	var mid := Vector3.ZERO
	for p: Vector3 in points:
		mid += p / points.size()
	var e := _eye(m, points, line, near, whom)
	_shot(e.at, mid, e.fov)


## Draw, shot, grip, flight, crash, and him after it.
func _follow(m: DuelMatch, row: Array, broke: Array) -> void:
	var knock: Knockback = m.court.knock
	var me: Fighter = s.bot.wizard.f
	var goal: Vector3 = s.goal.at
	var was := broke.size()
	var hit := -1
	var let := -1
	var hid := 0
	var cut := false
	var moved := false
	_from(m, [me.torso.global_position, him.torso.global_position], him.torso.global_position - me.torso.global_position, 3.0, [me, him])
	for k in 1400:
		await Kit.steps(self, 1)
		if not is_instance_valid(him) or not is_instance_valid(him.torso) or m.phase == "match_over":
			break
		var held := knock.gripped(him)
		var at := him.torso.global_position
		if s.state != Throws.IDLE and let < 0:
			goal = s.goal.at
		if held and let < 0:
			let = 0
			print("FILM grip frame ", frame, " t ", snappedf(m.clock, 0.01))
		# (The bot chooses its thing anew once he hangs: no cut before that.)
		if let == 0 and not cut and (not held or s.state == Throws.TURN and not s.log_.is_empty() and s.log_.back().kind != ""):
			cut = true
			if int(row[4]) == -2 and not _free(m, s.bot):
				print("FILM somebody came into the line")
				break
			_from(m, [at, at.lerp(goal, 0.5), goal - (goal - at).slide(Vector3.UP).normalized() * 0.4], goal - at, 3.7, [him])
			print("FILM cut frame ", frame, " goal ", goal)
		if let == 0 and not held:
			let = k
			print("FILM goes frame ", frame, " to ", s.goal.get("kind"))
		var aim := me.torso.global_position.lerp(at, 0.5)
		if let == 0:
			aim = at.lerp(goal, 0.35)
		if let == 0 and not cut:
			aim = me.torso.global_position.lerp(at, 0.6)
		elif let > 0:
			aim = at + him.torso.linear_velocity.slide(Vector3.UP).limit_length(9.0) * (0.15 if hit < 0 else 0.0)
			var off := (cam_at - at).slide(Vector3.UP)
			if hit > 0 and off.length() > 2.9:
				var to := cam_at - off.normalized() * minf(off.length() - 2.9, 1.2 / 120.0)
				if not _inside(m, to, []):
					cam_at = to
			hid = 0 if _sees(m, cam_at, at, [him]) else hid + 1
			if hid > 40 and hit > 0 and k - hit > 50 and not moved:
				moved = true
				_from(m, [at, at + Vector3.UP * 0.3], cam_at - at, 2.7, [him])
				print("FILM other side, frame ", frame)
		cam_to = cam_to.lerp(aim + Vector3.UP * 0.05, 0.03 if let < 0 else (0.14 if hit < 0 and let > 0 else 0.05))
		if hit < 0 and let > 0 and broke.size() > was:
			hit = k
			clean += 1 if int(row[4]) == -2 else 0
			print("FILM crash frame ", frame, " ", broke.slice(was))
		if hit > 0 and k - hit > float(row[6]) * 120.0 or (let < 0 and s.state == Throws.IDLE) or (let > 0 and hit < 0 and k - let > 260):
			break
	_roll(false)
	print("FILM done ", row[0], " ", row[3], " broke ", broke.slice(was), " alive ", is_instance_valid(him) and him.alive)
	cam_at = Vector3.ZERO


## Nothing between: no wall, no wreck, nobody but those the picture is of.
func _sees(m: DuelMatch, from: Vector3, to: Vector3, whom: Array) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var mine: Array[RID] = []
	for f: Fighter in whom:
		for p: Variant in f.parts:
			if is_instance_valid(p):
				mine.append(p.get_rid())
	q.exclude = mine
	return m.court.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _inside(m: DuelMatch, at: Vector3, whom: Array) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	q.shape = ball
	q.transform.origin = at
	return not m.court.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() or Combat.current.fighters.any(func(f: Fighter) -> bool:
		return is_instance_valid(f) and is_instance_valid(f.torso) and f.torso.global_position.slide(Vector3.UP).distance_to(at.slide(Vector3.UP)) < (1.4 if f in whom else 1.9))


## From where all of `points` are seen best, from the side of `line`, about `near` m away.
func _eye(m: DuelMatch, points: Array, line: Vector3, near: float, whom: Array) -> Dictionary:
	line = line.slide(Vector3.UP).normalized()
	var mid := Vector3.ZERO
	for p: Vector3 in points:
		mid += p / points.size()
	var best := {"at": mid + Vector3(0, 1.5, 3), "fov": 62.0, "score": -INF}
	for i in 32:
		for far: float in [near - 0.5, near, near + 0.7, near + 1.5]:
			for high: float in [1.35, 1.9]:
				var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 32.0)
				var at := Vector3(mid.x, high, mid.z) + way * far
				if _inside(m, at, whom):
					continue
				var score := absf(line.cross(way).y) * 2.0 - absf(far - near) * 0.35 - (0.25 if high > 1.5 else 0.0)
				var wide := 0.0
				for p: Vector3 in points:
					for up: float in [-0.25, 0.1, 0.4]:
						score -= 0.0 if _sees(m, at, p + Vector3.UP * up, whom) else 0.9
					wide = maxf(wide, rad_to_deg((p - at).angle_to(mid + Vector3.UP * 0.2 - at)))
				score -= maxf(0.0, wide - 40.0) * 0.08
				if score > best.score:
					best = {"at": at, "fov": clampf(wide * 1.5, 44.0, 62.0), "score": score}
	return best
