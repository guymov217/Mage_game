extends "res://scripts/duel/pairs/fire_gate.gd"
## The burst leaves the opposite aperture. The displayed position stays
## fixed for the full chime. A turn can bring the Ward into its path.
const EmberTrace := preload("res://scripts/creatures/creature_trace.gd")
var _mirror := false


func bolt() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip, a + UP * 0.43):
		place(a, float(cfg.bolt_m), 1.0)


func burst() -> void:
	var a := ground(feet_point() + flat_aim() * float(cfg.ring_m))
	if a.is_finite() and sees(ev.tip, a + UP * 0.48):
		place(a, float(cfg.burst_m), 0.87)


func place(at: Vector3, radius: float, k: float, single := 0, along := Vector3.ZERO) -> void:
	if retired or gates.size() >= int(cfg.max_n) or not at.is_finite():
		return
	var axis := flat_aim() if along.is_zero_approx() else along.normalized()
	var y := 0.32 if spec.form in ["rune", "raise"] else float(cfg.exit_y)
	var mouth := at + axis * float(cfg.exit_m) + UP * y
	var g := Mouth.gate(self, at, mouth, float(cfg.exit_r))
	if g.is_empty():
		note("no_room", at)
		splash(at + UP * 0.48, UP, 9, 1.47, 0.069, [View.MINT, View.JADE], 0.62)
		return
	if spec.form == "wall":
		g.due = maxf(g.due, age + float(cfg.arm_s))
	g["span"] = radius
	g["k"] = k
	g["single"] = single
	g["end"] = float(g.due) + (float(cfg.wall_s) if spec.form == "wall" else float(cfg.gate_s))
	g["open"] = false
	g["at_tip"] = at + UP * 0.97
	g["swat"] = false
	g["next"] = float(g.due)
	gates.append(g)


func _back(f: Fighter, origin: Vector3) -> bool:
	var toward := (origin - f.torso.global_position).slide(UP).normalized()
	if f is Creature and (f as Creature).brain != null:
		return (f as Creature).brain.gaze_axis().dot(toward) < -0.38
	var yaw := f.torso.global_rotation.y
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f == f:
			yaw = w.face_yaw
			break
	return Vector3(sin(yaw), 0.0, cos(yaw)).dot(toward) < -0.38


func _edge(p: VoxelPart, from: Vector3) -> Vector3:
	var local := p.to_local(from)
	var scale_ := local.abs() / p.half_ext.max(Vector3.ONE * 0.001)
	return p.to_global(local / maxf(1.0, maxf(scale_.x, maxf(scale_.y, scale_.z))))


func _burn(g: Dictionary, f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var back := _back(f, g.exit)
	var secs := float(cfg.fire_s) * Tuning.f("combo.payload_share") * float(g.k)
	if back:
		secs *= Tuning.f("combo.back_burn.mult")
		note("back", f)
	if not f is Creature and back and spec.form != "rune":
		var seam := _edge(f.torso, g.exit)
		if sees(g.exit, seam):
			p = f.torso
			at = seam
	if ignite(f, p, at, secs):
		note("seam", {"part":p, "at":at, "seconds":secs, "behind":back})
	# An intact hood can catch at its base. No secondary head wound or
	# fire spot on bare skin when the hat is missing.
	if not back or f is Creature or spec.form == "rune" or not is_instance_valid(f.head) or f.head.missing or f.head.severed:
		return
	var hat := ClothLayer.hat_surface(f)
	if hat == null or not is_instance_valid(hat.hat) or hat.hat.flown:
		return
	var hood := _edge(f.head, g.exit)
	if not sees(g.exit, hood) or (is_instance_valid(court.matter) and float(court.matter.read(f.head).wet) >= Tuning.f("matter.douse_wet")):
		return
	var warmth := secs * float(cfg.hood_k) * clampf(spec.power, 0.56, 1.0) * clampf(SpellHits.damage_scale(ev.slot, f), 0.0, 1.0)
	if warmth > 0.0 and ClothLayer.ignite(f, f.head, hood, warmth / Tuning.f("cloth.burn_s")) and lit_here(hat, hat.mi.global_transform.affine_inverse() * hood):
		embers.append({"p":f.head, "lp":f.head.to_local(hood), "born":age, "end":age + warmth})
		note("hood", f.head)


## The outlet may overlap a boss's movement hull. Send the spray
## through the original opening, stopping on exposed moving material.
func _ember_surface(g: Dictionary, a: Creature, threshold: float) -> Dictionary:
	var origin: Vector3 = g.exit
	var axis: Vector3 = g.dir
	var lip := axis.cross(UP) * float(g.r) * 0.84
	var rim := UP * float(g.r) * 0.84
	var span := float(g.span)
	for offset: Vector3 in [Vector3.ZERO, rim, -rim, lip, -lip]:
		var launch := origin + offset
		if not sees(origin, launch):
			continue
		for height: float in [0.97, 1.96, 0.44, 2.61]:
			var target: Vector3 = g.at + UP * height + axis * span
			var hit := EmberTrace.actor(a, launch, target - launch, 0.0)
			if hit.is_empty() or float(hit.fraction) <= EmberTrace.EPS:
				continue
			var at: Vector3 = hit.position
			var delta := (at - origin).slide(UP)
			if delta.normalized().dot(axis) < threshold or absf(at.y - g.at.y) > 2.71:
				continue
			if not sees(launch, at) or not sees(origin, at):
				continue
			return hit
	return {}


func _spray(g: Dictionary, f: Fighter) -> void:
	if not eligible(f, g.single) or struck.has(f.get_instance_id()) or flat_gap(f, g.at) > float(g.span):
		return
	var point := skin_at(f, g.exit)
	if spec.form == "rune" and not f is Creature:
		var shin := leg(f)
		if shin != null:
			point = shin.global_position
	if not sees(g.exit, point) or absf(point.y - g.at.y) > 2.71:
		return
	var d := (point - (g.exit as Vector3)).normalized()
	var front: Vector3 = g.dir
	var angle := float(cfg.fan_deg) if spec.form == "burst" else 61.0
	var threshold := cos(deg_to_rad(angle))
	var p: VoxelPart
	if f is Creature and d.slide(UP).normalized().dot(front) < threshold:
		var surface := _ember_surface(g, f, threshold)
		if surface.is_empty():
			return
		p = surface.collider
		point = surface.position
		d = (point - (g.exit as Vector3)).normalized()
	elif d.slide(UP).normalized().dot(front) < threshold:
		return
	elif f is Creature:
		p = brushes(f, point, 0.71)
	else:
		var hit := SpellPhysics.beam_contact(g.exit, point, source)
		if hit.is_empty() or hit.get("fighter") != f:
			return
		p = hit.part
		point = hit.at
	if not is_instance_valid(p) or Mouth.guarded(self, f, g, point, "fire"):
		return
	if impact(f, p, point, d, g.k):
		g.at_tip = point
		_burn(g, f, p, point)
		splash(point, -d + UP * 0.45, 13, 2.44, 0.081, View.FIRE, 1.02)


func _open(g: Dictionary) -> bool:
	if not Mouth.pass_once(self, g):
		close_gate(g, g.exit)
		return false
	g.open = true
	cue("fire_wave", g.exit)
	note("outlet", g.exit)
	if spec.form == "wall" and not _mirror:
		court.solid.blade_walls.append(self)
		_mirror = true
	return true


func advance(_dt: float, read: bool) -> void:
	for g: Dictionary in gates.duplicate():
		if spec.form == "beam" and held >= 0.0:
			g.end = maxf(g.end, age + float(cfg.beam_gap))
		if age >= float(g.end) or (spec.form == "beam" and held < 0.0):
			gates.erase(g)
			continue
		if age < float(g.due):
			continue
		if not g.open and not _open(g):
			continue
		if not read or age < float(g.next):
			continue
		if not Mouth.clear(self, g.at, g.exit, g.r):
			close_gate(g, g.exit)
			continue
		g.next = age + float(cfg.read_s)
		for f: Fighter in others():
			_spray(g, f)
	if _mirror and gates.is_empty():
		_detach()


func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func _reflectable(p: SolidPieces.Piece) -> bool:
	return p.state == SolidPieces.FLY and p.form == "bolt" and p.contacts == 0 and not p.ward_hit and p.caster != source \
		and not p.has_meta(&"space_crossed") and not p.has_meta(&"catcher_hold") and not p.vel.is_zero_approx()


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if retired or not _mirror or not _reflectable(p):
		return {}
	var gate := {}
	var best := INF
	var normal := flat_aim()
	var travel := -motion.dot(normal)
	if travel <= 0.00001:
		return {}
	for g: Dictionary in gates:
		if not g.open or g.swat or age >= float(g.end):
			continue
		var u := (p.pos - (g.at as Vector3)).dot(normal) / travel
		if u < 0.0 or u > 1.0:
			continue
		var a := p.pos + motion * u
		var dist := a.distance_to(g.at + UP * 1.07)
		if dist > float(cfg.mirror_m) or (not gate.is_empty() and (u > float(gate.fraction) or (is_equal_approx(u, gate.fraction) and dist >= best))):
			continue
		best = dist
		gate = {"curtain":self, "at":a, "g":g, "fraction":u, "normal":normal}
	return gate


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if retired or not _reflectable(p) or not gates.has(cut.g) or cut.g.swat or not cut.g.open or age >= float(cut.g.end):
		return false
	if p.school == "arcane":
		close_gate(cut.g, cut.at)
		return false
	if not Mouth.pass_once(self, cut.g):
		return false
	cut.g.swat = true
	p.pos = cut.at
	p.vel = p.vel.bounce(cut.normal)
	p.basis = SolidPieces.basis_fwd(p.vel)
	p.set_meta(&"space_crossed", true)
	splash(cut.at, cut.normal, 11, 2.84, 0.077, View.FIRE, 0.91)
	note("mirrored", p.id)
	return true


func close_gate(g: Dictionary, where: Vector3) -> void:
	gates.erase(g)
	note("closed", where)
	cue("bubble_pop", where)
	if gates.is_empty() and _mirror:
		_detach()


func water(at: Vector3, r: float) -> void:
	if retired:
		return
	super(at, r)
	for g: Dictionary in gates.duplicate():
		var point: Vector3 = Geometry3D.get_closest_point_to_segment(at, g.exit, g.at_tip) if g.open else g.exit
		if at.distance_to(point) <= r + 0.29 and sees(at, point):
			close_gate(g, point)
			note("steam", point)
			cue("steam_hiss", point)


func _detach() -> void:
	if is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid.blade_walls.erase(self)
	_mirror = false


func retire() -> void:
	_detach()
	super()
