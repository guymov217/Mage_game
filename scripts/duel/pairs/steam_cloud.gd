extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire then Water: STEAM. A ball that boils in its own skin of water and goes off on what it meets as one great round white
## cloud: it scalds whoever stands in it, puts out every fire it swallows, and nobody sees into it or out of it. It lights
## nothing. It rises, so the floor clears first. Air blows it away, ice brings it down as sleet, a Ward keeps it off a body.
const HOT := [Color("fff3d6"), Color("ffc46a"), Color("ff8a2a")]
const DROPS := [Color("e9f6fb"), Color("bfe3f0"), Color("8cc7de")]
var _far := Vector3.INF               # where the held jet lands
var cloud: Steam
var _steam_reply := {}
var _reply_spent := false
var posts: Array = []                # the Wall's cracks: {at, next}
var kettle := {}
var _balls: Array = []
var _tick := 0.0
var _puff := 0.0
var _burnt := {}                     # body -> when it is scalded again


func start() -> void:
	cloud = Steam.new(self)
	cloud.hot = 1.0
	add_child(cloud)
	super()


func release_look() -> Dictionary:
	return {"chunks": [DROPS[0], DROPS[1], Color("ffffff")], "sparks": [HOT[1], DROPS[0]], "light": HOT[1], "n": 18}


func busy() -> bool: return not cloud.parcels.is_empty() or not posts.is_empty() or not kettle.is_empty() or age < 0.4 or _flies()
func obscures(a: Vector3, b: Vector3) -> bool: return cloud.obscures(a, b)
func glows() -> Array: return [{"at": kettle.at + UP * 0.2, "c": HOT[1], "e": 1.6, "r": 2.5}] if not kettle.is_empty() else []


func _flies() -> bool: return _balls.any(func(p): return p != null and p.in_flight())


# ------------------------------------------------------------------------------------------------ forms

func bolt() -> void:
	_balls.append(throw_body("fire", budget * float(cfg.ball_k), _burst_at, _ball))
	cue("steam_boil", ev.tip)


func burst() -> void:
	_go_off(source.torso.global_position + flat_aim() * float(cfg.burst_m), 1.15, UP)


func wall() -> void:
	lasting = true
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		posts.append({"at": foot, "next": 0.03 * posts.size()})
	cue("steam_boil", spot_ahead())


## The white wave: every parcel leaves him along the floor.
func nova() -> void:
	var c := feet_point() + UP * 0.5
	var n := int(cfg.nova_n)
	for i in n:
		var d := Vector3(cos(TAU * i / n), 0.0, sin(TAU * i / n))
		cloud.puff(c + d * 0.7, d * float(cfg.nova_mps) + UP * 0.2, 0.62, float(cfg.cloud_s) * 0.5)
	cue("steam_burst", c)
	_douse(c, spec.radius_m)
	for q: Array in near(c, spec.radius_m):
		_scald(q[0], q[2], (q[2].global_position - c).normalized(), 1.0 - 0.4 * float(q[1]) / spec.radius_m, true)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("steam_boil", spot)


## A black kettle on its own fire: it boils over three times, toward whoever is there.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		kettle = {"at": spot, "next": age + float(cfg.kettle_s) * 0.6, "left": int(cfg.kettle_n)}
		cue("brand_rack", spot)


func imbue() -> void:
	set_coat(func(_h: HitEvent, part: VoxelPart) -> void:
		coat = 0.0
		note("burst_coat")
		if get_meta(&"rolled_receipt","")=="fire+chaos":
			_steam_reply = coat_hit(_h,part.global_position)
			return
		_go_off(part.global_position, 0.8, UP))
	cue("steam_boil", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the cloud

func _burst_at(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var f: Fighter = hit.get("fighter")
	if p.ward_hit:
		note("ward")
		blocked[f.get_instance_id() if f != null else 0] = true
	_go_off(hit.at, 1.0, hit.get("normal", UP), f)


func _go_off(at: Vector3, k: float, out: Vector3, met: Fighter = null) -> void:
	var r := by_size("cloud_m") * k
	cloud.burst(at + out * 0.25, roundi(float(cfg.cloud_n) * k), r * float(cfg.open_k), r * float(cfg.puff_k), float(cfg.cloud_s))
	splash(at, out, 26, 4.2, 0.075, DROPS, 0.0, 0.9)
	cue("steam_burst", at)
	note("cloud", at)
	_douse(at, r)
	for q: Array in near(at + out * 0.2, r):
		var f: Fighter = q[0]
		if not _steam_reply.is_empty() and not coat_from(f,_steam_reply):
			continue
		var way: Vector3 = ev.aim_dir if f == met else (f.torso.global_position - at)
		if warded(f, way.normalized(), q[2].global_position, "water"):
			continue
		_scald(f, q[2], way.normalized(), 1.0 if f == met else 1.0 - 0.6 * float(q[1]) / r, true)


## The hot blow: red skin and white breath off his clothes, and the push of the air that made room for itself.
func _scald(f: Fighter, part: VoxelPart, way: Vector3, k: float, hard := false) -> void:
	_burnt[f.get_instance_id()] = age + float(cfg.tick_s)
	blow(f, part, part.global_position, way, budget * float(cfg.scald_k if hard else cfg.tick_k) * k, "water" if hard else "fire", "blunt" if hard else "burn", 0.0 if hard else float(cfg.heat))
	ClothLayer.soak(f, part, part.global_position, 0.25)
	Matter.douse_part(part)
	if hard:
		pay_off(f, way.slide(UP) + UP * 0.15, float(cfg.recoil_mps) * sqrt(maxf(0.1, k)), {"kind": "plaster", "colors": [Color("e8b3a4"), Color("d98f80")], "fill": 0.22, "size": 0.05,
			"steam": 22, "climb_s": 0.12, "burn_s": 0.5, "linger_s": 3.2, "top": 1.0}, "water")
		if f is Creature:
			f.stagger = maxf(f.stagger, float(cfg.daze_s) * home.room.dazes(f))


## Every flame it swallows goes out: wood, cloth, another caster's fire.
func _douse(at: Vector3, r: float) -> void:
	for i in 5:
		home.touch("water", "steam", at + Vector3(cos(i * 1.257), 0, sin(i * 1.257)) * r * 0.5 * float(i > 0), 0.0, Vector3.INF, self)
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and not b.broken and is_instance_valid(Matter.current) and Growth.fuel_of(b) != null and Growth.box_of(b).get_center().distance_to(at) <= r:
			Matter.current.contact_prop(b, at, "water")


func work(dt: float) -> void:
	if not _steam_reply.is_empty() and not _reply_spent and not retired and is_instance_valid(source) and source.alive:
		_reply_spent = true
		_go_off(_steam_reply.at,0.8,UP)
	_puff -= dt
	var jet := stream(dt)
	if not jet.is_empty():
		_breathe(jet, dt)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		_go_off(at + UP * 0.3, 1.1, UP, f)
	if retired or age > spec.duration_s:
		posts.clear()
	for p: Dictionary in posts:
		p.next = float(p.next) - dt
		if float(p.next) <= 0.0:
			p.next = float(cfg.wall_every_s)
			cloud.puff(p.at + UP * 0.15, UP * float(cfg.wall_mps) + flat_aim() * 0.2 * sin(age * 3.0 + p.at.x), 0.55, float(cfg.wall_life_s))
	if not kettle.is_empty():
		_boil()
	if coat > 0.0 and _puff <= 0.0:
		_puff = float(cfg.coat_every_s)
		var a := age * 7.0
		cloud.puff(source.torso.global_position + Vector3(cos(a) * 0.45, 0.6 * sin(age * 3.1), sin(a) * 0.45), Vector3(cos(a), 0.1, sin(a)) * 0.35, 0.6, 1.3)
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.1
		for foe_: Fighter in others():
			if get_meta(&"rolled_receipt","")=="fire+chaos" and spec.form=="imbue" and (_steam_reply.is_empty()
					or not coat_from(foe_,_steam_reply) or blocked.has(foe_.get_instance_id())):
				continue
			if float(_burnt.get(foe_.get_instance_id(), 0.0)) < age:
				var part: VoxelPart = foe_.torso if not foe_ is Creature else leg(foe_)
				if cloud.at_point(part.global_position) > float(cfg.inside):
					# (the first breath in it is the worst)
					var first_ := not _burnt.has(foe_.get_instance_id())
					_scald(foe_, part, (foe_.torso.linear_velocity.slide(UP) * -1.0).normalized() if first_ and foe_.torso.linear_velocity.slide(UP).length() > 0.3 else UP, 0.7 if first_ else 1.0, first_)


## The Beam: wet fire that goes off again and again where it lands, so that the cloud grows there.
func _breathe(jet: Dictionary, dt: float) -> void:
	_far = jet.to
	if _puff > 0.0:
		return
	_puff = float(cfg.beam_every_s)
	var to: Vector3 = jet.to
	cloud.puff(to - jet.dir * 0.3, -jet.dir * 1.2 + UP * 0.8 + Vector3(sin(age * 9.0), 0, cos(age * 7.0)) * 1.1, by_size("cloud_m") * float(cfg.puff_k) * 0.9, float(cfg.cloud_s) * 0.7)
	var mid := (jet.from as Vector3).lerp(to, fposmod(age * 3.7, 1.0))
	cloud.puff(mid, UP * 0.4, 0.2, 0.6)
	if fposmod(held, 0.45) < _puff + dt:
		cue("steam_hiss", to)
		_douse(to, 0.8)
	var f: Fighter = jet.hit.get("fighter")
	if f != null and home.can_hit(f) and not jet.hit.get("ward", false) and float(_burnt.get(f.get_instance_id(), 0.0)) < age:
		_scald(f, jet.hit.part, jet.dir, 1.6, true)
		_burnt[f.get_instance_id()] = age + float(cfg.beam_bite_s)
		note("scalded", f)


func _boil() -> void:
	if retired or age > spec.duration_s + 2.0:
		kettle = {}
		return
	if age < float(kettle.next):
		return
	kettle.next = age + float(cfg.kettle_s)
	kettle.left = int(kettle.left) - 1
	var way := flat_aim()
	var f := foe()
	if f != null:
		way = (f.torso.global_position - (kettle.at as Vector3)).slide(UP).normalized()
	var lip: Vector3 = kettle.at + UP * 0.95
	for i in 12:
		cloud.puff(lip + way * 0.3, way.rotated(UP, (rnd(i, cast_id) - 0.5) * 0.9) * lerpf(3.0, 8.5, rnd(i, 4)) + UP * 0.8, 0.6, float(cfg.cloud_s) * 0.6)
	cue("steam_burst", lip)
	for q: Array in near(lip, float(cfg.kettle_m)):
		var to_him: Vector3 = (q[0].torso.global_position - lip).slide(UP).normalized()
		if to_him.dot(way) > 0.6 and not warded(q[0], to_him, q[2].global_position, "water"):
			_scald(q[0], q[2], to_him, 0.6, true)
	if int(kettle.left) <= 0:
		_spill()


func _spill() -> void:
	var at: Vector3 = kettle.at
	kettle = {}
	splash(at + UP * 0.6, UP, 30, 3.0, 0.1, [Color("23262b"), Color("33383f"), DROPS[1]], 0.0, 0.6)
	cue("brand_clang", at)


# ------------------------------------------------------------------------------------------------ counters

func gust(at: Vector3, r: float) -> void:
	if cloud.scatter(at, r + float(cfg.gust_m)) > 0:
		note("scattered", at)
	posts = posts.filter(func(p): return (p.at as Vector3).distance_to(at) > r + 0.6)


## Frost brings it down as sleet: white pellets that fall and lie.
func cold(at: Vector3, r: float) -> void:
	var fell := cloud.condense(at, r + float(cfg.gust_m))
	for p: Vector3 in fell:
		for i in 3:
			fling(p + Vector3(rnd(i, 1) - 0.5, rnd(i, 2) - 0.5, rnd(i, 3) - 0.5) * 0.5, UP * 0.4, 0.07, Color("eafcff"), 0.0, 1.6, 0.9)
	if not fell.is_empty():
		note("sleet", at)
		home.scar.mark(ground(at) if ground(at).is_finite() else at, 0.6, "frost")
		cue("ice_grow", at)


func water(_at: Vector3, _r: float) -> void: pass


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if not kettle.is_empty() and school in ["earth", "metal", "telekinesis", "blades"] and energy > 8.0 and at.distance_to(kettle.at + UP * 0.5) < r + 0.5:
		var spot: Vector3 = kettle.at
		_spill()
		_go_off(spot + UP * 0.5, 0.8, UP)
		note("tipped", spot)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if cloud.at_point(at) > 0.2 or cloud.at_point(at + UP * 0.6) > 0.2:
		var sum := Vector3.ZERO
		for p: Dictionary in cloud.parcels:
			sum += p.at
		return sum / cloud.parcels.size()
	return Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## An ember boiling in a skin of water: drops circle it and tear off behind, and white breath leaves it all the way.
func _ball(t: float, _v: float) -> Array:
	var out := []
	var size := by_size("ball_m")
	for i in 14:
		var a := i * 2.4
		var y := 1.0 - 2.0 * (i + 0.5) / 14.0
		var f := sqrt(1.0 - y * y)
		var swell := 1.0 + 0.22 * sin(t * 31.0 + i * 1.9)
		out.append(VoxelShape.cube(Vector3(cos(a) * f, y, sin(a) * f) * size * 0.32, size * 0.34, HOT[i % 3], 1.4))
		out.append(VoxelShape.cube(Vector3(cos(a + t * 9.0) * f, y, sin(a + t * 9.0) * f) * size * 0.72 * swell, size * 0.3, DROPS[i % 3], 0.0, 1.0, 1.0))
	for i in 20:
		var u := fposmod(t * 2.6 + i * 0.137, 1.0)
		var a := i * 2.4
		out.append(VoxelShape.cube(Vector3(cos(a) * 0.12, sin(a) * 0.12 + 0.35 * u * u, 0.2 + 2.1 * u) * (0.6 + size), size * (0.25 + 0.55 * u) * (1.0 - u * u), Steam.WHITE[i % 4], 0.0))
	return out


func paint(out: Array) -> void:
	if not trap.is_empty():
		_grate(out, trap.at, float(trap.r))
	for p: Dictionary in posts:
		for i in 3:
			out.append(VoxelShape.cube(p.at + Vector3((i - 1) * 0.16, 0.02, 0.07 * (i % 2)), 0.17, [Color("4b4f55"), Color("6a7077"), Color("3a3e44")][i], 0.0))
	if not kettle.is_empty():
		_kettle(out)
	if held >= 0.0 and _far.is_finite():
		var hand := ev.caster.tip()
		var way := _far - hand
		var side := way.cross(UP).normalized()
		var top := side.cross(way).normalized()
		var n := clampi(int(way.length() / 0.11), 8, 110)
		# (a jet: hard and narrow at the hand with fire in its throat, wide and slow where it lands)
		for i in n:
			var u := fposmod(rnd(i, 1) + age * 3.2, 1.0)
			var a := i * 2.4 + u * 5.0
			var wide := 0.04 + 0.34 * u * u
			var fire := u < 0.28 and i % 3 == 0
			out.append(VoxelShape.cube(hand + way * u + (side * cos(a) + top * sin(a)) * wide * (0.4 + 0.6 * rnd(i, 2)), 0.08 + 0.17 * u, HOT[i % 3] if fire else Steam.WHITE[i % 3], 1.4 if fire else 0.0))
		for i in 9:
			out.append(VoxelShape.cube(hand + Vector3(sin(i * 2.4 + age * 11.0), cos(i * 1.7 + age * 9.0), sin(i * 3.1)) * 0.11, 0.075, DROPS[i % 3] if i % 3 else HOT[1], 1.2 if i % 3 == 0 else 0.0, 1.0, 0.8))


## A round iron grate with breath between its bars.
func _grate(out: Array, at: Vector3, r: float) -> void:
	var k := clampf(age * 3.0, 0.0, 1.0)
	var n := int(r / 0.17)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var d := Vector2(x, z).length() * 0.17
			if d <= r * k and (z % 2 == 0 or d > r - 0.2):
				out.append(VoxelShape.cube(at + Vector3(x * 0.17, 0.02, z * 0.17), 0.15, [Color("32363c"), Color("454b53")][absi(x + z) % 2], 0.0, 1.0, 0.7))
	for i in 10:
		var u := fposmod(age * 0.6 + i * 0.1, 1.0)
		out.append(VoxelShape.cube(at + Vector3(cos(i * 2.4) * r * 0.7, u * 0.45, sin(i * 2.4) * r * 0.7), 0.12 * (1.0 - u) * minf(1.0, u * 6.0), Steam.WHITE[i % 3], 0.0))


func _kettle(out: Array) -> void:
	var at: Vector3 = kettle.at
	var near_ := clampf(1.0 - (float(kettle.next) - age) / 0.6, 0.0, 1.0)      # (it shakes before it boils over)
	var sway := Vector3(sin(age * 47.0), 0, cos(age * 39.0)) * 0.03 * near_
	var iron := [Color("22252a"), Color("2f343b"), Color("40474f")]
	for c: Vector3 in VoxelShape.shell_cells(Vector3(0.42, 0.36, 0.42), 0.14):
		if c.y < 0.22:
			out.append(VoxelShape.cube(at + sway + UP * 0.6 + c, 0.15, iron[absi(int(c.x * 50) + int(c.y * 30)) % 3], 0.0, 1.0, 0.9))
	for i in 12:
		var d := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0))
		out.append(VoxelShape.cube(at + sway + d * 0.4 + UP * 0.84, 0.13, iron[2], 0.0, 1.0, 1.0))
		out.append(VoxelShape.cube(at + sway + d * 0.22 + UP * (0.8 + 0.06 * sin(age * 12.0 + i * 2.0)), 0.16, DROPS[i % 3], 0.0, 1.0, 1.0))
		out.append(VoxelShape.cube(at + d * (0.1 + 0.18 * rnd(i, 2)) + UP * 0.14 * fposmod(age * 3.0 + i * 0.3, 1.5), 0.13, HOT[i % 3], 1.6))
	for i in 3:
		var d := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
		for j in 3:
			out.append(VoxelShape.cube(at + d * (0.38 + 0.03 * j) + UP * (0.36 - 0.13 * j), 0.1, iron[1], 0.0))
