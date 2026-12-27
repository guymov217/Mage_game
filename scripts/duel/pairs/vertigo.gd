extends "res://scripts/duel/pairs/pair_forms.gd"
## Air → Psychic. Every body in the wind takes the travelling front.
## Watch the wind and your next sidestep comes out on the opposite side.
## Stand still or catch Light to get your bearings back.
const Wind := preload("res://scripts/duel/pairs/gale.gd")
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Art := preload("res://scripts/duel/pairs/vertigo_art.gd")
var wind: Wind
var vanes := []
var turns := []
var breezes := []
var _reply := {}
var _next := 0.0
var _gusts := 0
var _counts := {}
var _blocked_until := -1.0


func start() -> void:
	wind = Wind.new(self, float(cfg.front_mps))
	wind.on_body = _reach
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_pre_draw.connect(_tip)
		RenderingServer.frame_post_draw.connect(_untilt)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.FROST, Art.SILK], "sparks": [Art.ROSE, Art.WHITE], "light": Art.ROSE, "n": 13}


func busy() -> bool:
	return not wind.gusts.is_empty() or not vanes.is_empty() or not breezes.is_empty() or not turns.is_empty() or not _reply.is_empty()


func _gust(a: Vector3, d: Vector3, angle: float, reach: float) -> void:
	var g := wind.blow(a, d, angle, reach, float(cfg.front_s))
	g.aimed = true
	g.pink = true
	_gusts += 1
	if _gusts == 1:
		cue("snow_wind", a)


func bolt() -> void:
	_gust(ev.tip, ev.aim_dir, float(cfg.half_deg), float(cfg.range_m))


func burst() -> void:
	_gust(ev.tip, ev.aim_dir, float(cfg.burst_deg), float(cfg.burst_m))


func nova() -> void:
	_gust(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m))


func wall() -> void:
	vanes = row(int(cfg.wall_n), float(cfg.wall_half_m))
	_stand()


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite():
		vanes = [a]
		_stand()


func _stand() -> void:
	if not vanes.is_empty():
		lasting = true
		_next = float(cfg.arm_s)
		cue("snow_wind", vanes[vanes.size() >> 1])


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite():
		set_trap(a, float(cfg.rune_m))
		cue("rune_carve", a)


func imbue() -> void:
	set_coat(_shed)
	cue("snow_wind", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(part):
		return
	coat = 0.0
	_reply = coat_hit(h, part.global_position)
	note("shed", part)


func _coat() -> void:
	if coat > 0.0:
		for w: Wizard in court.wizards:
			if is_instance_valid(w) and (source.grabbed_by == w or source.grabbed_by == w.f):
				_reply = {"slot": w.f.slot, "at": source.torso.global_position}
				coat = 0.0
				note("shed", w.f)
				break
	if _reply.is_empty():
		return
	var at: Vector3 = _reply.at
	for f: Fighter in others():
		if not coat_from(f, _reply):
			continue
		var p := brushes(f, at, float(cfg.coat_m))
		if p != null and sees(at, p.global_position):
			_touch(f, p.global_position, at.direction_to(p.global_position), 0.91, Sight.point(source), true)
			break
	_reply.clear()


func _reach(f: Fighter, way: Vector3, k: float, _dt: float, g: Dictionary) -> void:
	var id := f.get_instance_id()
	if g.met.has(id) or blocked.has(id):
		return
	for p: Vector3 in meets_at(f, g.from, g.dir, float(g.far)):
		if float(wind.at(g, p)[0]) > 0.0 and sees(g.from, p):
			g.met[id] = true
			_touch(f, p, way, k, g.from, bool(g.pink))
			return


func _crosswind(dt: float) -> void:
	if wind.gusts.is_empty():
		return
	# The strongest stream at that point only. A wall protects both
	# a passer-by and a missile on its far side.
	for p: SolidPieces.Piece in court.solid.live():
		if not p.in_flight() or p.caster == source or p.ward_hit:
			continue
		var jet := wind.felt(p.pos)
		if float(jet[0]) <= 0.0 or not sees(jet[2].from, p.pos):
			continue
		var k := float(jet[0]) * minf(1.0, float(cfg.shot_kg) / maxf(0.2, p.mass_kg))
		p.vel += (jet[1] as Vector3) * float(cfg.shot_mps2) * k * dt
		if not told.has("crosswind"):
			note("crosswind", p.pos)


func _touch(f: Fighter, at: Vector3, way: Vector3, k: float, view: Vector3, pink: bool) -> void:
	if f == source or not home.can_hit(f) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	var id := f.get_instance_id()
	var count := int(_counts.get(id, 0))
	if count > 0 and (spec.form != "beam" or count >= int(cfg.beam_hits)):
		return
	var p := brushes(f, at, 0.31) if f is Creature else f.torso
	if not is_instance_valid(p) or p.severed or p.missing:
		return
	var d := way.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	if spec.form == "rune":
		d = (d + UP * 0.48).normalized()
	if warded(f, d, at, "air"):
		return
	var share_k := float(cfg.beam_k if spec.form == "beam" else cfg.hit_k)
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * share_k * k)
	var h := blow(f, p, at, d, j, "air")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"mind_cast", cast_id)
	eats(h, float(cfg.pit_m) * sqrt(k * share_k))
	_counts[id] = count + 1
	if count > 0:
		return
	var dv := float(cfg.recoil_mps) * clampf(sqrt(spec.power * k), 0.75, 1.13)
	pay_off(f, d, dv / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.pressure(), "air")
	splash(at, d, 11, 2.13, 0.057, [Art.FROST, Art.WHITE], 0.92)
	breezes.append({"f": f, "start": age, "d": d, "at": at})
	note("pressure", p)
	if not pink or not Sight.sees(self, f, view):
		note("averted", f)
		return
	var seconds := Tuning.f("combo.vertigo.s") * Tuning.f("combo.payload_share") * clampf(spec.power, 0.76, 1.14)
	if not Mind.invert(self, f, seconds):
		note("immune", f)
		return
	var turn := Mind.current(f)
	turn.sideways = true
	var w := ClothLayer.wizard_of(f) as Wizard
	var hat := w.hat if is_instance_valid(w) else null
	var sign_ := 1.0 if (at - ev.tip).dot(flat_aim().cross(UP)) >= 0.0 else -1.0
	turns.append({"f": f, "start": age, "rest": 0.0, "spin": sign_, "hat": hat, "w": w})
	note("turned", f)
	cue("snow_glint", at)


func _gate() -> void:
	var standing := spec.form == "raise"
	for b: Vector3 in vanes:
		var origin := b + UP * 0.92
		for found: Array in near(origin, float(cfg.whirl_m if standing else cfg.wall_m)):
			var f: Fighter = found[0]
			if struck.has(f.get_instance_id()):
				continue
			var p: VoxelPart = found[2]
			var d := origin.direction_to(p.global_position).slide(UP).normalized()
			if standing:
				d = (d + d.cross(UP) * 0.68).normalized()
			else:
				d = flat_aim() if d.dot(flat_aim()) >= 0.0 else -flat_aim()
			_touch(f, p.global_position, d, 0.87, origin, true)


func _recover(q: Dictionary) -> void:
	Art.undo(q)
	Mind.clear_cast(self, q.f)
	turns.erase(q)


func _rest(q: Dictionary, dt: float) -> void:
	if not is_instance_valid(q.f) or not Mind.owns(self, q.f):
		_recover(q)
		return
	var f: Fighter = q.f
	var still := f.torso.linear_velocity.slide(UP).length() <= float(cfg.rest_mps)
	if is_instance_valid(q.w):
		still = still and q.w.move_world.length_squared() < 0.0004 and not q.w.airborne()
	q.rest = float(q.rest) + dt if still else 0.0
	if float(q.rest) >= Tuning.f("combo.vertigo.still_s"):
		_recover(q)
		note("steady", f)


func work(dt: float) -> void:
	breezes = breezes.filter(func(b): return age - float(b.start) < float(cfg.pass_s))
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	_coat()
	if held >= 0.0:
		var jet := stream(dt)
		if not jet.is_empty() and age >= _next and age >= _blocked_until and _gusts < int(cfg.beam_hits):
			_next = age + float(cfg.beam_step_s)
			_gust(jet.from, jet.dir, float(cfg.beam_deg), float(cfg.beam_m))
	if age > spec.duration_s:
		vanes.clear()
	if not vanes.is_empty() and age >= _next:
		_next = age + float(cfg.gate_s)
		_gate()
	var f := sprung(true)
	if f != null:
		var origin: Vector3 = trap.at + UP * 0.14
		trap.clear()
		var at := skin_at(f, origin)
		if sees(origin, at):
			_touch(f, at, flat_aim(), 0.91, Sight.point(source), true)
	wind.step(dt)
	_crosswind(dt)
	for q: Dictionary in turns.duplicate():
		_rest(q, dt)


func _clear_at(f: Fighter) -> void:
	for q: Dictionary in turns.duplicate():
		if q.f == f:
			_recover(q)
			note("clear", f)


func lit_segment(_a: Vector3, _b: Vector3, _width: float, skin: Fighter) -> void:
	if is_instance_valid(skin):
		_clear_at(skin)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school not in ["earth", "light"]:
		return
	for g: Dictionary in wind.gusts.duplicate():
		if float(wind.at(g, at)[0]) > 0.0 or at.distance_to(g.from) <= r:
			if school == "earth":
				wind.gusts.erase(g)
				_blocked_until = age + float(cfg.beam_step_s)
				note("blocked_front", at)
			else:
				g.pink = false
	if school == "light":
		for q: Dictionary in turns.duplicate():
			if is_instance_valid(q.f) and brushes(q.f, at, r) != null and sees(at, q.f.torso.global_position):
				_clear_at(q.f)
		return
	vanes = vanes.filter(func(b): return at.distance_to(Geometry3D.get_closest_point_to_segment(at, b, b + UP * float(cfg.height_m))) > r + 0.16)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
	if coat > 0.0 and brushes(source, at, r) != null:
		coat = 0.0


func _tip() -> void:
	for q: Dictionary in turns:
		Art.tip(q, age, float(cfg.tilt_rad))


func _untilt() -> void:
	for q: Dictionary in turns:
		Art.undo(q)


func retire() -> void:
	super()
	for q: Dictionary in turns.duplicate():
		_recover(q)
	wind.gusts.clear()
	vanes.clear()
	_reply.clear()
	coat = 0.0
	held = -1.0


func _exit_tree() -> void:
	_untilt()
	if RenderingServer.frame_pre_draw.is_connected(_tip):
		RenderingServer.frame_pre_draw.disconnect(_tip)
	if RenderingServer.frame_post_draw.is_connected(_untilt):
		RenderingServer.frame_post_draw.disconnect(_untilt)
	super()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for a: Vector3 in vanes:
		if near_flat(a, at, float(cfg.whirl_m if spec.form == "raise" else cfg.wall_m)):
			return a
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
