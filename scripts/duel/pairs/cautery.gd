extends "res://scripts/duel/pairs/seed_bed.gd"
## Heat travels by contact. A warm ally loses the bleed and pays for
## every seal. A foe gets the same treatment along with a short grip.
const Art := preload("res://scripts/duel/pairs/cautery_art.gd")
var hedge := []
var stitches := []
var curls := []
var warmed := {}
var next_stitch := 0.0
var coat_dirty := false


func release_look() -> Dictionary:
	return {"chunks":Art.FLARE, "sparks":[Art.LEAF, Art.GOLD], "light":Art.HOT, "n":11}


func _seal(f: Fighter, at: Vector3, single := false) -> void:
	if not Suture.has_wound(f):
		return
	var cuts := Suture.wounds(f, at)
	if Wet.wet(self, f):
		if not told.has("wet"):
			note("wet", f)
			cue("steam_hiss", at)
		return
	var n := 0
	for p: VoxelPart in cuts:
		Suture.extract(p)
		if not Suture.close(p):
			continue
		var lp: Vector3 = p.drips.back().lp if not p.drips.is_empty() else p.to_local(at)
		var point := p.to_global(lp.clamp(-p.half_ext, p.half_ext))
		singe(p, point)
		stitches.append({"part":p, "lp":p.to_local(point), "born":age})
		splash(point, UP, 4, 1.1, 0.037, Art.FLARE, 0.65)
		n += 1
		if single:
			break
	if n > 0:
		note("sealed", int(told.get("sealed", 0)) + n)
		cue("brand_sizzle", at)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, torch := false) -> void:
	if not eligible(f) or not is_instance_valid(p):
		return
	if Suture.friendly(self, f):
		_seal(f, at, torch)
		if not warmed.has(f.get_instance_id()) and not Wet.wet(self, f):
			warmed[f.get_instance_id()] = true
			if spec.form == "wall":
				singe(p, at)
			note("help", f)
		return
	var dry := not Wet.wet(self, f)
	if not impact(f, p, at, dir, Art.mark(), dry):
		return
	if dry:
		_seal(f, at)
		var span := Tuning.f("life.grip_s") * Tuning.f("combo.payload_share")
		bind_legs(f, span, Art.knot(), true)
	else:
		cue("steam_hiss", at)
		note("wet", f)


func bolt() -> void:
	fly("fire", _land, Art.ball)
	cue("wildfire_catch", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if p.has_meta(&"doused"):
		cue("steam_hiss", hit.at)
		return
	if hit.get("fighter") != null:
		_touch(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		kindle(hit)
		# A missed shot has a short low splash at the actual contact.
		var a: Vector3 = hit.at + hit.normal * 0.09
		for item: Array in near(a, 1.08):
			_touch(item[0], item[2], (item[2] as VoxelPart).global_position, hit.dir)
		_bloom(a, flat_aim(), 1.05, false)
	splash(hit.at, UP, 12, 2.8, 0.067, Art.FLARE, 0.6)


func _bloom(at: Vector3, forward: Vector3, r: float, cone: bool) -> void:
	var spread := deg_to_rad(float(cfg.half_deg)) if cone else PI
	var count := 6 if cone else 11
	for i in count:
		var u := float(i) / (count - 1 if cone else count)
		var dir := forward.rotated(UP, lerpf(-spread, spread, u))
		var foot := ground(at + dir * r * 0.85)
		if foot.is_finite() and sees(at + UP * 0.27, foot + UP * 0.27):
			curls.append({"a":at, "b":foot, "born":age})


func _fan(cone: bool) -> void:
	var at := feet_point()
	var r := float(cfg.burst_m if cone else cfg.nova_m)
	_bloom(at, flat_aim(), r, cone)
	for item: Array in near(at + UP * 0.82, r):
		var p: VoxelPart = item[2]
		var dir := (p.global_position - at).slide(UP).normalized()
		if cone and dir.dot(flat_aim()) < cos(deg_to_rad(float(cfg.half_deg))):
			continue
		_touch(item[0], p, p.global_position, dir)
	cue("root_burst", at)


func burst() -> void:
	_fan(true)


func nova() -> void:
	_fan(false)


func wall() -> void:
	lasting = true
	for at: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		hedge.append({"at":at, "r":float(cfg.gate_m), "tall":false})


func raise() -> void:
	lasting = true
	var at := spot_ahead()
	if at.is_finite():
		hedge.append({"at":at, "r":float(cfg.raise_m), "tall":true})
		cue("root_creep", at)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	lasting = true
	set_coat(_shed)
	_seal(source, source.torso.global_position)


func _shed(_h: HitEvent, _part: VoxelPart) -> void:
	# The queue finishes opening the wound before we bind the cut.
	coat_dirty = true
	note("shed")


func _torch(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or jet.hit.is_empty() or age < beat_at:
		return
	beat_at = age + float(cfg.beat_s)
	if jet.hit.get("fighter") != null:
		_touch(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, true)
	else:
		kindle(jet.hit)


func _garden() -> void:
	if not trap.is_empty():
		var f := intruder()
		if f != null:
			var p := leg(f)
			_touch(f, p, p.global_position, flat_aim())
			_bloom(trap.at, flat_aim(), float(trap.r), false)
			trap = {}
	if hedge.is_empty() or age < float(cfg.arm_s) or age < scan_at:
		return
	scan_at = age + float(cfg.scan_s)
	var bodies := others()
	var seen := {}
	for q: Dictionary in hedge.duplicate():
		if home.soaked(q.at):
			hedge.erase(q)
			continue
		for f: Fighter in bodies:
			if seen.has(f.get_instance_id()) or struck.has(f.get_instance_id()) or not on_bed(f, q.at, float(q.r)):
				continue
			var p := leg(f)
			if q.tall:
				curls.append({"a":q.at, "b":p.global_position, "born":age})
			_touch(f, p, p.global_position, flat_aim())
			seen[f.get_instance_id()] = true


func work(dt: float) -> void:
	roots_step(dt)
	stitches = stitches.filter(func(q): return age - float(q.born) < 0.62 and is_instance_valid(q.part))
	curls = curls.filter(func(q): return age - float(q.born) < 0.46)
	if retired or age > minf(float(cfg.hedge_s), spec.duration_s):
		hedge.clear()
	if retired:
		return
	help_in_flight(_land)
	if held >= 0.0:
		_torch(dt)
	_garden()
	if coat > 0.0 and (coat_dirty or age >= next_stitch):
		coat_dirty = false
		next_stitch = age + float(cfg.scan_s)
		_seal(source, source.torso.global_position)


func water(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"doused") and p.pos.distance_to(at) < r + p.radius:
			p.set_meta(&"doused", true)
			var side := p.vel.normalized().cross(UP)
			p.vel = (p.vel.normalized() + side * (1.4 if (p.pos - at).dot(side) >= 0.0 else -1.4)).normalized() * p.vel.length() * 0.62
			note("deflected")
			cue("steam_hiss", p.pos)
	for q: Dictionary in hedge.duplicate():
		if near_flat(q.at, at, r):
			hedge.erase(q)
			note("doused")
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap = {}
		note("doused")
	if coat > 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		coat = 0.0
		note("doused")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for q: Dictionary in hedge:
		if near_flat(q.at, at, float(q.r)):
			return q.at
	return Vector3.INF


func busy() -> bool:
	return not (grips.is_empty() and stitches.is_empty() and curls.is_empty() and hedge.is_empty())


func paint(out: Array) -> void:
	Art.draw(self, out)


func glows() -> Array:
	var lamps := []
	for q: Dictionary in hedge.slice(0, 1):
		lamps.append({"at":q.at + UP * 0.61, "c":Art.HOT, "e":0.68, "r":2.7})
	for knot: Grip in grips.slice(0, 2):
		if is_instance_valid(knot) and not knot.done:
			lamps.append({"at":knot.anchor + UP * 0.35, "c":Art.HOT, "e":0.54, "r":1.9})
	return lamps
