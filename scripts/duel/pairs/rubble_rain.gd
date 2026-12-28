extends "res://scripts/duel/pairs/door_cast.gd"
const Loose := preload("res://scripts/duel/pairs/portal_cargo.gd")
const Stone := preload("res://scripts/duel/pairs/crater_stone.gd")
var rocks := []
var substrates := {}
var passed_pieces := {}
var _rained := {}


func exit_vector(_at: Vector3) -> Vector3:
	return UP * Tuning.f("space.drop_height_m")


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r and not p.has_meta(&"bent_stone"):
			var side := -1.0 if p.vel.cross(UP).dot(at - p.pos) > 0.0 else 1.0
			p.vel = p.vel.rotated(UP, side * deg_to_rad(float(cfg.air_deg)))
			p.set_meta(&"bent_stone", true)
			note("deflected", p.id)


func burst() -> void:
	# The common inlet at the caster's feet feeds a ring of outlets.
	for p: Vector3 in ring(5, float(cfg.ring_m)):
		_point(p, float(cfg.burst_m), 0.72, 0.14)


func _build(q: Dictionary) -> void:
	# A cast wall or pillar contributes its own breakaway cap. On the
	# ordinary floor there is no generated ammunition.
	var raise_ := spec.form == "raise"
	var base := ground(q.at - q.axis * (0.94 if raise_ else 0.72))
	if not base.is_finite() or not sees(q.at + UP * 0.33, base + UP * 0.33):
		return
	var span := Vector3(0.48, 1.41, 0.51) if raise_ else Vector3(0.78, 0.73, 0.34)
	var b := Stone.deposit(self, base, span, 9.4, Vector3.ZERO, raise_)
	if b == null:
		return
	passed_pieces[b.get_instance_id()] = true
	q["wall"] = b
	q.inlet = ground(q.at - q.axis * 0.24)
	if not q.inlet.is_finite():
		q.inlet = q.at
	var at := ground(q.inlet + q.axis.cross(UP) * 0.56)
	if at.is_finite():
		var cap := Stone.deposit(self, at, Vector3(0.18, 0.16, 0.17), 0.79, Vector3.ZERO)
		if cap != null:
			note("cap", cap)


func unfold(q: Dictionary) -> void:
	q["inlet"] = feet_point() if spec.form == "burst" else q.at
	q["stop"] = age + Tuning.f("combo.rubble_rain.duration_s")
	q["end"] = float(q.stop) + 1.4
	q["opening"] = age + float(cfg.delay_s)
	var best := float(q.r)
	var centre: Vector3 = q.at
	if spec.form != "bolt":
		for f: Fighter in others():
			if not eligible(f, q.single) or struck.has(f.get_instance_id()) or flat_gap(f, q.at) > float(q.r):
				continue
			var from: Vector3 = q.at + UP * 0.68
			var p := brushes(f, from, float(q.r) + 1.1) if f is Creature else f.torso
			if not is_instance_valid(p) or not sees(from, p.global_position):
				continue
			var at := skin_at(f, from) if f is Creature else p.global_position
			var d := (at - from).slide(UP).normalized()
			if d.is_zero_approx():
				d = flat_aim()
			if _impact(f, p, at, d, q.k, false) and flat_gap(f, q.at) <= best:
				var below := ground(f.torso.global_position)
				if below.is_finite():
					centre = below
					best = flat_gap(f, q.at)
	q.exit = centre + UP * Tuning.f("space.drop_height_m")
	if spec.form == "burst":
		home.scar.mark(q.inlet, 0.66, "soil")
	else:
		Stone.impact(self, q)
	if spec.form in ["wall", "raise"]:
		_build(q)
	if not sees(q.exit, centre + UP * 0.44):
		finish(q)
		note("roof", centre)
		return
	splash(q.inlet + UP * 0.08, UP, 8, 1.83, 0.071, Lip.ORE, 0.44)
	cue("rock_knock", q.inlet)
	note("hopper", q.inlet)


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	if read and age >= float(q.opening) and age < float(q.stop):
		Loose.draw(self, q, q.inlet, float(cfg.rock_m))
	Loose.step(self, q, dt)
	if age >= float(q.stop) and q.stock.is_empty():
		finish(q)


func rain_impact(q: Dictionary, e: Dictionary, p: VoxelPart, at: Vector3) -> void:
	var f := p.fighter as Fighter
	if not is_instance_valid(f) or not eligible(f, q.single) or p.severed or p.missing or p.freeze:
		return
	var id := f.get_instance_id()
	if int(_rained.get(id, 0)) >= 3:
		return
	# Momentum comes from the real falling piece. Leftover cast allowance
	# caps the shower. Only the first crossing of each stone can count.
	var j := minf(left_for(f), minf(float(e.mass) * float(e.speed), budget * float(cfg.fall_k)))
	var h := blow(f, p, at, Vector3.DOWN, j, "earth")
	if h == null:
		return
	h.mass_kg = float(e.mass)
	h.velocity = Vector3.DOWN * minf(float(e.speed), j / maxf(0.001, h.mass_kg))
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"falling_piece", e.body.get_instance_id())
	eats(h, 0.029)
	_rained[id] = int(_rained.get(id, 0)) + 1
	if int(_rained[id]) == 1 and not told.has("pressure"):
		pay_off(f, Vector3.DOWN, 0.0, Lip.mark(false), "earth")
	splash(at, UP, 5, 1.05, 0.045, Lip.ORE, 0.35)
	cue("rock_knock", at)
	note("patter", p)


func near_door(q: Dictionary, at: Vector3, r: float) -> bool:
	return super(q, at, r) or (q.has("inlet") and q.inlet.distance_to(at) <= r + 0.86)


func closed(q: Dictionary) -> void:
	Loose.close(self, q)


# A split lintel and three hanging wedges preview the direction of
# the stone fall. These marks do not add physical ammunition.
func _hanging_stone(out: Array, q: Dictionary) -> void:
	var across: Vector3 = q.axis.cross(UP)
	var progress := clampf((age - float(q.born)) / maxf(0.01, float(q.due) - float(q.born)), 0.0, 1.0)
	var top: Vector3 = q.exit - UP * 0.14
	for i in 7:
		var d := i - 3
		var at := top + across * (d * 0.161) - UP * (0.074 * absi(d))
		var crack := 0.05 if d == 0 else 0.0
		out.append(VoxelShape.cube(at + UP * crack, 0.175, Lip.ORE[1 + (i % 2)], 0.28))
		out.append(VoxelShape.cube(at + UP * (0.126 + crack), 0.094, Lip.ORE[3], 0.69))
	for column: int in [-1, 0, 1]:
		var foot := top + across * (column * 0.35)
		var fall := (0.16 + 0.35 * progress * progress) if column == 0 else 0.34
		for i in 4:
			var at := foot - UP * (fall + i * 0.141)
			out.append(VoxelShape.cube(at, 0.2 - i * 0.031, Lip.ORE[1 + i], 0.23 + i * 0.15))


func details(out: Array) -> void:
	for mark: Dictionary in marks:
		_hanging_stone(out, mark)
	for q: Dictionary in fields:
		var t := age - float(q.t)
		if age < float(q.stop):
			Lip.lip(out, q.inlet + UP * 0.064, UP, 0.69, t, 1.0)
			Lip.lip(out, q.exit, Vector3.DOWN, 0.52, -t, 1.0)
			for j in 15:
				var d := Vector3.RIGHT.rotated(UP, j * 2.399)
				var u := fposmod(float(j) * 0.17 + t * 1.83, 1.0)
				var a: Vector3 = q.inlet + UP * 0.087 + d * (0.57 - 0.48 * u)
				out.append(VoxelShape.cube(a, 0.126 - u * 0.093, Lip.ORE[j % 4], 0.48))
				var b: Vector3 = q.exit + d * 0.41 - UP * u * 0.47
				out.append(VoxelShape.cube(b, 0.046, Lip.JADE, 0.96))
		for e: Dictionary in q.stock:
			if e.air:
				for i in 4:
					out.append(VoxelShape.cube(e.where + UP * (i * 0.071 + 0.11), 0.051 - 0.008 * i, Lip.ORE[4 - i], 1.27))
