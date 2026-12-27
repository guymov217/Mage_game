extends "res://scripts/duel/pairs/needle.gd"
## Actual RoomWater pools. Only the warm, exposed portion bends a low
## optical path. Frozen puddles still belong to the wet-floor system.
const Art := preload("res://scripts/duel/pairs/glare_art.gd")
var pools := []
var panels := []
var lift_deg := 0.0
var _height := 0.0
var _life := 0.0
var _radius := 0.0
var _step := Vector3.INF
var _probe := 0.0
var _reply := {}
var _wet := {}


func start() -> void:
	lasting = true
	lift_deg = Tuning.f("combo.mirage_puddle.bend_deg")
	_height = Tuning.f("combo.mirage_puddle.lift_height_m")
	_life = Tuning.f("combo.mirage_puddle.s")
	_radius = Tuning.f("spell.radius_m.bolt")
	add_to_group(&"pair_mirage")
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.WHITE, Art.SKY], "sparks":[Art.SUN, Art.TEAL], "light":Art.SUN, "n":12}


func _hot(e: Dictionary) -> bool:
	return age < float(e.end) and float(e.pool.left) > 0.0 and float(e.pool.chill) <= 0.0 and e.pool in home.water_floor.pools


func _pool(at: Vector3, k := 1.0, tall := false) -> void:
	if not bool(Tuning.value("combo.mirage_puddle")) or not at.is_finite():
		return
	var surface := ground(at + UP * 0.13, 6.0)
	if not surface.is_finite():
		return
	for e: Dictionary in pools:
		if surface.distance_to(e.at) <= _radius * 0.74 and _hot(e):
			return
	if pools.size() >= int(cfg.pool_cap):
		var old: Dictionary = pools.pop_front()
		old.pool.left = 0.0
	var r := minf(1.21, maxf(_radius * 0.73, _radius * k))
	var patch: Dictionary = home.water_floor.lay(surface + UP * 0.09, r, _life)
	if patch.is_empty():
		return
	pools.append({"pool":patch, "at":patch.at, "r":patch.r, "h":3.12 if tall else _height, "born":age, "end":age + _life})
	if not told.has("shimmer"):
		note("shimmer", surface)
		cue("steam_hiss", surface)


func _wet_body(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if not is_instance_valid(p) or p.severed or p.missing or _wet.has(p.get_instance_id()):
		return
	_wet[p.get_instance_id()] = true
	var wet := float(cfg.wet) * Tuning.f("combo.payload_share") * clampf(spec.power, 0.71, 1.2)
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, wet)
	if not f is Creature:
		ClothLayer.soak(f, p, at, wet)
	Contacts.wet(self, f, at)
	note("damp", p)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> bool:
	if f == source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return false
	if (not f is Creature and friend(f)) or warded(f, dir, at, "light"):
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "beam":
		return false
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.hit_k) * k)
	var hit := blow(f, p, at, dir, j, "light", "blunt", 0.2)
	if hit == null:
		return false
	hit.set_meta(&"school_trial", true)
	hit.set_meta(&"bone_safe", true)
	eats(hit, float(cfg.pit_m) * (1.0 if first else 0.36))
	if first:
		var d := dir.slide(UP).normalized()
		pay_off(f, flat_aim() if d.is_zero_approx() else d, float(cfg.recoil_mps) / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.mark("water"), "light")
	_wet_body(f, p, hit.point)
	return true


func focus(hit: Dictionary, at: Vector3, dir: Vector3, k: float) -> void:
	if hit.is_empty():
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		_touch(f, hit.part, at, dir, k)
	_pool(at - dir * 0.09, 1.0)


func _splash(a: Vector3, r: float) -> void:
	for item: Array in near(a, r):
		var p: VoxelPart = item[2]
		var d := a.direction_to(p.global_position)
		_touch(item[0], p, p.global_position, flat_aim() if d.is_zero_approx() else d, 1.0)


func nova() -> void:
	var a := feet_point()
	_splash(a + UP * 0.69, float(cfg.nova_m))
	for p: Vector3 in ring(7, 2.27, a):
		if sees(a + UP * 0.17, p + UP * 0.17):
			_pool(p, 2.22)


func wall() -> void:
	for at: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half)):
		_pool(at, 1.19, true)
		panels.append({"at":at, "r":float(cfg.gate_m)})


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite():
		_pool(a, 2.32, true)
		panels.append({"at":a, "r":float(cfg.pillar_m)})


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite():
		set_trap(a, float(cfg.rune_m))
		cue("rune_carve", a)


func imbue() -> void:
	set_coat(_shed)
	_step = feet_point()
	_pool(_step)


func _shed(h: HitEvent, _p: VoxelPart) -> void:
	coat = 0.0
	_reply = {"slot":h.caster_id, "at":source.torso.global_position}
	note("shed")


func _walking() -> void:
	if not _reply.is_empty():
		_splash(_reply.at, float(cfg.coat_m))
		_pool(_reply.at)
		_reply.clear()
	if coat <= 0.0:
		return
	var foot := feet_point()
	if foot.distance_to(_step) > float(cfg.step_m) and not source.in_air():
		_pool(foot)
		_step = foot
		note("step", foot)


func intersection(a: Vector3, b: Vector3) -> Vector3:
	var v := b - a
	var flat := v.slide(UP)
	var a2 := flat.length_squared()
	if a2 < 0.0001 or absf(v.normalized().y) >= 0.71:
		return Vector3.INF
	var near_t := 1.0
	for e: Dictionary in pools:
		if not _hot(e):
			continue
		var offset: Vector3 = (a - e.at).slide(UP)
		var dot := offset.dot(flat)
		var disc := dot * dot - a2 * (offset.length_squared() - float(e.r) * float(e.r))
		if disc < 0.0:
			continue
		var enter := maxf(0.0, (-dot - sqrt(disc)) / a2)
		var exit_ := minf(1.0, (-dot + sqrt(disc)) / a2)
		if enter >= exit_ or enter >= near_t:
			continue
		var y := a.y - float(e.at.y)
		if absf(v.y) > 0.0001:
			var low := 0.036 - y
			var high := float(e.h) - y
			enter = maxf(enter, minf(low / v.y, high / v.y))
			exit_ = minf(exit_, maxf(low / v.y, high / v.y))
		elif y < 0.036 or y > float(e.h):
			continue
		if enter < exit_ and enter < near_t and sees(e.at + UP * 0.093, a + v * enter):
			near_t = enter
	return a + v * near_t if near_t < 1.0 else Vector3.INF


func _check() -> void:
	panels = panels.filter(func(q): return pools.any(func(e): return _hot(e) and q.at.distance_to(e.at) < 0.31))
	for q: Dictionary in panels:
		if age >= float(cfg.arm_s):
			_splash(q.at + UP * 0.66, q.r)
	for e: Dictionary in pools:
		if not _hot(e):
			continue
		for f: Fighter in others():
			if not f.in_air() and flat_gap(f, e.at) <= float(e.r):
				var p := leg(f)
				if is_instance_valid(p) and sees(e.at + UP * 0.13, p.global_position):
					_wet_body(f, p, p.global_position)


func cold(at: Vector3, r: float) -> void:
	for e: Dictionary in pools:
		if near_flat(e.at, at, r + float(e.r)):
			e.pool.chill = 0.55
			note("ice", e.at)
	pools = pools.filter(func(e): return _hot(e))
	panels = panels.filter(func(q): return pools.any(func(e): return _hot(e) and q.at.distance_to(e.at) < 0.31))


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var foot: Vector3 = trap.at
			trap.clear()
			_splash(foot + UP * 0.63, float(cfg.rune_m) + 0.35)
			_pool(foot, 1.92)
	if coat > 0.0 or not _reply.is_empty():
		_walking()
	if age >= _probe:
		_probe = age + float(cfg.scan_s)
		pools = pools.filter(func(e): return _hot(e))
		_check()


func busy() -> bool:
	return super() or not pools.is_empty() or not _reply.is_empty()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, trap.r):
		return trap.at
	for e: Dictionary in pools:
		if _hot(e) and near_flat(e.at, at, e.r):
			return e.at
	return Vector3.INF


func retire() -> void:
	super()
	for e: Dictionary in pools:
		e.pool.left = 0.0
	pools.clear()
	panels.clear()
	_reply.clear()
	trap.clear()
	coat = 0.0
	held = -1.0


func paint(out: Array) -> void:
	for ray: Dictionary in streaks:
		var a: Vector3 = ray.a
		var b: Vector3 = ray.b
		var n := clampi(ceili(a.distance_to(b) / 0.101), 6, 192)
		for j in n:
			out.append(VoxelShape.cube(a.lerp(b, j / float(n)), 0.117, Art.WHITE if j % 3 else Art.SUN, 1.31))
	var t := age * (0.43 if is_instance_valid(court.hud) and court.hud.reduce_motion else 1.0)
	for e: Dictionary in pools:
		if not _hot(e):
			continue
		var h := float(e.h) * smoothstep(0.0, 0.23, age - float(e.born)) * smoothstep(0.0, 0.42, float(e.end) - age)
		for j in 4:
			var d := flat_aim().rotated(UP, j * 2.41)
			for i in 11:
				var u := fposmod(i * 0.091 + t * 0.43 + j * 0.26, 1.0)
				var k := (0.41 + 0.12 * j) * float(e.r)
				var sway := d * (sin(u * 8.2 - t * 1.91) * 0.14 + k * (1.0 - u * 0.38))
				var p: Vector3 = e.at + UP * (h * u + 0.081) + sway
				out.append(VoxelShape.cube(p, 0.112 - 0.063 * u, Art.SUN if i % 4 == 0 else Art.SKY, 0.58))
	if not trap.is_empty():
		for s: float in [-1.0, 1.0]:
			for i in 9:
				var p: Vector3 = trap.at + flat_aim() * (i - 4) * 0.108 + flat_aim().cross(UP) * s * (0.23 + sin(i * 0.62) * 0.12)
				out.append(VoxelShape.cube(p + UP * 0.072, 0.122, Art.SUN if i % 2 else Art.SKY, 0.65))
