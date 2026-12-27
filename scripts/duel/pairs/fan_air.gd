extends RefCounted
## A fan samples all live matter once per beat. A point in overlapping
## leaves gets the strongest breath, not a separate impulse per blade.
const Mist := preload("res://scripts/duel/pairs/steam.gd")
const AirWindow := preload("res://scripts/duel/pairs/clean_air_window.gd")
const UP := Vector3.UP
const BANKS := ["rolling_smoke", "smolder"]
var carried := {}


## Only the caller's two supplied positions. Never look up the target
## slot, pose, eyes or input. Dark spells and psychic masks are not fog.
static func haze(home: Node, eye: Vector3, last_seen: Vector3) -> bool:
	if not eye.is_finite() or not last_seen.is_finite():
		return false
	if is_instance_valid(home.court.matter) and home.court.matter.obscures(eye, last_seen):
		return true
	for other: Variant in home.casts:
		if not is_instance_valid(other) or other.retired or other.is_queued_for_deletion():
			continue
		var id := (other.get_script() as Script).resource_path.get_file().get_basename()
		if (id in BANKS or id in ["sandblast", "steam_cloud", "steam_vents"]) and other.obscures(eye, last_seen):
			return true
	return false


## A finite downstream sector. Cover blocks the actual path from the
## moving leaf tip. No samples are placed behind the stalk.
static func flow(c: Node, point: Vector3) -> Vector3:
	var best := Vector3.ZERO
	for q: Dictionary in c.leaves:
		if c.age < q.arm:
			continue
		var a: Vector3 = q.eye
		var dir: Vector3 = q.dir
		var offset := point - a
		var down := offset.dot(dir)
		if down < 0.0 or down > float(q.reach):
			continue
		var width := 0.33 + down * tan(deg_to_rad(float(c.cfg.sector_deg)))
		if absf(offset.y) > minf(1.37, 0.72 + width * 0.45) or absf(offset.dot(dir.cross(UP))) > width:
			continue
		var k := 1.0 - 0.49 * down / float(q.reach)
		if k * k > best.length_squared() and c.sees(a, point):
			best = dir * k
	return best


func _drift(c: Node, dt: float) -> void:
	for f: Fighter in c.others():
		if not c.eligible(f) or (not f is Creature and (c.friend(f) or not f.in_air())):
			continue
		if f is Creature and ((f as Creature).boss or c.afloat(f).is_empty()):
			continue
		var body := f.torso
		if not is_instance_valid(body) or absf(body.linear_velocity.y) > 2.4:
			continue
		var wind := flow(c, body.global_position)
		if wind.is_zero_approx() or DuelWard.covers(f, wind.normalized()):
			continue
		var ceiling := float(c.cfg.drift_mps)
		var left := ceiling - float(carried.get(f.get_instance_id(), 0.0))
		var dir := wind.normalized()
		var dv := minf(left, ceiling - body.linear_velocity.dot(dir))
		if dv <= 0.0 or not c.ground(body.global_position + dir * 0.92, 4.0).is_finite():
			continue
		dv = minf(dv, Tuning.f("combo.life_air.breeze_push") * wind.length() * dt)
		if c.carry(f, body.linear_velocity.slide(UP) + dir * dv, dv / dt, dt):
			carried[f.get_instance_id()] = ceiling - left + dv
			if not c.told.has("drift"):
				c.note("drift", f)
	for p: SolidPieces.Piece in c.court.solid.live():
		if not p.in_flight() or p.ward_hit or p.mass_kg > float(c.cfg.mass_kg) or (p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair") == c):
			continue
		var air := flow(c, p.pos)
		if air.is_zero_approx():
			continue
		var gain := minf(3.2 - p.vel.dot(air.normalized()), 4.65 * dt * air.length())
		if gain > 0.0:
			p.vel += air.normalized() * gain
			if not c.told.has("flutter"):
				c.note("flutter", p.pos)


## Preserve height and move out of the channel. If the sides are
## blocked, curl downstream. A sealed corner simply disperses the puff.
static func _edge(c: Node, a: Vector3, wind: Vector3, r: float, seed_: int) -> Vector3:
	var d := wind.normalized()
	var side := d.cross(UP) * (1.0 if seed_ % 2 else -1.0)
	for sign_: float in [1.0, -1.0, 0.0]:
		var b := a + d * 0.82 + side * (0.78 + r) * sign_
		if c.sees(a, b):
			return b
	return a


func _mist(c: Node, mist: Mist) -> int:
	var n := 0
	for p: Dictionary in mist.parcels:
		var air := flow(c, p.at)
		if air.is_zero_approx():
			continue
		var b := _edge(c, p.at, air, float(p.r), int(p.n))
		if b.is_equal_approx(p.at):
			p.t = p.life
		else:
			p.at = b
			p.vel = UP * float(p.vel.y) + air * 0.93
		n += 1
	return n


func _haze(c: Node) -> int:
	var n := 0
	if is_instance_valid(c.court.matter):
		for v: Dictionary in c.court.matter.clouds:
			var wind := flow(c, v.centre)
			if wind.is_zero_approx():
				continue
			var b := _edge(c, v.centre, wind, float(v.radius), int(v.get("id", 0)))
			if b.is_equal_approx(v.centre):
				v.t = v.life
				v.density = 0.0
			else:
				if v.has("origin"):
					v.origin += b - (v.centre as Vector3)
				v.centre = b
			n += 1
	if is_instance_valid(c.home.scar):
		for p: Dictionary in c.home.scar.plumes:
			var at: Vector3 = p.at + UP * 0.84
			var wind := flow(c, at)
			if not wind.is_zero_approx():
				p.at += _edge(c, at, wind, float(p.r), int(p.seed)) - at
				n += 1
	return n


func _volumes(c: Node) -> int:
	var n := _haze(c)
	var sand := []
	for other: Node in c.home._alive():
		for child: Node in other.get_children():
			if child is Mist:
				n += _mist(c, child)
		if other == c or other.retired:
			continue
		if other.has_method(&"clear_air_window"):
			sand.append(other)
		var id := (other.get_script() as Script).resource_path.get_file().get_basename()
		if id in BANKS:
			for q: Dictionary in other.banks:
				var mid: Vector3 = q.at + UP * 0.73
				var air := flow(c, mid)
				if not air.is_zero_approx():
					other.gust(mid - air * 0.28, 0.33)
					n += 1
					break
	# Dust curtains and older mixed fields have native local openings.
	# Stop the line at the very first obstruction.
	var spells: Node = c.court.get_node_or_null("DuelSpells")
	if not sand.is_empty() or (is_instance_valid(spells) and spells.get_child_count() > 0):
		for q: Dictionary in c.leaves:
			if c.age < q.arm:
				continue
			var a: Vector3 = q.eye
			for i in 4:
				var b: Vector3 = a + q.dir * float(q.reach) * (i + 0.64) / 4.0
				if not c.sees(a, b):
					break
				var r := 0.46 + 0.147 * i
				n += AirWindow._mixed(c, b, r)
				for other: Node in sand:
					var key := str(c.cast_id) + "/leaf/" + str(q.n) + "/" + str(i)
					if other.clear_air_window(key, b, r, 1.35 * float(c.cfg.haze_s)):
						n += 1
	return n


func fan(c: Node, dt: float, turn: bool) -> void:
	if c.leaves.is_empty() or dt <= 0.0:
		return
	_drift(c, dt)
	if turn:
		var n := _volumes(c)
		if n > 0 and not c.told.has("cleared"):
			c.note("cleared", n)
