extends "res://scripts/duel/pairs/door_cast.gd"
## The mirror is a real RoomWater patch. Taking, drying or freezing the
## water closes that mouth. Entering another pool can't earn a second trip.
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Loose := preload("res://scripts/duel/pairs/portal_cargo.gd")
var passed_pieces := {}
var trips := []
var crossed := {}


func exit_vector(_at: Vector3) -> Vector3:
	return UP * Tuning.f("space.drop_height_m")


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if not eligible(f) or warded(f, hit.dir, hit.at, "water"):
			return
		var floor_at := ground(f.torso.global_position)
		if floor_at.is_finite() and sees(hit.at, floor_at + UP * 0.15):
			_point(floor_at, float(cfg.bolt_m), 1.0)
			if not marks.is_empty():
				marks.back()["direct"] = {"f":f, "p":hit.part, "at":hit.at, "d":hit.dir}
		else:
			_impact(f, hit.part, hit.at, hit.dir, 1.0, false)
		return
	var at := ground(hit.at + hit.normal * 0.08)
	if at.is_finite() and sees(hit.at + hit.normal * 0.08, at + UP * 0.064):
		_point(at, float(cfg.bolt_m), 1.0)


func unfold(q: Dictionary) -> void:
	var duration := float(cfg.span_s) * Tuning.f("combo.payload_share")
	var patch: Dictionary = home.water_floor.lay(q.at, minf(1.23, float(q.r)), duration)
	q["patch"] = patch
	q["end"] = age + duration
	q["passes"] = 0
	q["tall"] = spec.form in ["wall", "raise"]
	if q.has("direct"):
		var shot: Dictionary = q.direct
		if is_instance_valid(shot.f):
			_enter(q, shot.f, shot.p, shot.at, shot.d)
	if patch.is_empty():
		finish(q)
		return
	home.touch("water", "", q.at, 0.0, ev.tip, self, source.slot)
	note("mirror", q.at)
	cue("bubble_out", q.at)
	_cross(q)


func _enter(q: Dictionary, f: Fighter, part: VoxelPart, at: Vector3, d: Vector3) -> void:
	var id := f.get_instance_id()
	if not eligible(f, q.single) or crossed.has(id) or not is_instance_valid(part) or part.severed or part.missing:
		return
	if warded(f, d, at, "water"):
		return
	crossed[id] = true
	var travelling := false
	if not q.patch.is_empty() and q.passes < mini(2, int(Tuning.value("lab.freefall").pass_limit)) and flat_gap(f, q.at) <= float(q.patch.r) + 0.11:
		# Resolve the contact at its original height before a single
		# vertical transfer, then shift the queued point by the same rise.
		var a := Trip.begin(self, f, q.at, float(q.patch.r) + 0.11)
		if not a.is_empty():
			a["door"] = q
			trips.append(a)
			q.passes += 1
			travelling = true
			at += UP * Tuning.f("space.drop_height_m")
	var speed := 0.24 if travelling else float(cfg.push_mps)
	deliver(f, part, at, d.normalized(), flat_aim(), q.k, speed)


func _cross(q: Dictionary) -> void:
	for f: Fighter in others():
		if crossed.has(f.get_instance_id()) or not eligible(f, q.single) or f.in_air() or flat_gap(f, q.at) > float(q.r):
			continue
		var a: Vector3 = q.at + UP * 0.86
		var p := brushes(f, a, float(q.r) + 0.93) if f is Creature else f.torso
		if is_instance_valid(p) and sees(a, p.global_position) and absf(p.global_position.y - a.y) < 1.75:
			_enter(q, f, p, skin_at(f, a) if f is Creature else p.global_position, flat_aim())


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	if read:
		if q.patch.is_empty() or not home.water_floor.pools.has(q.patch) or q.patch.chill > 0.0:
			finish(q)
			return
		_cross(q)
		Loose.draw(self, q, q.at, float(q.patch.r))
	Loose.step(self, q, dt)


func after(dt: float) -> void:
	for a: Dictionary in trips.duplicate():
		var status := Trip.step(self, a, dt)
		if status == "":
			continue
		trips.erase(a)
		if status != "landed" or not eligible(a.f):
			continue
		var f: Fighter = a.f
		var p := leg(f) if not f is Creature else brushes(f, a.foot + UP * 0.36, 1.67)
		if is_instance_valid(p) and not p.severed and not p.missing:
			var amount := Trip.fall_J(self, a, float(cfg.fall_k))
			var h := blow(f, p, p.global_position, Vector3.DOWN, amount, "water")
			if h != null:
				h.set_meta(&"school_trial", true)
				h.set_meta(&"bone_safe", true)
				eats(h, 0.032)
				wet_body(f, p, h.point)
				note("landing", f.get_instance_id())
		splash(a.foot + UP * 0.12, UP, 21, 2.71, 0.09, Lip.SEA, 0.85)
		cue("rain_blown", a.foot)


func _cut_trip(q: Dictionary) -> void:
	for a: Dictionary in trips.duplicate():
		if is_same(a.door, q):
			Trip.end(self, a)
			trips.erase(a)


func closed(q: Dictionary) -> void:
	_cut_trip(q)
	Loose.close(self, q)


func busy() -> bool:
	return super() or not trips.is_empty()


func cold(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"bent_jet") and p.pos.distance_to(at) <= r:
			p.vel = p.vel.rotated(UP, 0.84) * 0.61
			p.set_meta(&"bent_jet", true)
			note("deflected")
	for q: Dictionary in fields.duplicate():
		if near_door(q, at, r):
			q.patch.chill = 0.7
			finish(q)
			cue("ice_crack", q.at)
			note("frozen", q.at)


# A curling wave leads into the low entry. The opposite spell's
# shower starts overhead, so the two dangers read before either opens.
func _incoming_tide(out: Array, q: Dictionary) -> void:
	var across: Vector3 = q.axis.cross(UP)
	var progress := clampf((age - float(q.born)) / maxf(0.01, float(q.due) - float(q.born)), 0.0, 1.0)
	var base: Vector3 = q.at + UP * 0.082
	for i in 13:
		var u := i / 12.0
		var x := -0.61 + 1.09 * u - 0.41 * pow(u, 5.0)
		var height := (0.49 + progress * 0.36) * pow(u, 1.32) - 0.18 * pow(u, 10.0)
		var at: Vector3 = base + across * x + UP * height
		var width := 0.155 - 0.065 * u
		var tone := clampi(int(u * 4.8), 0, 4)
		out.append(VoxelShape.cube(at, width, Lip.SEA[tone], 0.52))
		if i >= 3 and i < 10:
			out.append(VoxelShape.cube(at - UP * width - q.axis * 0.045, width, Lip.SEA[tone-1], 0.29))
		if i>=9:
			var spray := fposmod(age * 1.74 + i * 0.31, 1.0)
			var foam: Vector3 = at - across * (0.38 * spray) + UP * (0.13 + 0.21 * sin(PI * spray) - 0.24 * spray)
			out.append(VoxelShape.cube(foam, 0.061, Lip.SALT, 0.92))


func details(out: Array) -> void:
	for mark: Dictionary in marks:
		_incoming_tide(out, mark)
	for q: Dictionary in fields:
		var a: Vector3 = q.at
		var r := minf(1.14, float(q.patch.r) * 0.88)
		var t := age - float(q.t)
		Lip.lip(out, a + UP * 0.062, UP, r, -t, 1.0)
		Lip.lip(out, q.exit, Vector3.DOWN, r * 0.69, t, 1.0)
		for j in 32:
			var u := fposmod(t * 0.89 + float(j) / 32.0, 1.0)
			var d := Vector3.RIGHT.rotated(UP, j * 2.4 + u * 1.21)
			var pos := a + d * r * sqrt(1.0 - u) + UP * 0.056
			out.append(VoxelShape.cube(pos, 0.16, Lip.SEA[3] if j % 5 == 0 else Lip.ABYSS, 0.56))
			if q.tall:
				var side: Vector3 = q.axis.cross(UP)
				var curtain := a + side * sin(j * 2.39) * r + UP * (1.0 - u) * (2.14 if spec.form == "raise" else 1.58)
				out.append(VoxelShape.cube(curtain, 0.16, Lip.SEA[2 + j % 3], 0.77))
			elif j % 3 == 0:
				out.append(VoxelShape.cube(q.exit + d * r * 0.39 - UP * (0.08 + u * u * 0.52), 0.065, Lip.SALT, 0.97))
	for a: Dictionary in trips:
		if not is_instance_valid(a.f):
			continue
		var centre: Vector3 = a.f.torso.global_position
		for j in 26:
			var d := Vector3.RIGHT.rotated(UP, age * 9.6 + j * 2.39)
			out.append(VoxelShape.cube(centre + d * 0.53 + UP * (j * 0.067 - 0.38), 0.09, Lip.SEA[j % 5], 1.02))
