extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared body for Psychic first. It costs one brow impact per viewer.
## A sustained Beam reports continued eye contact to the payload only.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Lens := preload("res://scripts/duel/pairs/psychic_lens.gd")
var gaze: Dictionary
var jet := {}
var pane := {}
var tower := Vector3.INF
var gleams := []
var _answer := {}
var _turned := {}
var _broken := false


func start() -> void:
	gaze = Tuning.value("psychic.gaze")
	super()


func core() -> Color:
	return Lens.PEARL


func gazed(_f: Fighter, _brow: VoxelPart, _at: Vector3, _first: bool) -> void:
	pass


func busy() -> bool:
	return not pane.is_empty() or tower.is_finite() or not gleams.is_empty() or not _answer.is_empty()


func release_look() -> Dictionary:
	return {"chunks": [Lens.INK, core()], "sparks": [Lens.ROSE, Lens.PEARL], "light": Lens.ROSE, "n": 12}


func lens_speed() -> float:
	return float(gaze.speed_mps[clampi(spec.size_class, 0, 2)])


func flight(t: float, speed: float) -> Array:
	return Lens.flight(t, speed, core())


func bolt() -> void:
	var p := throw_body("psychic", budget, _meet, flight, ev.tip, ev.aim_dir, lens_speed())
	if p != null:
		p.hits = p.bounces + 1  # the lens itself cannot injure the body it passes through
		p.can_sever = false
	cue("snow_glint", ev.tip)


func _meet(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	var f: Fighter = hit.get("fighter")
	if not is_instance_valid(f) and p.caster==source and not p.has_meta(&"catcher_hold") and not p.has_meta(&"unfocused") and not hit.get("ward",false):
		var other := Tunnel.through(self,ev.tip,hit.dir,at)
		if is_instance_valid(other):
			_strike_eye(other)
			return
	if not is_instance_valid(f) or p.has_meta(&"unfocused"):
		splash(at, -hit.dir, 9, 1.9, 0.047, [Lens.ROSE, core()])
		return
	if f == source or not home.can_hit(f) or not facing(f) or (not f is Creature and friend(f)):
		note("passed", at)
		_through(p, f, at, hit.dir)
		return
	_strike_eye(f)


## Continue the same ripple through the averted body only. Sweep to its
## far edge so the skipped distance cannot carry a hit through cover.
func _through(p: SolidPieces.Piece, f: Fighter, at: Vector3, axis: Vector3) -> void:
	var id := f.get_instance_id()
	if _turned.has(id) or axis.is_zero_approx():
		return
	_turned[id] = true
	var dist := 0.0
	var skip: Array[RID] = []
	for limb: VoxelPart in f.parts:
		if not is_instance_valid(limb) or limb.severed or limb.missing:
			continue
		skip.append(limb.get_rid())
		var extent := (limb.global_basis.inverse() * axis).abs().dot(limb.half_ext)
		dist = maxf(dist, axis.dot(limb.global_position - at) + extent)
	var to := at + axis * (dist + p.radius + 0.03)
	var q := PhysicsRayQueryParameters3D.create(at, to, MASK | VoxelPart.LAYER_BODY, skip)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	p.state = SolidPieces.FLY
	p.pos = to
	p.vel = axis * lens_speed()
	p.hits = p.bounces + 1
	p.outcome = ""


func burst() -> void:
	var half := deg_to_rad(float(gaze.burst_half_deg))
	_sweep(feet_point(), float(gaze.burst_m), half)


func nova() -> void:
	_sweep(feet_point(), spec.radius_m, PI)


func _sweep(at: Vector3, radius: float, half: float) -> void:
	var mid := at + UP * 0.96
	gleams.append({"at": mid, "born": age, "r": radius, "half": half, "axis": flat_aim()})
	for q: Array in Tunnel.neighbours(self,mid,radius,near(mid, radius)):
		var f: Fighter = q[0]
		var dir := (skin_at(f, mid) - mid).slide(UP)
		if half == PI or dir.angle_to(flat_aim()) <= half:
			_strike_eye(f)


func wall() -> void:
	var spot := spot_ahead()
	if not spot.is_finite():
		return
	lasting = true
	pane = {"at": spot + UP * float(gaze.wall_h), "side": flat_aim().cross(UP), "r": spec.radius_m * float(gaze.wall_k)}
	cue("rune_carve", spot)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		lasting = true
		tower = at + UP * float(gaze.pipe_h)
		cue("orb_seat", tower)


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p):
		return
	coat = 0.0
	splash(p.global_position, -h.velocity.normalized(), 11, 2.0, 0.044, [Lens.ROSE, core()])
	note("shed")
	if h.school != "light":
		_answer = coat_hit(h, p.global_position)  # resolve after HitQueue.drain has finished


func _grabber() -> Fighter:
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and (source.grabbed_by == w or source.grabbed_by == w.f):
			return w.f
	for g: Node in get_tree().get_nodes_in_group(&"pair_grips"):
		if g is Grip and not g.done and g.f == source and is_instance_valid(g.pair):
			return g.pair.source
	return null


const Tunnel := preload("res://scripts/duel/pairs/gaze_lane.gd")


func facing(f: Fighter) -> bool:
	if is_instance_valid(f) and Tunnel.open_for(self,f):
		return true
	if is_instance_valid(f) and f.has_meta(&"held_gaze") and f.get_meta(&"held_gaze").allows(f, source):
		return true
	return Sight.sees(self, f, Sight.point(source))


func _strike_eye(f: Fighter) -> bool:
	if _broken or f == source or not home.can_hit(f) or (not f is Creature and friend(f)) or not facing(f):
		return false
	var part := Sight.brow(f)
	var at := Sight.point(f)
	if not is_instance_valid(part) or not at.is_finite():
		return false
	var d := Sight.point(source).direction_to(at)
	if d.is_zero_approx() or warded(f, d, at, "psychic"):
		return false
	if struck.has(f.get_instance_id()):
		if spec.form == "beam":
			gazed(f, part, at, false)
		return false
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(gaze.hit_k))
	var h := blow(f, part, at, d, j, "psychic")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"mind_cast", cast_id)
	eats(h, float(gaze.brow_m) * clampf(sqrt(spec.power), 0.65, 1.0))
	var speed := float(gaze.wall_push_mps if spec.form == "wall" else gaze.recoil_mps) * clampf(sqrt(spec.power), 0.76, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	var flat := d.slide(UP).normalized()
	pay_off(f, flat_aim() if flat.is_zero_approx() else flat, speed, {"kind": "plaster", "colors": [Lens.ROSE, core()], "size": 0.039,
		"fill": float(gaze.pay_k), "climb_s": 0.10, "burn_s": 0.14, "linger_s": 0.33, "top": 1.0}, "psychic")
	note("brow", part)
	cue("snow_glint", at)
	gazed(f, part, at, true)
	return true


func _looks_through(f: Fighter) -> bool:
	var eye := Sight.point(f)
	if not eye.is_finite() or not Sight.point(source).is_finite():
		return false
	var at: Vector3 = pane.at
	var delta: Vector3 = pane.side * float(pane.r)
	var point := Geometry3D.get_closest_points_between_segments(eye, Sight.point(source), at - delta, at + delta)
	return point[0].distance_to(point[1]) <= float(gaze.wall_m) and (sees(point[1], eye) or Tunnel.open_for(self,f))


func work(dt: float) -> void:
	if retired:
		return
	gleams = gleams.filter(func(s): return age - float(s.born) < float(gaze.ease_s))
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if coat > 0.0:
		var holding := _grabber()
		if is_instance_valid(holding) and _strike_eye(holding):
			coat = 0.0
			note("shed", holding)
	if not _answer.is_empty():
		for f: Fighter in others():
			if coat_from(f, _answer) and flat_gap(f, feet_point()) <= float(gaze.coat_m):
				_strike_eye(f)
				break
		_answer.clear()
	if spec.form == "beam":
		jet = stream(dt)
		var f: Fighter = jet.get("hit", {}).get("fighter")
		if not jet.is_empty() and not is_instance_valid(f):
			f = Tunnel.through(self,jet.from,jet.dir,jet.to)
		if is_instance_valid(f):
			_strike_eye(f)
	if age > spec.duration_s and not pane.is_empty():
		pane.clear()
	if not pane.is_empty():
		for f: Fighter in others():
			if not struck.has(f.get_instance_id()) and _looks_through(f):
				_strike_eye(f)
	if not trap.is_empty() and age >= float(trap.arm):
		for f: Fighter in others():
			if not f.in_air() and flat_gap(f, trap.at) <= float(trap.r) and (sees(trap.at + UP * 0.12, Sight.point(f)) or Tunnel.open_for(self,f)) and _strike_eye(f):
				note("sprung", f)
				trap.clear()
				break
	if tower.is_finite() and age >= float(gaze.pipe_s):
		var floor_at := tower - UP * float(gaze.pipe_h)
		for f: Fighter in others():
			if flat_gap(f, floor_at) <= float(gaze.pipe_m) and (sees(tower, Sight.point(f)) or Tunnel.open_for(self,f)):
				_strike_eye(f)
		if age > float(gaze.pipe_s) + float(gaze.pipe_life_s):
			tower = Vector3.INF



func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	if skin != null:
		if skin == source or struck.has(skin.get_instance_id()):
			felt("light", b, float(Tuning.value("lab.pairs").touch_m), 0.0, a)
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"unfocused"):
			continue
		var at := Geometry3D.get_closest_point_to_segment(p.pos, a, b)
		if at.distance_to(p.pos) <= p.radius + width:
			felt("light", at, p.radius + width, 0.0, a)
			return
	if not jet.is_empty():
		var contact := Geometry3D.get_closest_points_between_segments(a, b, jet.from, jet.to)
		if contact[0].distance_to(contact[1]) <= width:
			felt("light", contact[1], width, 0.0, a)
	if not pane.is_empty():
		var edge: Vector3 = pane.side * float(pane.r)
		var cross := Geometry3D.get_closest_points_between_segments(a, b, pane.at - edge, pane.at + edge)
		if cross[0].distance_to(cross[1]) <= float(gaze.wall_m):
			felt("light", cross[0], float(gaze.wall_m), 0.0, a)
		return
	var focus: Vector3 = tower if trap.is_empty() else trap.at + UP * 0.065
	if focus.is_finite():
		var foot := Geometry3D.get_closest_point_to_segment(focus, a, b)
		if foot.distance_to(focus) <= width:
			felt("light", foot, width, 0.0, a)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school != "light" or retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r and sees(at, p.pos) and not p.has_meta(&"unfocused"):
			var side := -1.0 if from.is_finite() and p.vel.cross(at - from).y < 0.0 else 1.0
			p.vel = p.vel.rotated(UP, side * float(gaze.bend_rad))
			p.set_meta(&"unfocused", true)
			note("deflected", p.pos)
			cue("snow_glint", p.pos)
	var focus := tower
	if not pane.is_empty():
		var delta: Vector3 = pane.side * float(pane.r)
		focus = Geometry3D.get_closest_point_to_segment(at, pane.at - delta, pane.at + delta)
	elif not trap.is_empty():
		focus = trap.at + UP * 0.065
	var broken := focus.is_finite() and focus.distance_to(at) <= r and sees(at, focus)
	if broken:
		tower = Vector3.INF
		pane.clear()
		trap.clear()
		note("shattered", at)
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at, jet.from, jet.to).distance_to(at) <= r:
		_broken = true
		held = -1.0
		jet.clear()
		note("deflected", at)
	if coat > 0.0 and is_instance_valid(source) and Sight.point(source).distance_to(at) <= r:
		coat = 0.0
		note("deflected", at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if tower.is_finite() and near_flat(tower, at, float(gaze.pipe_m)):
		return tower
	if not pane.is_empty():
		var delta: Vector3 = pane.side * float(pane.r)
		var nearest := Geometry3D.get_closest_point_to_segment(at, pane.at - delta, pane.at + delta)
		if at.distance_to(nearest) < float(gaze.wall_m):
			return nearest
	return Vector3.INF


func retire() -> void:
	super()
	gleams.clear()
	tower = Vector3.INF
	pane.clear()
	trap.clear()
	jet.clear()
	coat = 0.0
	held = -1.0
	_answer.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Lens.paint(self, out)
