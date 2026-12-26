extends "res://scripts/duel/pairs/razor.gd"
## Fire then Blades. One hot core, then a forward fan. The centre shard
## reaches through the first victim, while the outer teeth score his robe.
const Kiln := preload("res://scripts/duel/pairs/cinder_art.gd")
var chips := []
var bursts := []
var _teeth := {}
var _fuel := 1.0
var _sent := 0
var _watch: SolidPieces


func release_look() -> Dictionary:
	return {"chunks": [Art.FIRE, Art.OXIDE], "sparks": [Kiln.AMBER, Art.GOLD], "light": Art.FIRE, "n": 17}


func busy() -> bool:
	return super() or not chips.is_empty() or not bursts.is_empty()


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": [Art.FIRE, Art.OXIDE, Kiln.AMBER], "size": 0.05, "fill": 0.07,
		"climb_s": 0.18, "burn_s": 0.16, "linger_s": 0.38, "top": 0.8}


func bolt() -> void:
	_send(ev.tip, ev.aim_dir, 1.0)


func _send(at: Vector3, way: Vector3, k: float, _turn := 0.0, speed := -1.0) -> void:
	var state := {"hot": true}
	var p := throw_body("fire", budget * float(cfg.ball_k) * k, _break_open.bind(k), Kiln.core.bind(state), at, way, speed)
	if p != null:
		p.kind = "burn"
		p.hits = p.bounces + 1          # the contact below owns the one paid body blow
		p.can_sever = false
		p.set_meta(&"cinder", state)
		cue("fire_in", at)


func burst() -> void:
	var at := source.torso.global_position
	var d := flat_aim()
	var n := int(cfg.burst_n)
	var skip := _skip(null)
	for i in n:
		var way := d.rotated(UP, TAU * i / n)
		var pitch := sin(i * 2.45) * 0.19
		_chip(at, (way + UP * pitch).normalized(), null, skip, float(cfg.burst_m), 1.0)
	_pop(at, d)
	note("spray", n)


func wall() -> void:
	super()
	if not posts.is_empty():
		_watch = court.solid
		_watch.blade_walls.append(self)


func _exit_tree() -> void:
	if is_instance_valid(_watch):
		_watch.blade_walls.erase(self)
	super()


## A fired shot crossing the curtain trips it. The curtain is a fuse, not
## cover. Its own shards still have to fly back and meet the attacker.
func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if posts.is_empty() or retired or p.caster == source or motion.is_zero_approx():
		return {}
	var d := flat_aim()
	var centre: Vector3 = posts[posts.size() >> 1]
	var along := motion.dot(d)
	if absf(along) < 0.0001:
		return {}
	var u := (centre - p.pos).dot(d) / along
	if u < 0.0 or u > 1.0:
		return {}
	var at := p.pos + motion * u
	for foot: Vector3 in posts:
		if (at - foot).slide(UP).length() <= float(cfg.wall_half_m) and at.y > foot.y and at.y < foot.y + float(cfg.wall_high_m):
			return {"fraction": u, "curtain": self, "at": at}
	return {}


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if posts.is_empty():
		return false
	if p.school in ["water", "ice"]:
		water(cut.at, 0.95)
		return false
	_fan(cut.at, -p.vel.normalized(), null, 1.0)
	posts.clear()
	note("answered", cut.at)
	return false


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(sleeve):
		return
	coat = 0.0
	var d := -h.velocity.normalized() if h.velocity.length_squared() > 0.01 else flat_aim()
	_fan(sleeve.global_position, d, null, 1.0)
	note("burst_coat", sleeve.global_position)


func _prepare(h: HitEvent) -> void:
	h.can_sever = false
	h.set_meta(&"pair", "fire+blades")
	h.set_meta(&"bone_safe", true)
	if _fuel > 0.0:
		h.heat = float(cfg.heat) * float(share.get("fire", 0.0)) * _fuel
		h.set_meta(&"char_s", float(cfg.char_s))


func _on_body(h: HitEvent, p: VoxelPart) -> void:
	if h.heat <= 0.0:
		return
	var s := Lips.open(p, h, cfg, false)
	Lips.char_edge(s)
	seams.append(s)
	note("seared", p)


func _break_open(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if not p.get_meta(&"cinder").hot:
		splash(hit.at, hit.normal, 8, 2.0, 0.05, [Kiln.SMOKE])
		note("ash", hit.at)
		return
	var f: Fighter = hit.get("fighter")
	if f == null:
		_cover(hit.collider, hit.at, hit.dir, true)
		return
	_open(f, hit.part, hit.at, hit.dir, k)


func _open(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float) -> void:
	if not is_instance_valid(f) or not home.can_hit(f) or not is_instance_valid(p) or f == source or warded(f, way, at, "fire"):
		return
	_fuel = k
	_slice(f, p, at, way, float(cfg.ball_k) * k)
	_fan(at, way, f, k)


func _cover(col: Object, at: Vector3, way: Vector3, swept := false) -> void:
	var b := SolidPieces.breakable_of(col)
	if is_instance_valid(b) and not b.broken and not _props.has(b):
		_props[b] = true
		if b.kind in ["wood", "straw"] and is_instance_valid(Matter.current):
			Matter.current.contact_prop(b, at, "fire", null, float(share.get("fire", 0.0)))
			if not swept:
				b.struck(at, budget * float(cfg.shard_k), way)
	splash(at, -way, 4, 1.9, 0.047, [Kiln.SMOKE, Art.OXIDE])
	note("cover", at)


func _skip(first: Fighter) -> Array[RID]:
	var ids: Array[RID] = []
	for f: Fighter in [source, first]:
		if is_instance_valid(f):
			for p: VoxelPart in f.parts:
				if is_instance_valid(p):
					ids.append(p.get_rid())
	return ids


func _pop(at: Vector3, d: Vector3) -> void:
	bursts.append({"at": at, "d": d, "born": age})
	cue("wildfire_blast", at)
	cue("stone_whistle", at)
	splash(at, d, 12, 3.1, 0.05, [Kiln.AMBER, Art.FIRE, Kiln.SMOKE])


func _fan(at: Vector3, way: Vector3, f: Fighter, k: float) -> void:
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	var side := Art.edge(d, -PI / 6.0)
	var up := side.cross(d).normalized()
	var skip := _skip(f)
	var self_only := _skip(null)
	var n := int(cfg.fan_n)
	for i in n:
		var angle := TAU * i / (n - 1)
		var spread := tan(deg_to_rad(float(cfg.spread_deg))) * (1.0 if i % 2 else 0.6)
		var dir := d if i == 0 else (d + (side * cos(angle) + up * sin(angle) * 0.56) * spread).normalized()
		var lip := f != null and i % 2 == 1
		var from := at - d * 0.26 if lip and sees(at, at - d * 0.26) else at
		_chip(from, dir, f, self_only if lip else skip, float(cfg.far_m), k)
	_pop(at, d)
	note("fan", at)


func _chip(at: Vector3, d: Vector3, first: Fighter, skip: Array[RID], far: float, k: float) -> void:
	_sent += 1
	chips.append({"at": at, "dir": d, "ignore": skip, "first": first, "k": k, "far": far, "born": age,
		"roll": _sent * 1.98})


## No target search after the core opens. Every glowing crescent must sweep
## from the actual impact point, through whatever cover stands behind it.
func _flight(s: Dictionary, dt: float) -> bool:
	var distance := minf(float(s.far), dt * float(cfg.shard_mps))
	var to: Vector3 = s.at + s.dir * distance
	var ray := PhysicsRayQueryParameters3D.create(s.at, to, SolidPieces.mask(), s.ignore)
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		s.at = to
		s.far = float(s.far) - distance
		return float(s.far) > 0.001
	var part := hit.collider as VoxelPart
	if part == null:
		_cover(hit.collider, hit.position, s.dir)
		return false
	var f := part.fighter as Fighter
	if not is_instance_valid(f) or not home.can_hit(f) or part.missing or part.severed or DuelDodge.passing(f):
		return false
	var count := int(_teeth.get(f, 0))
	if count >= int(cfg.shard_limit) or warded(f, s.dir, hit.position, "blades"):
		return false
	var before := left_for(f)
	_fuel = 0.52 * float(s.k)
	_slice(f, part, hit.position, s.dir, float(cfg.shard_k) * float(s.k), float(s.roll))
	if left_for(f) < before:
		_teeth[f] = count + 1
		note("behind" if s.first != null and f != s.first else "tooth", f)
	return false


func work(dt: float) -> void:
	for seam: Dictionary in seams.duplicate():
		seam.t = float(seam.t) + dt
		if not Lips.live(seam) or float(seam.t) > float(cfg.char_s):
			seams.erase(seam)
	for pop: Dictionary in bursts.duplicate():
		if age - float(pop.born) > float(cfg.smoke_s):
			bursts.erase(pop)
	for chip: Dictionary in chips.duplicate():
		if age > float(chip.born) + 0.019 and not _flight(chip, dt):
			chips.erase(chip)
	if retired or age >= spec.duration_s:
		posts.clear()
		hunt = Vector3.INF
	if hunt.is_finite() and age >= float(cfg.hunt_s):
		_hunt()
	if fan.is_finite():
		_ring()
	if not posts.is_empty():
		_curtain()
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at + UP * 0.12
		var p := leg(f)
		if p != null and sees(at, p.global_position):
			_open(f, p, p.global_position, at.direction_to(p.global_position), 1.0)
			trap.clear()
	saw = stream(dt)
	if not saw.is_empty() and not saw.hit.is_empty() and age >= _next:
		_next = age + float(cfg.beat_s)
		var hit: Dictionary = saw.hit
		if hit.get("fighter") != null:
			_open(hit.fighter, hit.part, hit.at, saw.dir, float(cfg.beam_k))
		else:
			_cover(hit.collider, hit.at, saw.dir)


func _curtain() -> void:
	for f: Fighter in others():
		for point: Vector3 in posts:
			var at := point + UP * 0.98
			var p := brushes(f, at, float(cfg.wall_half_m)) if f is Creature else f.torso
			if p == null or flat_gap(f, point) > float(cfg.wall_half_m) or absf(p.global_position.y - at.y) > 0.93:
				continue
			if sees(at, p.global_position):
				var d := flat_aim()
				if d.dot(p.global_position - at) < 0.0:
					d = -d
				_open(f, p, p.global_position, d, 1.0)
				posts.clear()
				return


func _ring() -> void:
	var u := minf(1.0, age / float(cfg.ring_s))
	for entry: Array in near(fan, spec.radius_m * u):
		var f: Fighter = entry[0]
		if not struck.has(f.get_instance_id()):
			var p: VoxelPart = entry[2]
			_fuel = 1.0
			_slice(f, p, p.global_position, fan.direction_to(p.global_position), 0.84)
	if u >= 1.0:
		fan = Vector3.INF


func water(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.pos.distance_to(at) > r or not sees(at, p.pos):
			continue
		var core: Dictionary = p.get_meta(&"cinder")
		if core.hot:
			core.hot = false
			p.vel = p.vel.rotated(UP, float(cfg.quench_radians)) * float(cfg.wet_k)
			p.mass_kg *= float(cfg.wet_k)
			note("quenched", p.pos)
			cue("steam_hiss", p.pos)
	for s: Dictionary in chips.duplicate():
		if at.distance_to(s.at) <= r and sees(at, s.at):
			chips.erase(s)
			splash(s.at, UP, 3, 1.6, 0.044, [Kiln.SMOKE])
			note("cooled", at)
	for s: Dictionary in seams:
		if not s.cold and Lips.live(s) and Lips.place(s).distance_to(at) <= r and sees(at, Lips.place(s)):
			Lips.quench(s)
			note("doused", s.p)
			cue("steam_hiss", at)
	for point: Vector3 in posts.duplicate():
		if point.distance_to(at) <= r + 0.9:
			posts.erase(point)
			note("gap", point)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		note("soaked", at)


## Hard cover already stopped the shard in the sweep. The fireball is
## countered by Water, not by an Earth hit near a blade's edge.
func felt(_school: String, _at: Vector3, _r: float, _energy: float, _away: Vector3) -> void:
	pass


func paint(out: Array) -> void:
	Kiln.paint(self, out)


func glows() -> Array:
	var out := []
	if not bursts.is_empty():
		out.append({"at": bursts.back().at, "e": 1.4, "c": Art.FIRE, "r": 1.8})
	if not posts.is_empty():
		out.append({"at": posts[posts.size() >> 1] + UP, "e": 1.3, "c": Art.FIRE, "r": 2.4})
	return out
