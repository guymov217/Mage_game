extends "res://scripts/duel/pairs/seed_bed.gd"
## Seed, flame, ash, shoot. The ground remembers a footprint, never a
## target. The first pulse can push its own victim out of the snare.
const Art := preload("res://scripts/duel/pairs/regrowth_art.gd")
var beds := []
var pods := []
var reply := {}
var fired := false
var withered := false
var trail_at := 0.0


func start() -> void:
	# Every ending can leave a patch or a trail.
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.POD, "sparks":[Art.WHITE, Art.HOT], "light":Art.LIME, "n":10}


func _burn(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> bool:
	if not eligible(f) or Suture.friendly(self, f) or not is_instance_valid(p):
		return false
	if Wet.wet(self, f):
		cue("steam_hiss", at)
		note("doused")
		return false
	if not impact(f, p, at, d, Art.mark(), false):
		return false
	singe(p, at)
	note("flare", f)
	return true


## An ash bed has one fuse. Steering a Beam back over it cannot buy
## a reset, a stack or unlimited glowing ground.
func _sow(at: Vector3, r: float, kind := "pod") -> bool:
	if not at.is_finite() or beds.size() >= int(cfg.max_seeds):
		return false
	if home.soaked(at):
		note("doused")
		return false
	for q: Dictionary in beds:
		if (q.at as Vector3).distance_to(at) < minf(float(q.r), r) * 0.78:
			return false
	beds.append({"at":at, "r":r, "kind":kind, "born":age, "due":age + Tuning.f("combo.life_fire.sprout_s"), "sprouted":false})
	home.scar.mark(at, r * 0.41, "char")
	note("ash", at)
	return true


func _sprout(q: Dictionary, bodies: Array) -> void:
	q.sprouted = true
	for f: Fighter in bodies:
		if on_bed(f, q.at, float(q.r)) and not Suture.friendly(self, f):
			bind_legs(f, Tuning.f("life.grip_s"), Art.knot(), false)
	if age > trail_at:
		cue("root_burst", q.at)
		trail_at = age + 0.12
	splash(q.at, UP, 5, 1.76, 0.055, Art.POD, 0.55)
	note("sprouted", q.at)


func _soil() -> void:
	var due := []
	for q: Dictionary in beds.duplicate():
		if q.sprouted:
			if age >= float(q.due) + float(cfg.shoot_s):
				beds.erase(q)
		elif age >= float(q.due):
			if home.soaked(q.at):
				beds.erase(q)
				note("doused")
			else:
				due.append(q)
	if due.is_empty():
		return
	var bodies := others()
	for q: Dictionary in due:
		_sprout(q, bodies)


func bolt() -> void:
	fly("life", _land, _seed)


func _seed(t: float, speed: float) -> Array:
	return Art.ball(t, speed, withered)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if p.has_meta(&"quenched"):
		cue("steam_hiss", hit.at)
		return
	var f: Fighter = hit.get("fighter")
	if withered:
		# Only the brittle husk reaches him. The living seed is gone.
		splash(hit.at, UP, 5, 0.95, 0.044, Art.EMBER, 0.4)
		if eligible(f) and not Suture.friendly(self, f) and not Wet.wet(self, f) and not warded(f, hit.dir, hit.at, "life"):
			singe(hit.part, hit.at)
		note("husk")
		return
	var foot := ground(hit.at + hit.normal * 0.13)
	if is_instance_valid(f):
		if not Suture.friendly(self, f) and not _burn(f, hit.part, hit.at, hit.dir):
			return
		if Wet.wet(self, f):
			return
	else:
		kindle(hit)
		if foot.is_finite() and not home.soaked(foot):
			for item: Array in near(foot + UP * 0.43, float(cfg.seed_m)):
				var q: VoxelPart = item[2]
				_burn(item[0], q, q.global_position, hit.dir)
	_sow(foot, float(cfg.seed_m))
	splash(hit.at, UP, 13, 2.9, 0.061, Art.EMBER, 0.8)
	cue("wildfire_catch", hit.at)


func _fans(cone: bool) -> void:
	var a := feet_point()
	var dir := flat_aim()
	var r := float(cfg.burst_m if cone else cfg.nova_m)
	var spread := deg_to_rad(float(cfg.half_deg))
	for item: Array in near(a + UP * 0.78, r):
		var p: VoxelPart = item[2]
		var way := (p.global_position - a).slide(UP).normalized()
		if not cone or way.dot(dir) >= cos(spread):
			_burn(item[0], p, p.global_position, way)
	if cone:
		for rank in 3:
			for i in (rank + 3):
				var ray := dir.rotated(UP, lerpf(-spread, spread, float(i) / (rank + 2)))
				var foot := ground(a + ray * (1.05 + 1.22 * rank))
				if foot.is_finite() and sees(a + UP * 0.42, foot + UP * 0.42):
					_sow(foot, 0.93, "fan")
	else:
		for foot: Vector3 in ring(11, r * 0.68, a):
			_sow(foot, 1.22, "ring")
	cue("wildfire_catch", a)


func nova() -> void:
	_fans(false)


func burst() -> void:
	_fans(true)


func _lash(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < beat_at:
		return
	beat_at = age + float(cfg.beat_s)
	var stop_short := false
	if not jet.hit.is_empty():
		var f: Fighter = jet.hit.get("fighter")
		if is_instance_valid(f):
			if not struck.has(f.get_instance_id()):
				_burn(f, jet.hit.part, jet.to, jet.dir)
			stop_short = blocked.has(f.get_instance_id()) or Wet.wet(self, f)
		elif not jet.hit.is_empty() and not fired:
			kindle(jet.hit)
			fired = true
	var a: Vector3 = jet.from
	var b: Vector3 = jet.to
	var n := ceili((b - a).slide(UP).length())
	var ray := a.direction_to(b)
	for i in n:
		var v := a.lerp(b, float(i + 1) / n)
		if stop_short and v.distance_to(b) < float(cfg.trail_m) * 1.6:
			continue
		var at := ground(v - ray * 0.079, 2.65)
		if at.is_finite() and sees(v - ray * 0.079, at + UP * 0.14):
			_sow(at, float(cfg.trail_m), "lash")


func wall() -> void:
	for at: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		pods.append({"at":at, "r":float(cfg.gate_m), "kind":"hedge"})


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		pods.append({"at":at, "r":float(cfg.raise_m), "kind":"tree"})
		cue("root_creep", at)


func _hedge() -> void:
	if pods.is_empty() or age < float(cfg.arm_s) or age < scan_at:
		return
	scan_at = age + float(cfg.scan_s)
	var bodies := others()
	for q: Dictionary in pods.duplicate():
		if home.soaked(q.at):
			pods.erase(q)
			note("doused")
			continue
		if not fired:
			_sow(q.at, float(q.r), q.kind)
		for f: Fighter in bodies:
			if struck.has(f.get_instance_id()) or not on_bed(f, q.at, float(q.r)):
				continue
			var p := leg(f)
			_burn(f, p, p.global_position, flat_aim())
	if not fired:
		cue("wildfire_catch", pods[0].at if not pods.is_empty() else ev.lock_point)
		fired = true
	if age >= float(cfg.arm_s) + float(cfg.hedge_s):
		pods.clear()


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func _trigger() -> void:
	var f := intruder()
	if f == null:
		return
	var p := leg(f)
	if _burn(f, p, p.global_position, flat_aim()):
		_sow(trap.at, float(trap.r), "trap")
		cue("wildfire_catch", trap.at)
	trap = {}


func imbue() -> void:
	set_coat(_shed)


func _shed(h: HitEvent, _part: VoxelPart) -> void:
	coat = 0.0
	reply = coat_hit(h, source.torso.global_position)
	note("shed")


func _answer() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		coat = 0.0
		reply = coat_grab(source.grabbed_by, source.torso.global_position)
		note("shed")
	if reply.is_empty():
		return
	var a: Vector3 = reply.at
	for item: Array in near(a, float(cfg.grab_m)):
		var f: Fighter = item[0]
		if not coat_from(f, reply) or Suture.friendly(self, f):
			continue
		var p := leg(f)
		if is_instance_valid(p) and _burn(f, p, p.global_position, a.direction_to(p.global_position)):
			_sow(ground(p.global_position), float(cfg.seed_m), "coat")
			note("backfire", f)
		break
	splash(a, UP, 8, 2.6, 0.057, Art.EMBER, 0.71)
	reply = {}


func work(dt: float) -> void:
	roots_step(dt)
	if retired:
		pods.clear()
		beds.clear()
		reply = {}
		return
	help_in_flight(_land)
	if held >= 0.0:
		_lash(dt)
	if not trap.is_empty():
		_trigger()
	if coat > 0.0 or not reply.is_empty():
		_answer()
	_hedge()
	_soil()


func flame(at: Vector3, r: float) -> void:
	super(at, r)
	if withered:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.mass_kg *= 0.18
			withered = true
			splash(p.pos, UP, 8, 1.43, 0.052, Art.EMBER, 0.67)
			note("withered")
			cue("wildfire_catch", p.pos)
			break


func water(at: Vector3, r: float) -> void:
	var quenched := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius:
			p.set_meta(&"quenched", true)
			p.state = SolidPieces.GONE
			quenched = true
	for q: Dictionary in pods.duplicate():
		if near_flat(q.at, at, r):
			pods.erase(q)
			quenched = true
	for q: Dictionary in beds.duplicate():
		if not q.sprouted and near_flat(q.at, at, r):
			beds.erase(q)
			quenched = true
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap = {}
		quenched = true
	if coat > 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		coat = 0.0
		quenched = true
	if quenched:
		note("doused")
		cue("steam_hiss", at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for q: Dictionary in pods + beds:
		if not q.get("sprouted", false) and near_flat(q.at, at, float(q.r)):
			return q.at
	return Vector3.INF


func busy() -> bool:
	return not (grips.is_empty() and reply.is_empty() and pods.is_empty() and beds.is_empty())


func paint(out: Array) -> void:
	Art.draw(self, out)


func glows() -> Array:
	var lights := []
	for q: Dictionary in beds:
		if lights.size() >= 2:
			break
		if q.sprouted or age - float(q.born) < 0.33:
			lights.append({"at":q.at + UP * 0.43, "c":Art.LIME if q.sprouted else Art.HOT, "e":0.59, "r":2.29})
	return lights
