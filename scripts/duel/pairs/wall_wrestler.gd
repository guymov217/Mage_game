extends "res://scripts/duel/pairs/bone_hurl.gd"
## Necromancy first. Bone locks its arms, then a hand throws both bodies.
## A second bite of the budget requires an actual fast contact with cover.
const Cap := preload("res://scripts/duel/pairs/iron_hand.gd")
var catch_ := {}
var spills := []
var spent := false


func bolt() -> void:
	_shot(ev.aim_dir, Art.harpoon)
	cue("bone_click", ev.tip)


func burst() -> void:
	for side: float in [0.0, -1.0, 1.0]:
		_shot(ev.aim_dir.rotated(UP, side * deg_to_rad(float(cfg.burst_deg))), Art.harpoon)
	cue("bone_click", ev.tip)


func beam() -> void:
	super()
	cue("hand_out", ev.tip)


func wall() -> void:
	_open = true


func nova() -> void:
	_open = true


func raise() -> void:
	_open = true


func rune() -> void:
	_trap()


func imbue() -> void:
	set_coat(_shed)
	cue("bone_click", ev.tip)


func opening() -> void:
	match spec.form:
		"wall":
			_wall()
		"nova":
			_nearby(feet_point() + UP, float(cfg.nova_m), 12)
		"raise":
			var spot := spot_ahead()
			if not spot.is_finite() or not sees(ev.tip, spot + UP * 0.93):
				return
			var stock := Hands.nearest(self, spot, float(cfg.bone_m))
			if not stock.is_empty():
				for i in 9:
					var foot := spot if i == 0 else ground(spot + flat_aim().rotated(UP, PI * i * 0.25) * 0.82)
					if not foot.is_finite() or not sees(spot + UP, foot + UP):
						continue
					if not assemble(stock, foot, flat_aim(), false, 1.0).is_empty():
						return
			# A dead hand sweeps the patch. No permanent summon without supply.
			note("bare")
			_nearby(spot + UP, float(cfg.raise_m), 1)


func actor(e: Dictionary, dt: float) -> void:
	if e.mode != "walk":
		return
	var f := _walk(e, dt)
	if not is_instance_valid(f):
		return
	var w: Walker = e.w
	var p := brushes(f, w.global_position + UP, float(cfg.swing_m) + 0.62) if f is Creature else f.torso
	reach(f, p, skin_at(f, w.global_position + UP), w.face, e)
	if e.mode == "walk":
		w.retire()


func reach(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, e: Dictionary) -> void:
	var push := float(cfg.recoil_mps)
	if not _pulse(f, p, at, way, float(cfg.hit_k), "necromancy", push):
		return
	if spent or not catch_.is_empty() or (spec.form == "raise" and e.is_empty()):
		return
	spent = true
	if not e.is_empty():
		e.mode = "hug"
		e.w.air = true
		e.w.collision_layer = 0
		e.w.collision_mask = 0
		e.w.curl = 1.0
	var mid := f.torso.global_position
	catch_ = {"f": f, "e": e, "at": mid, "start": mid, "way": flat_aim(), "phase": "brace",
		"end": age + float(cfg.catch_s), "speed": 0.0, "wall": Vector3.INF, "fall": false}
	cue("hand_close", mid)
	note("hug", f)


func _wall_for(f: Fighter) -> Dictionary:
	var origin := f.torso.global_position
	var best := Tuning.f("combo.bone_throw.reach_m")
	var found := {}
	var space := get_world_3d().direct_space_state
	for i in int(cfg.wall_nray):
		var dir := flat_aim().rotated(UP, TAU * i / float(cfg.wall_nray))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir * best, MASK))
		if hit.is_empty() or absf(hit.normal.y) > 0.32:
			continue
		var dist := origin.distance_to(hit.position)
		if dist <= best:
			best = dist
			found = {"at": hit.position, "way": dir, "collider": hit.collider}
	return found


func _launch(f: Fighter) -> void:
	if f.torso.global_position.distance_to(catch_.start) > float(cfg.swing_m) or warded(f, flat_aim(), f.torso.global_position, "necromancy"):
		_end("escaped")
		return
	var wall_ := _wall_for(f)
	if wall_.is_empty() or spec.form == "nova" or f is Creature:
		var side := flat_aim().cross(UP)
		if (source.torso.global_position - f.torso.global_position).dot(side) < 0.0:
			side = -side
		if not wall_.is_empty():
			side = wall_.way
		if not Knockback.guarded(f):
			Knockback.push_only(f, float(cfg.soft_mps) * Knockback.body_mass(f) * float(home.room.yields(f)), side, f.torso.global_position, "necromancy")
		_end("open_ground")
		return
	var span := float(cfg.flight_s) + float(cfg.release_s)
	if not _reserve(f, span):
		_end("immune")
		return
	f.fall(span)
	if f.state != "down":
		_end("braced")
		return
	catch_.fall = true
	catch_.phase = "flight"
	catch_.end = age + float(cfg.flight_s)
	catch_.wall = wall_.at
	catch_.wall_body = wall_.collider
	catch_.way = wall_.way
	var speed := minf(float(cfg.throw_mps), Cap.cap(self))
	var dv := ((wall_.way as Vector3) * speed + UP * float(cfg.launch_mps) - Knockback.com_velocity(f)).limit_length(speed)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(dv * p.mass)
	note("thrown", wall_.at)
	cue("hand_open", f.torso.global_position)


func _flight(f: Fighter) -> void:
	if f.state != "down" or not is_instance_valid(catch_.wall_body) or age >= float(catch_.end):
		_end("miss")
		return
	var pos := f.torso.global_position
	var dir: Vector3 = catch_.way
	var toward := Knockback.com_velocity(f).dot(dir)
	catch_.speed = maxf(toward, float(catch_.speed) - 0.31)
	var q := PhysicsRayQueryParameters3D.create(pos, pos + dir * float(cfg.impact_m), MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider != catch_.wall_body or absf(hit.normal.y) > 0.33:
		return
	var speed := clampf(float(catch_.speed) / float(cfg.throw_mps), 0.0, 1.0)
	if speed < 0.27:
		_end("glanced")
		return
	# One contact, from the front of the wall into the torso. No blind
	# delayed damage if the cover crumbles or he slides past its edge.
	var point := _comes_in(f.torso, pos, hit.normal)
	var h := blow(f, f.torso, point, hit.normal, budget * float(cfg.crash_k) * speed, "telekinesis")
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		eats(h, float(cfg.bite_m) * sqrt(speed))
		note("crash", hit.position)
		cue("bone_crack", hit.position)
		_scatter(hit.position + hit.normal * 0.18, hit.normal)
	_end("landed")


func _scatter(at: Vector3, normal: Vector3) -> void:
	splash(at, normal, 21, 2.87, 0.07, Art.BONES)
	# One recoverable bone, even for the heaviest skeleton.
	var p := court.solid.spawn({"mat": "bone_chunk", "school": "necromancy", "cls": "bone", "form": "bolt",
		"size_m": 0.17, "mass_kg": 0.41, "pos": at, "vel": normal + UP * 0.92, "clash": false})
	if p != null:
		p.hits = p.bounces + 1
		p.state = SolidPieces.LOOSE
		p.can_sever = false
		spills.append({"piece": p, "until": age + float(cfg.bone_s)})
		note("bone", p)


func dropped(e: Dictionary) -> void:
	if not catch_.is_empty() and catch_.e == e:
		_end("unmade", false)


func pry_grip(f: Fighter) -> bool:
	if catch_.is_empty() or catch_.f != f:
		return false
	_end("rescued")
	return true


func _end(why: String, break_frame := true) -> void:
	if catch_.is_empty():
		return
	var e: Dictionary = catch_.e
	var f: Fighter = catch_.f if is_instance_valid(catch_.f) else null
	if catch_.fall and is_instance_valid(f) and f.state == "down":
		var left := float(catch_.end) - age + float(cfg.release_s)
		if f.down_timer <= left + 0.075:
			f.down_timer = minf(f.down_timer, float(cfg.release_s) if why == "landed" else 0.12)
	catch_.clear()
	note(why)
	if break_frame and not e.is_empty() and is_instance_valid(e.w):
		e.w.retire()


func counter(school: String, at: Vector3, r: float) -> void:
	if catch_.is_empty() or at.distance_to(catch_.at) > r + 0.58 or not sees(at, catch_.at):
		return
	if school == "life" or school == "arcane":
		_end("dusted" if school == "life" else "broken_grip")


func tick(_dt: float) -> void:
	for s: Dictionary in spills.duplicate():
		var p: SolidPieces.Piece = s.piece
		if p.state not in [SolidPieces.LOOSE, SolidPieces.REST]:
			spills.erase(s)
		elif age >= float(s.until):
			p.state = SolidPieces.GONE
			spills.erase(s)
	if catch_.is_empty():
		return
	var f: Fighter = catch_.f if is_instance_valid(catch_.f) else null
	if not eligible(f):
		_end("escaped")
		return
	catch_.at = f.torso.global_position
	if not catch_.e.is_empty():
		catch_.e.w.global_position = catch_.at - UP * 0.94
	if catch_.phase == "flight":
		_flight(f)
	elif age >= float(catch_.end):
		_launch(f)


func more() -> bool:
	return not catch_.is_empty() or not spills.is_empty()


func retire() -> void:
	_end("retired")
	super()
	for s: Dictionary in spills:
		if s.piece.state in [SolidPieces.LOOSE, SolidPieces.REST]:
			s.piece.state = SolidPieces.GONE
	spills.clear()


func paint(out: Array) -> void:
	super(out)
	if not catch_.is_empty():
		Art.hug(out, catch_.at, catch_.way, age, catch_.phase == "flight")
	for s: Dictionary in spills:
		Art.relic(out, s.piece.pos)
