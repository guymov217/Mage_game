extends "res://scripts/duel/pairs/measured_cast.gd"
## Levitation then Size. A sightline is lent to both players. A crossing
## spends no new hit, never clones the shot and never makes a spent one live.
const Prism := preload("res://scripts/duel/pairs/hanging_lens_art.gd")
const Drift := preload("res://scripts/duel/pairs/lantern_drift.gd")
var gates := []
var flashes := []
var watch: SolidPieces
var serial := 0


func start() -> void:
	watch = court.solid
	if is_instance_valid(watch):
		watch.blade_walls.append(self)
	super()


func release_look() -> Dictionary:
	return Prism.release()


func _gate(a: Vector3, b: Vector3, normal: Vector3, r: float, mode: String, k := 1.0, single := 0) -> Dictionary:
	serial += 1
	var q := {"at":a, "goal":b, "n":normal.normalized(), "r":r, "mode":mode, "held":false,
		"end":age + Tuning.f("levitation.hang_s"), "born":age, "id":serial, "k":k, "single":single}
	if mode in ["sail", "train", "slide", "wheel"]:
		q.end = age + a.distance_to(b) / float(cfg.orb_mps) + Tuning.f("levitation.hang_s")
	elif mode in ["wand", "tow"]:
		q.end = age + spec.duration_s
	gates.append(q)
	if serial == 1:
		cue("bubble_out", a)
	return q


func _park(q: Dictionary) -> void:
	if q.mode == "park":
		return
	q.mode = "park"
	q.end = age + Tuning.f("levitation.hang_s")
	q.born = age
	note("parked", q.at)
	cue("snow_glint", q.at)


func bolt() -> void:
	_gate(ev.tip, ev.tip + ev.aim_dir * float(cfg.range_m), ev.aim_dir, float(cfg.orb_m), "sail")


func burst() -> void:
	for i in 3:
		var dist := float(cfg.train_m) * (i + 1) / 3.0
		_gate(ev.tip, ev.tip + ev.aim_dir * dist, ev.aim_dir, float(cfg.orb_m), "train", 0.87)


func nova() -> void:
	var hub := feet_point() + UP * float(cfg.high_m)
	for a: Vector3 in ring(7, float(cfg.ring_m)):
		var target := a + UP * float(cfg.high_m)
		_gate(hub, target, hub.direction_to(target), float(cfg.nova_m), "wheel", 0.86)


func imbue() -> void:
	set_coat(_shed)
	var a := ev.tip + ev.aim_dir * float(cfg.hand_m)
	_gate(a, a, ev.aim_dir, float(cfg.hand_r), "wand")


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var axis: Vector3 = jet.dir
	var a: Vector3 = jet.from
	var dest: Vector3 = jet.to
	var centre := a.move_toward(dest, minf(float(cfg.tow_m), a.distance_to(dest) * 0.64))
	var gate: Dictionary = gates[0] if not gates.is_empty() else {}
	if gate.is_empty() and serial == 0:
		gate = _gate(centre, centre, axis, float(cfg.orb_m), "tow")
	if gate.is_empty() or gate.mode != "tow":
		return
	gate.at = centre
	gate.n = axis
	if is_instance_valid(jet.hit.get("fighter")):
		_impact(jet.hit.fighter, jet.hit.part, dest, axis, 0.91, false)


## GravityCast supplies the wall row, armed rune, raised aim, and the
## receipt of a real close Imbue attacker including its single body id.
func _open(q: Dictionary) -> void:
	var n := flat_aim()
	var a: Vector3 = q.at + UP * float(cfg.high_m)
	match spec.form:
		"raise":
			var start := ev.tip.move_toward(a, maxf(0.0, ev.tip.distance_to(a) - 1.1))
			if sees(ev.tip, a):
				_gate(start, a + n * 1.48, n, float(q.r), "slide", q.k)
		"rune":
			_gate(q.at + UP * 0.23, q.at + UP * 0.23, UP, float(q.r), "park", q.k)
		"imbue":
			_gate(a, a, n, float(q.r), "park", q.k, q.single)
		_:
			_gate(a, a, n, float(q.r), "park", q.k)
	note("landed", q.at)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, "levitation"):
		return false
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var h := blow(f, p, at, d, maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.impact) * k), "levitation")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.58, 1.0))
	if _check_scales:
		_watch_section(h,f,p,cells,{"at":at, "d":d, "k":k})
	else:
		# Other levitation orders can borrow this gate and override
		# their own delivery without participating in Size receipts.
		_lens_reply(f,p,at,d,k)
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var section := _accepted_section(q)
		if section == null:
			continue
		if q.has("gate"):
			var gate: Dictionary = q.gate
			if gate not in gates or gate.mode == "fall":
				continue
			if gate.mode == "sail":
				gate.erase("awaiting")
				_park(gate)
		_lens_reply(q.f,section,q.at,q.d,q.k)


func _lens_reply(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	var scale_hit := measure(f, p)
	note("scale_hit", scale_hit)
	note("pressure", f.get_instance_id())
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	var flat := d.slide(UP).normalized()
	var push := minf(Tuning.f("combo.max_push"), float(cfg.push_mps) * sqrt(k))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), push / maxf(0.1, Tuning.f("knockback.gain_hit")), Prism.pay(), "levitation")
	_flash(at, d, scale_hit)


func _flash(a: Vector3, axis: Vector3, k: float) -> void:
	if flashes.size() >= 10:
		flashes.pop_front()
	flashes.append({"at":a, "n":axis, "k":k, "born":age})
	cue("snow_glint", a)


func _move_gate(q: Dictionary, dt: float) -> void:
	if q.mode == "wand":
		if coat <= 0.0:
			gates.erase(q)
			return
		var tip := ev.caster.tip()
		var d := flat_aim()
		var hand: Caster = home.room.hand(ev.slot)
		if is_instance_valid(hand) and is_instance_valid(hand.input) and is_instance_valid(hand.input.cam):
			d = -hand.input.cam.global_basis.z.normalized()
		q.at = tip + d * float(cfg.hand_m)
		q.n = d
		return
	if q.mode == "tow":
		if jet.is_empty():
			_park(q)
		return
	if q.has("awaiting"):
		if _measure_hits.waiting.has(q.awaiting):
			return
		q.erase("awaiting")
	if q.mode == "sail" and Drift._hand_open(self, q):
		_park(q)
	if q.mode == "park":
		return
	if q.mode == "fall":
		q.at = (q.at as Vector3).move_toward(q.goal, dt * float(cfg.drop_mps))
		if q.at.is_equal_approx(q.goal):
			gates.erase(q)
			splash(q.at, UP, 10, 1.71, 0.055, Prism.GLOW, 0.71)
		return
	var start: Vector3 = q.at
	var axis: Vector3 = q.n
	var dest := start.move_toward(q.goal, float(cfg.orb_mps) * dt)
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, dest + axis * 0.12, MASK))
	if not wall.is_empty():
		q.at = start.move_toward(wall.position, maxf(0.0, start.distance_to(wall.position) - 0.12))
		_park(q)
	else:
		q.at = dest
		if dest.is_equal_approx(q.goal):
			_park(q)


func _touch_gate(q: Dictionary) -> void:
	if q.has("awaiting"):
		return
	var axis: Vector3 = q.n
	var a: Vector3 = q.at
	var moving: bool = q.mode != "park"
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()):
			continue
		var p := brushes(f, a, float(q.r))
		if p == null:
			continue
		var at := p.to_global(p.to_local(a).clamp(-p.half_ext, p.half_ext))
		var shift := at - a
		if absf(shift.dot(axis)) > (float(cfg.near_m) if moving else float(cfg.thick_m)) or not sees(a, at):
			continue
		var way := flat_aim() if axis.dot(UP) > 0.96 else axis
		var hit := _impact(f, p, at, way, float(q.k), false)
		if blocked.has(f.get_instance_id()):
			gates.erase(q)
			return
		if hit and _check_scales:
			for ticket: Dictionary in _measure_hits.waiting.values():
				if ticket.f == f and ticket.p == p:
					ticket["gate"] = q
					if q.mode == "sail":
						# A rejected sweep resumes its flight. It never
						# provides a free parked lens at the target.
						q["awaiting"] = ticket.h
						return
					break
		elif hit and q.mode == "sail":
			_park(q)
			return


func upkeep(dt: float) -> void:
	for q: Dictionary in gates.duplicate():
		if age >= float(q.end):
			gates.erase(q)
			continue
		_move_gate(q, dt)
		if q in gates and q.mode not in ["wand", "tow", "fall"] and (q.mode != "park" or age >= float(q.get("read",0.0))):
			q["read"] = age + float(cfg.read_s)
			_touch_gate(q)
	while not flashes.is_empty() and age - float(flashes[0].born) > 0.26:
		flashes.pop_front()


## A Size counter already owns this shot's shape through contact.
## Its next native update would undo a refraction, but the extra hull
## and a lost step at the aperture would still affect the sweep.
func _size_locked(p: SolidPieces.Piece) -> bool:
	if p.has_meta(&"ord_pinched") or p.has_meta(&"measure_turn"):
		return true
	var marrow: Dictionary = p.get_meta(&"marrow_size", {})
	return marrow.has("turn")


## Registered with the existing sweep. No checking an infinite ray:
## another curtain or a solid wall nearer than the crossed disc still wins.
func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if retired or p.has_meta(&"catcher_hold") or _size_locked(p) or p.state != SolidPieces.FLY or motion.is_zero_approx():
		return {}
	var best := {}
	for q: Dictionary in gates:
		if q.mode not in ["park", "wand", "tow"] or q.single != 0:
			continue
		var key := StringName("lens_%d_%d" % [cast_id, q.id])
		if p.has_meta(key):
			continue
		var n: Vector3 = q.n
		var travel := n.dot(motion)
		if absf(travel) < 0.000001:
			continue
		var u := n.dot((q.at as Vector3) - p.pos) / travel
		if u < 0.0 or u > 1.0 or u >= float(best.get("fraction", 2.0)):
			continue
		var a := p.pos + motion * u
		if a.distance_to(q.at) > float(q.r) or not sees(q.at, a):
			continue
		best = {"curtain":self, "fraction":u, "at":a, "key":key, "inbound":travel < 0.0}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if retired or p.has_meta(&"catcher_hold") or _size_locked(p) or p.has_meta(cut.key) or p.state != SolidPieces.FLY:
		return false
	var down: bool = reverse or (spec.form == "nova" and bool(cut.inbound))
	var old := float(p.get_meta(&"lens_factor", 1.0))
	var k := Tuning.f("size.payload_step_down" if down else "size.payload_step_up")
	var base := float(p.get_meta(&"lens_native", 1.0))
	var actual := clampf(base * old, Tuning.f("size.min_scale"), Tuning.f("size.max_scale"))
	var total := clampf(actual * k, Tuning.f("size.min_scale"), Tuning.f("size.max_scale"))
	var ratio_ := total / actual
	p.set_meta(cut.key, true)
	if is_equal_approx(ratio_, 1.0):
		return false
	p.set_meta(&"lens_factor", total / base)
	p.pos = cut.at
	if p.has_meta(&"measure_visual"):
		p.set_meta(&"measure_k", total)
		var lens: Dictionary = p.get_meta(&"measure_visual")
		lens.r = float(lens.r) * ratio_
	elif p.has_meta(&"lens_native"):
		for tag: StringName in [&"marrow_size", &"waxing_lens", &"lens_icicle"]:
			if p.has_meta(tag):
				var display: Dictionary = p.get_meta(tag)
				display["k"] = total
	else:
		p.draw_s *= ratio_
	p.radius *= ratio_
	p.clash_r *= ratio_
	p.half *= ratio_
	p.size_m *= ratio_
	var kg := float(p.get_meta(&"lens_mass", p.mass_kg))
	p.set_meta(&"lens_mass", kg)
	p.mass_kg = kg * clampf(pow(total, 3.0), 0.125, Tuning.f("size.max_mass_mult")) if not p.has_meta(&"lens_native") else p.mass_kg * ratio_
	note("refracted", p.id)
	_flash(p.pos, motion_axis(p), ratio_)
	# End this one step at the plane. Next step sweeps the new hull.
	return true


func motion_axis(p: SolidPieces.Piece) -> Vector3:
	return p.vel.normalized() if not p.vel.is_zero_approx() else flat_aim()


func felt(school: String, at: Vector3, r: float, energy: float, origin: Vector3) -> void:
	if school not in ["size","gravity"] or retired:
		return
	super(school, at, r, energy, origin)
	for q: Dictionary in gates.duplicate():
		if q.mode == "fall" or q.at.distance_to(at) > float(q.r) + r:
			continue
		# Match the scoped counters of Sprite, Iron Lift and Sky Mirror.
		# A radial counter cannot drop a sphere through masonry.
		if school == "gravity" and spec.subject == "levitation" and spec.payload in ["lightning", "metal", "psychic"] and not sees(at, q.at):
			continue
		var mode: String = q.mode
		if mode == "wand":
			coat = 0.0
		if mode == "tow":
			held = -1.0
			jet.clear()
		if school == "size":
			gates.erase(q)
			_flash(q.at, q.n, 0.51)
			note("cancelled_lens", q.id)
		else:
			var floor_ := ground(q.at, 13.0)
			q.goal = floor_ + UP * 0.065 if floor_.is_finite() else q.at - UP * 3.0
			q.mode = "fall"
			q.end = age + 1.2
			note("dropped", q.id)


func hazard(at: Vector3) -> Vector3:
	var point := super(at)
	if point.is_finite():
		return point
	for q: Dictionary in gates:
		if q.mode not in ["wand", "fall"] and near_flat(q.at, at, float(q.r)):
			return q.at
	return Vector3.INF


func stop_all() -> void:
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	gates.clear()
	flashes.clear()


func extra() -> bool:
	return not gates.is_empty() or not flashes.is_empty()


func paint(out: Array) -> void:
	Prism.paint(self, out)


func glows() -> Array:
	var list := []
	for q: Dictionary in gates:
		list.append({"at":q.at,"e":0.86,"r":1.49,"c":Prism.AMBER})
		if list.size() >= 2:
			break
	return list
