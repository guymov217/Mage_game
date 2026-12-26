extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire then Metal. A straight steel-cored flame heats the struck plate.
## The magnetic work starts on a surviving tile after ordinary armour wear.
const Joint := preload("res://scripts/duel/pairs/weld_joint.gd")
const Art := preload("res://scripts/duel/pairs/weld_art.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
var joints := []
var posts := []
var wave := {}
var ray := {}
var seams := []
var warm := {}
var _contact := {}
var _reply := {}
var _next := 0.0
var _scan := 0.0


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func busy() -> bool:
	return not joints.is_empty() or not posts.is_empty() or not wave.is_empty() or not seams.is_empty() or not warm.is_empty() or not _reply.is_empty()


func release_look() -> Dictionary:
	return {"chunks": [Art.SLATE, Art.STEEL], "sparks": [Art.ORANGE, Art.WHITE], "light": Art.ORANGE, "n": 17}


func bolt() -> void:
	var p := throw_body("fire", budget, _arrive, Art.ball, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
	cue("fire_wave", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		_burn(hit.fighter, hit.part, hit.at, hit.dir, {}, not p.has_meta(&"flux_lost"))
	else:
		_melt(hit.get("collider"), hit.at, hit.normal)


func _melt(body: Object, at: Vector3, normal: Vector3) -> void:
	var b := SolidPieces.breakable_of(body)
	if is_instance_valid(b) and not b.broken and is_instance_valid(Matter.current):
		Matter.current.contact_prop(b, at, "fire", null, float(cfg.heat))
	# Trails of the torch have a direction and cool at the older end.
	var a := at + normal * 0.035
	var along := UP.slide(normal)
	if along.length() < 0.24:
		along = flat_aim().cross(UP)
	var start := a - along.normalized() * 0.22
	if not seams.is_empty() and a.distance_to(seams.back().b) < 0.82 and a.distance_to(seams.back().b) > 0.03:
		start = seams.back().b
	seams.append({"a": start, "b": a, "born": age, "end": age + float(cfg.trail_s)})
	splash(a, normal, 8, 2.3, 0.046, [Art.RED, Art.WHITE, Art.ORANGE], 1.6)
	note("bead", a)


func burst() -> void:
	_send(float(cfg.burst_m), deg_to_rad(float(cfg.fan_deg)))


func nova() -> void:
	_send(float(cfg.nova_m), PI)


func _send(far: float, angle: float) -> void:
	var start := source.torso.global_position - UP * 0.13
	wave = {"at": start, "r": 0.0, "far": far, "angle": angle, "teeth": []}
	var n := 27 if angle == PI else 11
	for i in n:
		var d := flat_aim().rotated(UP, lerpf(-angle, angle, float(i) / (n if angle == PI else n - 1)))
		var q := PhysicsRayQueryParameters3D.create(start, start + d * far, MASK)
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		wave.teeth.append({"d": d, "gap": far if h.is_empty() else start.distance_to(h.position)})
	cue("wildfire_blast", start)


func _sweep(dt: float) -> void:
	var origin: Vector3 = wave.at
	var prev := float(wave.r)
	wave.r = prev + float(cfg.wave_mps) * dt
	for item: Array in near(origin, float(wave.r) + 0.25):
		var f: Fighter = item[0]
		if struck.has(f.get_instance_id()) or float(item[1]) < prev - 0.38:
			continue
		var p: VoxelPart = item[2]
		var d := origin.direction_to(p.global_position)
		if flat_aim().angle_to(d.slide(UP)) <= float(wave.angle):
			_burn(f, p, p.global_position, d)
	if float(wave.r) >= float(wave.far):
		wave.clear()


func beam() -> void:
	super()
	cue("charge_hum_rise", ev.tip)


func _torch(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty():
		return
	var hit: Dictionary = ray.hit
	if hit.get("fighter") != null:
		var id: int = hit.fighter.get_instance_id()
		if warm.has(id):
			warm[id].seen = age
	if age < _next:
		return
	_next = age + float(cfg.beam_step_s)
	if hit.get("fighter") != null:
		_burn(hit.fighter, hit.part, hit.at, ray.dir)
	elif hit.has("collider"):
		_melt(hit.collider, hit.at, hit.get("normal", -ray.dir))


func _post(a: Vector3, h: float, r: float) -> void:
	if not a.is_finite() or not sees(a + UP * 0.15, a + UP * h):
		return
	posts.append({"at": a, "h": h, "r": r, "spent": false, "dead": age + minf(spec.duration_s, float(cfg.gate_s))})
	lasting = true


func wall() -> void:
	for a: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		_post(a, float(cfg.gate_high_m), float(cfg.gate_m))
	if not posts.is_empty():
		cue("brand_rack", posts[posts.size() >> 1].at)


func raise() -> void:
	var spot := spot_ahead()
	_post(spot, float(cfg.post_high_m), float(cfg.post_m))
	if not posts.is_empty():
		cue("brand_clang", spot)


func _posts() -> void:
	if posts.is_empty() or age < _scan:
		return
	_scan = age + 0.06
	for post: Dictionary in posts.duplicate():
		if post.spent or age >= float(post.dead):
			post.spent = true
			posts.erase(post)
			continue
		if age < float(cfg.melt_s):
			continue
		var start: Vector3 = post.at + UP * float(post.h) * 0.53
		for item: Array in near(start, float(post.r)):
			var f: Fighter = item[0]
			if struck.has(f.get_instance_id()):
				continue
			var p: VoxelPart = item[2]
			var b: Vector3 = post.at + UP * clampf(p.global_position.y - float(post.at.y), 0.16, float(post.h))
			if sees(b, p.global_position):
				_burn(f, p, p.global_position, b.direction_to(p.global_position), {"at": b, "post": post})


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_catch)
	cue("brand_rack", ev.tip)


func _catch(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	_reply = {"slot": h.caster_id, "at": p.global_position}
	note("shed", p.global_position)
	splash(p.global_position, -h.velocity.normalized(), 12, 2.45, 0.052, [Art.WHITE, Art.RED], 1.6)


func _clamp() -> void:
	var reply := _reply
	_reply = {}
	if not is_instance_valid(source) or not source.alive:
		return
	var a: Vector3 = reply.at
	for f: Fighter in others():
		if not f is Creature and f.slot != reply.slot:
			continue
		var p := brushes(f, a, float(cfg.grab_m)) if f is Creature else Lips.hand(f, a)
		if p == null or p.global_position.distance_to(a) > float(cfg.grab_m) or not sees(a, p.global_position):
			continue
		var sleeve := Lips.hand(source, p.global_position)
		if sleeve == null:
			return
		var anchor := {"at": sleeve.global_position, "sleeve": sleeve}
		var own := Joint.worn(source, sleeve.global_position, 0.54)
		if not own.is_empty():
			anchor = {"at": Joint.point(own), "tile": own}
		_burn(f, p, p.global_position, a.direction_to(p.global_position), anchor)
		return


func _burn(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, anchor := {}, magnetic := true) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	var id := f.get_instance_id()
	var first := not struck.has(id)
	if not first and spec.form != "beam":
		return
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, way, at, "fire"):
		return
	var k := float(cfg.beam_k) if spec.form == "beam" else float(cfg.entry_k)
	var h := blow(f, p, at, way, budget * k, "fire", "burn", float(cfg.heat) * (1.0 if first else 0.19))
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	# The magnetic pull owns the motion of armoured targets. An ordinary
	# fire shove can knock them down before the hot tile even catches.
	# Keep the real hit and recheck the surviving plate after armour wear.
	var plated := magnetic and not Joint.worn(f, h.point, float(cfg.plate_m) * f.S).is_empty()
	if plated:
		h.set_meta(&"knock_push", Knockback.school_k("fire") * float(cfg.plate_push_k))
	if not first:
		return
	eats(h, float(cfg.pit_m))
	var planar := way.slide(UP).normalized()
	var recoil := float(cfg.recoil_mps) * sqrt(clampf(spec.power, 0.61, 1.14))
	if plated:
		recoil *= float(cfg.plate_push_k)
	pay_off(f, (flat_aim() if planar.is_zero_approx() else planar) + UP * 0.12, recoil,
		{"kind": "smoulder", "burn_s": 0.49, "linger_s": 0.81}, "fire")
	note("entry", p)
	cue("fire_in", at)
	splash(at, -way, 10, 2.35, 0.044, [Art.STEEL, Art.ORANGE, Art.WHITE], 1.4)
	if not magnetic or f is Creature:
		note("plain", p)
		return
	h.set_meta(&"weld", cast_id)
	_contact[id] = {"anchor": anchor, "at": h.point}


func _landed(h: HitEvent, f: Fighter, _p: VoxelPart, result: Dictionary) -> void:
	if retired or int(h.get_meta(&"weld", -1)) != cast_id or not home.can_hit(f):
		return
	var id := f.get_instance_id()
	if not _contact.has(id):
		return
	var site: Dictionary = _contact[id]
	_contact.erase(id)
	if result.has("clot") or result.get("blocked", false):
		return
	var tile := Joint.worn(f, h.point, float(cfg.plate_m) * f.S)
	if tile.is_empty():
		note("plain", h.point)
		return
	var wait := float(cfg.beam_heat_s) if spec.form == "beam" else float(cfg.latch_s)
	warm[id] = {"f": f, "tile": tile, "anchor": site.anchor, "at": h.point, "seen": age, "ready": age + wait}
	note("cherry", h.point)


func sear(j: Dictionary) -> void:
	var p: VoxelPart = j.tile.p
	var way: Vector3 = (j.at as Vector3).direction_to(p.global_position)
	var h := blow(j.f, p, j.at, way, budget * float(cfg.tick_k), "fire", "burn", float(cfg.heat) * 0.26)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"weld_tick", true)
	j.hits += 1
	note("seared", j.hits)
	cue("brand_sizzle", j.at)


func flash(a: Vector3, b: Vector3) -> void:
	# The live joint draws the seam between the moving parts. Only
	# the spray flies free when a plate tears away.
	splash(a.lerp(b, 0.18), UP, 19, 3.12, 0.052, [Art.ORANGE, Art.WHITE], 1.9, 0.92)


func _open(j: Dictionary, why: String) -> void:
	joints.erase(j)
	note(why, j.at)
	if why == "quenched":
		cue("steam_hiss", j.at)
		splash(j.at, UP, 18, 1.86, 0.079, [Art.VAPOUR, Art.WHITE], 0.52)
	elif why == "torn":
		cue("brand_clang", j.at)
		splash(j.at, UP, 9, 2.56, 0.054, [Art.SLATE, Art.STEEL])


func work(dt: float) -> void:
	if retired:
		return
	seams = seams.filter(func(s): return age < float(s.end))
	if not _reply.is_empty():
		_clamp()
	if not wave.is_empty():
		_sweep(dt)
	if held >= 0.0:
		_torch(dt)
	_posts()
	var f := sprung(true)
	if f != null:
		var foot: Vector3 = trap.at + UP * 0.11
		var p := leg(f)
		if is_instance_valid(p) and sees(foot, p.global_position):
			_burn(f, p, p.global_position, (flat_aim() + UP * 0.37).normalized(), {"at": foot, "rune": true})
		trap.clear()
	for id: int in warm.keys():
		var a: Dictionary = warm[id]
		if not is_instance_valid(a.f) or not home.can_hit(a.f) or not Joint.intact(a.tile) or (spec.form == "beam" and (held < 0.0 or age > float(a.seen) + float(cfg.beam_fade_s))):
			warm.erase(id)
		elif age >= float(a.ready):
			warm.erase(id)
			Joint.take(self, a.f, a.tile, a.anchor)
	for j: Dictionary in joints.duplicate():
		var why := Joint.step(self, j, dt)
		if why != "":
			_open(j, why)


func water(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and not p.has_meta(&"doused"):
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad)) * 0.58
			p.set_meta(&"doused", true)
			p.set_meta(&"flux_lost", true)
			note("deflected", p.pos)
			cue("steam_hiss", p.pos)
	_cancel(at, r, "quenched")
	for post: Dictionary in posts:
		var nearest := Geometry3D.get_closest_point_to_segment(at, post.at, post.at + UP * float(post.h))
		if at.distance_to(nearest) <= r:
			post.spent = true
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r) + r):
		trap.clear()
		note("quenched", at)
	seams = seams.filter(func(s): return at.distance_to(s.b) > r)


func spark(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.set_meta(&"flux_lost", true)
			note("scrambled", p.pos)
	_cancel(at, r, "scrambled")


func _cancel(at: Vector3, r: float, why: String) -> void:
	for workpiece: Dictionary in [_contact, warm]:
		for id: int in workpiece.keys():
			if at.distance_to(workpiece[id].at) <= r:
				workpiece.erase(id)
				note(why, at)
	for j: Dictionary in joints.duplicate():
		var nearest: Vector3 = j.at if j.at.is_equal_approx(j.to) else Geometry3D.get_closest_point_to_segment(at, j.at, j.to)
		if at.distance_to(nearest) <= r:
			_open(j, why)


func iron_sites(list: Array, _ignore: Fighter) -> void:
	for post: Dictionary in posts:
		if not post.spent:
			list.append({"at": post.at + UP * float(post.h) * 0.53, "post": post, "host": self})


func live_wicks() -> Array:
	var list := []
	for post: Dictionary in posts:
		if not post.spent:
			list.append(post.at + UP * float(post.h) * 0.53)
	return list


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for post: Dictionary in posts:
		if not post.spent and near_flat(post.at, at, float(post.r)):
			return post.at
	return Vector3.INF


func retire() -> void:
	super()
	warm.clear()
	_contact.clear()
	_reply.clear()
	joints.clear()
	for post: Dictionary in posts:
		post.spent = true
	posts.clear()
	seams.clear()
	wave.clear()
	coat = 0.0
	held = -1.0
	ray.clear()


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
