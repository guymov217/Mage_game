extends "res://scripts/duel/pairs/pair_forms.gd"
## Shadow then Water. One light contact, then a small cloud that follows
## the head. The rain does not pool, blind or hold a passing body.
const Art := preload("res://scripts/duel/pairs/drizzle_art.gd")
const Rain := preload("res://scripts/duel/pairs/drizzle_rain.gd")
var look := {"bright": false, "haze": false}
var showers := []
var posts := []
var squalls := []
var jet := {}
var renew := {}
var _check := 0.0
var _sample := 0.0


func release_look() -> Dictionary:
	return {"chunks": Art.DARK, "sparks": [], "light": Color.BLACK, "n": 11}


func busy() -> bool:
	return not showers.is_empty() or not posts.is_empty() or not squalls.is_empty()


func bolt() -> void:
	var p := throw_body("shadow", budget, _meet, Art.wisp.bind(look), ev.tip, ev.aim_dir, by_size("speed_mps"))
	if p != null:
		p.can_sever = false
		p.hits = p.bounces + 1 # The sweep reports the contact. _tap pays for it once.
		cue("rain_blown", ev.tip)


func _meet(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null:
		_tap(f, hit.part, hit.at, hit.dir, _duration())
	else:
		splash(hit.at, hit.normal, 10, 1.82, 0.06, Art.DARK)
		note("wall_hit", hit.at)


func _duration() -> float:
	# Bolt and Burst have no duration of their own.
	var secs := spec.duration_s if spec.form in ["nova", "beam"] else float(cfg.cloud_s)
	return secs * Tuning.f("combo.payload_share")


func _tap(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, seconds: float) -> void:
	if not home.can_hit(f) or f == source or DuelDodge.passing(f) or struck.has(f.get_instance_id()):
		return
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	var dir := way.normalized() if not way.is_zero_approx() else flat_aim()
	if spec.form in ["bolt", "beam", "burst"] and warded(f, dir, at, "shadow"):
		return
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k), "shadow")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	var power := clampf(sqrt(spec.power), 0.65, 1.0)
	eats(h, float(cfg.groove_m) * power)
	var flat := dir.slide(UP)
	var dv := float(cfg.wall_push_mps if spec.form == "wall" else cfg.recoil_mps) * power / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat.normalized() if not flat.is_zero_approx() else flat_aim(), dv, Art.sheen(), "shadow")
	note("tap", at)
	if seconds > 0.0:
		_follow(f, seconds)


func _follow(f: Fighter, seconds: float) -> void:
	var head := Rain.crown(f)
	if Rain.covered(self, head):
		note("roof", head)
		return
	var at := head + UP * float(cfg.follow_m)
	showers.append({"f": f, "at": at, "head": head, "born": age, "ends": age + seconds})
	Rain.soak(self, f)
	cue("rain_fall", at)
	note("cloud", at)


func burst() -> void:
	# A single puff where the hand points, just ahead of the caster.
	var at := ev.tip + ev.aim_dir * minf(1.28, spec.radius_m * 0.6)
	if sees(ev.tip, at):
		_sweep(at, maxf(spec.radius_m, float(cfg.burst_m) - 1.1), false)


func nova() -> void:
	_sweep(source.torso.global_position, maxf(float(cfg.nova_m), spec.radius_m), true)


func _sweep(at: Vector3, r: float, all_round: bool) -> void:
	squalls.append({"at": at, "r": r, "born": age, "kind": "ring" if all_round else "puff", "dir": flat_aim()})
	cue("rain_blown", at)
	for target: Array in near(at, r):
		var f: Fighter = target[0]
		var p: VoxelPart = target[2]
		var to := skin_at(f, at)
		if not all_round and (to - ev.tip).dot(ev.aim_dir) < 0.0:
			continue
		if sees(at, to):
			_tap(f, p, to, to - at + UP * 0.15, _duration())


func wall() -> void:
	var mid := spot_ahead()
	if mid.is_finite():
		for at: Vector3 in row(int(cfg.wall_n), spec.radius_m):
			if sees(mid + UP * 0.14, at + UP * 0.14):
				_post(at, float(cfg.wall_m))
		if not posts.is_empty():
			cue("rain_fall", mid)


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		_post(base, float(cfg.rise_m))
		if not posts.is_empty():
			cue("rain_fall", base)


func _post(base: Vector3, r: float) -> void:
	if Rain.covered(self, base + UP * 0.12):
		return
	lasting = true
	posts.append({"at": base + UP * float(cfg.height_m), "base": base, "r": r, "born": age})
	note("bank", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, spec.radius_m)
		cue("rune_carve", base)


func imbue() -> void:
	_follow(source, spec.duration_s)
	if not showers.is_empty():
		set_coat(_shed)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	# Rain sheds the spark, not the incoming physical blow.
	splash(p.global_position, -h.velocity.normalized(), 9, 1.72, 0.05, Art.WATER)
	Rain.soak(self, source)
	note("shed", p)


func _under_bank() -> void:
	for f: Fighter in others() + [source]:
		if not home.can_hit(f) or DuelDodge.passing(f):
			continue
		var head := Rain.crown(f)
		for post: Dictionary in posts:
			var r := float(post.r)
			if flat_gap(f, post.base) > r or head.y < post.base.y or head.y > post.at.y + 0.32:
				continue
			if not sees(post.at, head) or Rain.covered(self, head):
				continue
			if f != source and not struck.has(f.get_instance_id()):
				var at := skin_at(f, post.at)
				var p := brushes(f, at, 0.42) if f is Creature else f.torso
				if p != null and sees(post.at, at):
					_tap(f, p, at, flat_aim() - UP * 0.55, float(cfg.trail_s) if spec.form == "wall" else 0.0)
			# Standing in the rain can protect the caster too.
			Rain.soak(self, f)
			break


func work(dt: float) -> void:
	if retired:
		return
	squalls = squalls.filter(func(q): return age - float(q.born) < float(cfg.flake_s))
	jet = stream(dt)
	if not jet.is_empty() and age >= _sample:
		_sample = age + float(cfg.beam_tick_s)
		var f: Fighter = jet.hit.get("fighter")
		if f != null:
			_tap(f, jet.hit.part, jet.to, jet.dir, _duration())
	var foot := sprung()
	if foot != null:
		var spot: Vector3 = trap.at + UP * 0.13
		var to := skin_at(foot, spot)
		if sees(spot, to):
			trap.clear()
			var p := brushes(foot, to, 0.44) if foot is Creature else foot.torso
			_tap(foot, p, to, to - spot, _duration())
	if not posts.is_empty() and age >= spec.duration_s:
		posts.clear()
	var check := age >= _check
	if check:
		_check = age + float(cfg.check_s)
		if not posts.is_empty():
			_under_bank()
	for q: Dictionary in showers.duplicate():
		if not is_instance_valid(q.f) or not home.can_hit(q.f) or age >= float(q.ends):
			_drop(q)
			continue
		q.head = Rain.crown(q.f)
		q.at = q.head + UP * float(cfg.follow_m)
		if check:
			if Rain.covered(self, q.head):
				note("roof", q.head)
				_break_cloud(q, "roof")
			else:
				Rain.soak(self, q.f)


func _drop(q: Dictionary) -> void:
	if q.has("f"):
		if is_instance_valid(q.f) and q.f == source:
			coat = 0.0
		showers.erase(q)
	else:
		posts.erase(q)


func _break_cloud(q: Dictionary, why: String) -> void:
	_drop(q)
	squalls.append({"at": q.at, "r": 0.57, "born": age, "dir": flat_aim(), "kind": why})
	if why != "roof":
		note(why, q.at)


func _scatter(at: Vector3, r: float, why: String) -> void:
	if retired:
		return
	var popped := false
	for q: Dictionary in showers + posts:
		var base: Vector3 = q.head if q.has("f") else q.base
		var near_cloud := Geometry3D.get_closest_point_to_segment(at, base, q.at)
		if near_cloud.distance_to(at) <= r + 0.16 and sees(at, near_cloud):
			_break_cloud(q, why)
			popped = true
	if popped:
		cue("ice_grow" if why == "snow" else "rain_blown", at)


func gust(at: Vector3, r: float) -> void:
	_scatter(at, r, "blown")


func cold(at: Vector3, r: float) -> void:
	_scatter(at, r, "snow")


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if retired or school != "light" or look.bright:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r and sees(at, p.pos):
			var side := -1.0 if from.is_finite() and p.vel.cross(at - from).y < 0.0 else 1.0
			p.vel = p.vel.rotated(UP, side * float(cfg.bend_rad)) * float(cfg.bend_k)
			look.bright = true
			note("turned", p.pos)
			cue("prism_split", p.pos)


func hazard(at: Vector3) -> Vector3:
	for post: Dictionary in posts:
		if absf(at.y - post.base.y) < float(cfg.height_m) and near_flat(post.base, at, float(post.r)):
			return post.base
	return Vector3.INF


func retire() -> void:
	super()
	coat = 0.0
	held = -1.0
	trap.clear()
	jet.clear()
	posts.clear()
	showers.clear()
	squalls.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	if not thrown.is_empty():
		var camera := get_viewport().get_camera_3d()
		if is_instance_valid(camera):
			var p: SolidPieces.Piece = thrown.front()
			look.haze = p.pos.distance_to(camera.global_position) <= float(cfg.haze_m)
	Art.paint(self, out)
