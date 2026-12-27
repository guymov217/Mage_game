extends "res://scripts/duel/pairs/light_bearer.gd"
## A lamp is the stone itself. Kicks, gusts and telekinetic throws move
## its real collider, its light and the region where glyphs show.
const Art := preload("res://scripts/duel/pairs/sunstone_art.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Glare := preload("res://scripts/duel/pairs/glare_flash.gd")
var lamps := []
var stars := []
var lit := {}
var _read := {}
var _beam_done := false
var _detached := []


func release_look() -> Dictionary:
	return {"chunks": Art.ROCK, "sparks": [Art.CORE], "light": Art.GOLD, "n": 12}


func bolt() -> void:
	var p := throw_body("earth", budget, _land, Art.flight, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
	cue("rock_roll", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")):
		if not _hit(hit.fighter, hit.part, hit.at, hit.dir, Art.dust()):
			return
	var at: Vector3 = hit.at + hit.normal * 0.24
	_flare(at)
	_lay(at, 0.0)


func burst() -> void:
	_pending = true


func nova() -> void:
	_pending = true


func wall() -> void:
	_pending = true


func raise() -> void:
	_pending = true


func beam() -> void:
	super()
	cue("rock_roll", ev.tip)


func rune() -> void:
	_rune()


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", ev.tip)


func open_form() -> void:
	var at := feet_point()
	match spec.form:
		"burst", "nova":
			var fan := spec.form == "burst"
			_range(ev.tip if fan else at + UP, float(cfg.burst_m) if fan else float(cfg.nova_m), fan)
			for i in (3 if fan else 5):
				var a := deg_to_rad(float(cfg.fan_deg)) * (i - 1) if fan else TAU * i / 5.0
				var here := at + flat_aim().rotated(UP, a) * float(cfg.ring_m) + UP * 0.31
				if sees(at + UP * 0.31, here):
					_lay(here, 0.0)
			_flare(at + UP)
		"wall":
			_wall()
			for p: Vector3 in anchors:
				_lay(p, 0.83)
		"raise":
			var foot := spot_ahead()
			if foot.is_finite() and sees(ev.tip, foot + UP):
				anchors.append(foot + UP)
				_lay(foot + UP, float(cfg.rise_m))


func reach(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3) -> void:
	if _hit(f, p, at, way, Art.dust()):
		_flare(_comes_in(p, at, way) - way * 0.18)


func touched(at: Vector3) -> void:
	_lay(at, 0.0)
	if stars.is_empty():
		_flare(at)


func _flare(at: Vector3) -> void:
	if stars.size() >= int(cfg.cap) or not at.is_finite():
		return
	var time := float(cfg.blind_s) * Tuning.f("combo.payload_share")
	var count := Glare.flash(self, at, float(cfg.flash_m), time)
	stars.append({"at": at, "born": age})
	note("flare", count)
	cue("snow_glint", at)


func _lay(at: Vector3, height: float) -> void:
	if lamps.size() >= int(cfg.cap):
		return
	var foot := ground(at)
	var r := float(cfg.size_m)
	if not foot.is_finite() or not sees(at, foot + UP * r) or not sees(foot + UP * r, foot + UP * (height + r)):
		return
	var b := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = r
	shape.shape = sphere
	b.add_child(shape)
	b.mass = float(cfg.mass_kg)
	b.collision_layer = VoxelPart.LAYER_DEBRIS
	b.collision_mask = MASK
	b.angular_damp = 2.51
	b.linear_damp = 1.38
	b.continuous_cd = true
	b.set_meta(&"kind", "stone")
	add_child(b)
	b.global_position = foot + UP * (r + 0.023)
	b.add_to_group(&"ammo")
	lamps.append({"b": b, "anchor": foot + UP if height > 0.0 else Vector3.INF, "at": b.global_position + UP * height, "h": height, "start": b.global_position,
		"end": age + float(cfg.glow_s), "kick": age + 0.37})
	note("lit", b)
	cue("rock_knock", at)


func _clear_anchor(e: Dictionary) -> void:
	if not e.anchor.is_finite():
		return
	for at: Vector3 in anchors:
		if at.distance_to(e.anchor) < 0.16:
			anchors.erase(at)
			break
	e.anchor = Vector3.INF


func _snuff(e: Dictionary, why: String) -> void:
	lamps.erase(e)
	_clear_anchor(e)
	var b: RigidBody3D = e.b if is_instance_valid(e.b) else null
	if is_instance_valid(b):
		if b.has_meta(&"mixed_throw"):
			# The independent throw keeps the object until its own release.
			_detached.append(b)
		else:
			b.queue_free()
	if why == "broken":
		splash(e.at, UP, 13, 2.01, 0.079, Art.ROCK)
		cue("stone_burst", e.at)
	note(why, e.at)
	if lamps.is_empty():
		anchors.clear()
		_unmark()


func _move(e: Dictionary, way: Vector3, impulse: float) -> void:
	if not is_instance_valid(e.b) or e.b.has_meta(&"mixed_throw"):
		return
	if impulse >= float(cfg.break_j):
		_snuff(e, "broken")
		return
	way = way.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	e.b.apply_central_impulse((way + UP * 0.31) * float(cfg.mass_kg) * float(cfg.kick_mps))
	e.kick = age + 0.56
	note("moved", e.b.global_position)


func _track(e: Dictionary) -> void:
	if age >= float(e.end) or not is_instance_valid(e.b) or e.b.is_queued_for_deletion() or e.b.global_position.y < -4.0:
		_snuff(e, "faded")
		return
	var b: RigidBody3D = e.b
	if b.global_position.distance_to(e.start) > 0.32 or b.has_meta(&"mixed_throw"):
		e.h = 0.0
		_clear_anchor(e)
	e.at = b.global_position + UP * float(e.h)
	if age >= float(e.kick) and not b.has_meta(&"mixed_throw"):
		for f: Fighter in others() + [source]:
			if not home.can_hit(f) or f.in_air() or flat_gap(f, b.global_position) > float(cfg.kick_m):
				continue
			var v := f.torso.linear_velocity.slide(UP)
			if v.length() > 1.1 and absf(f.torso.global_position.y - b.global_position.y) < 1.48 and sees(f.torso.global_position, b.global_position):
				_move(e, v, 1.0)
				break
	if b.has_meta(&"mixed_throw"):
		return
	for p: SolidPieces.Piece in court.solid.pieces:
		if p in thrown or not p.in_flight() or p.ward_hit or p.kind != "blunt" or _read.has(p.id):
			continue
		var pair := Geometry3D.get_closest_points_between_segments(p.prev, p.pos, b.global_position - UP * 0.01, e.at + UP * 0.01)
		if pair[0].distance_to(pair[1]) < float(cfg.size_m) + p.radius and sees(pair[0], pair[1]):
			_read[p.id] = true
			_move(e, p.vel, p.mass_kg * p.vel.length())
			p.state = SolidPieces.GONE
			break


func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"deflected_rock") and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad))
			p.set_meta(&"deflected_rock", true)
			note("turned", p.pos)
	for e: Dictionary in lamps.duplicate():
		if at.distance_to(e.at) <= r + float(cfg.size_m) and sees(at, e.at):
			_move(e, e.at - at, 1.0)


func shade(at: Vector3, r: float) -> void:
	for e: Dictionary in lamps.duplicate():
		if at.distance_to(e.at) <= r + float(cfg.size_m) and sees(at, e.at):
			_snuff(e, "shade")


func during(dt: float) -> void:
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and not jet.hit.is_empty():
			if is_instance_valid(jet.hit.get("fighter")):
				var f: Fighter = jet.hit.fighter
				if not struck.has(f.get_instance_id()):
					reach(f, jet.hit.part, jet.to, jet.dir)
				if blocked.has(f.get_instance_id()):
					return
			if not _beam_done:
				_beam_done = true
				touched(jet.to - jet.dir * 0.24)
	stars = stars.filter(func(e): return age - float(e.born) < 0.39)
	for e: Dictionary in lamps.duplicate():
		_track(e)
	for b in _detached.duplicate():
		if not is_instance_valid(b) or not b.has_meta(&"mixed_throw"):
			if is_instance_valid(b):
				b.queue_free()
			_detached.erase(b)


func scan() -> void:
	var now := {}
	var radius := Tuning.f("combo.lamp_stone.radius_m")
	for e: Dictionary in lamps:
		var at: Vector3 = e.at
		for f: Fighter in others() + [source]:
			if not home.can_hit(f) or at.distance_to(f.torso.global_position) > radius or not sees(at, f.torso.global_position):
				continue
			now[f.get_instance_id()] = f
			if not lit.has(f.get_instance_id()):
				Reveal.mark(self, f)
				note("revealed", f)
		if is_instance_valid(home.lab()) and home.lab().perception != null:
			home.lab().perception.reveal_at(at)
		for other: Node in home._alive():
			if other != self and not other.retired and other.spec.subject in ["shadow", "illusion"]:
				other.felt("light", at, radius, 0.0, at)
	for id in lit:
		if not now.has(id) and is_instance_valid(lit[id]):
			Reveal.clear(self, lit[id])
	lit = now


func _unmark() -> void:
	for f in lit.values():
		if is_instance_valid(f):
			Reveal.clear(self, f)
	lit.clear()


func left() -> bool:
	return not lamps.is_empty() or not stars.is_empty() or not _detached.is_empty()


func glows() -> Array:
	var out := []
	for e: Dictionary in lamps:
		out.append({"at": e.at, "c": Art.GOLD, "e": 1.48, "r": Tuning.f("combo.lamp_stone.radius_m")})
	return out


func paint(out: Array) -> void:
	Art.paint(self, out)


func retire() -> void:
	super()
	for e: Dictionary in lamps.duplicate():
		_snuff(e, "out")
	stars.clear()
	_unmark()


func _exit_tree() -> void:
	_unmark()
	super()
