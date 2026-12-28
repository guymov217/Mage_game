extends "res://scripts/duel/pairs/pair_forms.gd"
## Size then Ice. The flight itself changes the mass and sweep. A long
## shard can hold a crossed robe to real stone. It never freezes a joint.
const Pin := preload("res://scripts/duel/pairs/icicle_pin.gd")
const Art := preload("res://scripts/duel/pairs/icicle_art.gd")
const Bank := preload("res://scripts/duel/pairs/icicle_bank.gd")
var bank := Bank.new()
var pins := {}
var tips := []
var reverse := false
var lance := {}
var origin := Vector3.INF
var front := 0.0
var shell := 0.0
var _watch: SolidPieces
var _claimed := {}
var _jam := 0.0
var _last_grow := -1.0


func start() -> void:
	reverse = spec.polarity == RecognitionResult.Polarity.REVERSED
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.AMBER, Art.ICE], "sparks": [Art.SNOW], "light": Art.ICE, "n": 13}


func busy() -> bool:
	return not pins.is_empty() or not tips.is_empty() or not bank.panels.is_empty() or origin.is_finite()


func scale_at(m: float) -> float:
	var u := clampf(m / float(cfg.grow_range_m), 0.0, 1.0)
	return lerpf(float(cfg.min_scale), float(cfg.max_scale), 1.0 - u if reverse else u)


func portion(size: float) -> float:
	# Fourfold mass from a half-size sliver to a double-size stake.
	var cap := float(cfg.max_mass_mult)
	return minf(cap, size / float(cfg.min_scale)) / cap


func _size(p: SolidPieces.Piece, size: float, k: float) -> void:
	p.set_meta(&"lens_native", size)
	if p.has_meta(&"lens_factor"):
		size = clampf(size * float(p.get_meta(&"lens_factor")), float(cfg.min_scale), float(cfg.max_scale))
		if p.has_meta(&"lens_icicle"):
			var eye: Dictionary = p.get_meta(&"lens_icicle")
			eye["k"] = size
	p.mass_kg = budget * k * portion(size) / float(cfg.speed_mps)
	var width := size * float(cfg.radius_m)
	p.size_m = width * 2.0
	p.radius = width
	p.half = Vector3(width, width, size * float(cfg.shaft_m) * 0.5)
	p.clash_r = width + 0.024


func _launch(d: Vector3, share_k: float) -> void:
	var eye := {}
	var p := throw_body("ice", budget * share_k, _contact.bind(share_k), _fly.bind(eye), ev.tip, d, float(cfg.speed_mps))
	if p == null:
		return
	p.kind = "stab"
	p.can_sever = false
	p.g = 0.0
	# Keep the one real sweep for cover, clashes and Ward. The callback
	# spends its one body contact with the mass at that distance.
	p.hits = 1
	p.set_meta(&"icicle_share", share_k)
	p.set_meta(&"lens_icicle", eye)
	_size(p, scale_at(0.0), share_k)


func bolt() -> void:
	_launch(ev.aim_dir, 1.0)
	cue("shard_out", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_launch(ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.burst_deg))), 1.0 / 3.0)
	cue("shard_out", ev.tip)


func _fly(t: float, speed: float, eye := {}) -> Array:
	var out := []
	var size := float(eye.get("k", scale_at(t * speed)))
	var half := Vector3.BACK * size * float(cfg.shaft_m) * 0.5
	Art.spike(out, half, -half, size, t)
	return out


func _contact(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f == null:
		shards(hit.at)
		note("cover", hit.at)
		return
	var size := p.radius / float(cfg.radius_m)
	_stab(f, hit.part, hit.at, hit.dir, size, k)


func _stab(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, size: float, k: float, floor_pin := false) -> void:
	if not home.can_hit(f) or f == source or DuelDodge.passing(f) or not is_instance_valid(p) or p.missing or p.severed:
		return
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "burst":
		return
	d = flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f, d, at, "ice"):
		return
	var h := blow(f, p, at, d, budget * k * portion(size), "ice", "stab")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"wsz", 0.57)
	KnockbackModel.set_push(h, 0.24)
	eats(h, float(cfg.pit_m) * minf(1.0, size))
	if not f is Creature:
		ClothLayer.frost(f, p, at, portion(size))
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p, "cold", portion(size) * 0.44)
	note("scale_hit", size)
	note("stabbed", p.part_name)
	# A pin replaces a knockdown. Check the support and the defender's
	# control immunity before our own recoil can knock them off their feet.
	if size >= float(cfg.pin_scale) and not f is Creature:
		_try_pin(f, at, d, size, floor_pin)
	if first:
		var away := d.slide(UP)
		away = flat_aim() if away.length() < 0.01 else away.normalized()
		var recoil := float(cfg.recoil_mps) * sqrt(portion(size)) * (0.79 if spec.form == "burst" else 1.0)
		if pins.has(f.get_instance_id()):
			recoil = minf(0.84, recoil)
		pay_off(f, away, recoil, Art.flash(), "ice")
		cue("impact_ice_body", at)
	tips.append({"a": at - d * float(cfg.shaft_m) * size, "b": at, "size": size, "born": age})


func _try_pin(f: Fighter, at: Vector3, d: Vector3, size: float, floor_pin: bool) -> void:
	var id := f.get_instance_id()
	if _claimed.has(id) and not pins.has(id):
		return
	var link := Pin.pierce(self, f, at, d, size, floor_pin)
	if link.is_empty():
		note("open_air")
		return
	var pin: Pin = pins[id] if pins.has(id) else Pin.new()
	_claimed[id] = true
	if pin.attach(self, f, link):
		pins[id] = pin


func beam() -> void:
	super()
	cue("ice_grow", ev.tip)


func _extend(dt: float) -> void:
	var ray := stream(dt)
	lance.clear()
	if ray.is_empty() or age < _jam:
		return
	var reach := minf(held * float(cfg.beam_mps), (ray.from as Vector3).distance_to(ray.to))
	var size := scale_at(reach)
	lance = {"a": ray.from, "b": ray.from + ray.dir * reach, "size": size}
	if ray.hit.is_empty() or reach + 0.01 < (ray.from as Vector3).distance_to(ray.to):
		return
	var f: Fighter = ray.hit.fighter
	if f != null:
		_stab(f, ray.hit.part, ray.to, ray.dir, size, 1.0)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		lasting = true
		set_trap(at, spec.radius_m)
		cue("ice_grow", at)


func _spring(f: Fighter, at: Vector3) -> void:
	var p := leg(f)
	if p == null or not sees(at + UP * 0.06, p.global_position):
		return
	var aim := p.global_position + UP * p.half_ext.y * 0.47
	var d := (aim - at).normalized()
	var size := scale_at(float(cfg.grow_range_m))
	tips.append({"a": at, "b": aim + UP * 0.55, "size": size, "born": age})
	_stab(f, p, aim, d, size, 1.0, true)


func wall() -> void:
	lasting = true
	bank.line(self)


func raise() -> void:
	lasting = true
	bank.spire(self)


func nova() -> void:
	origin = source.torso.global_position
	cue("ice_crack", origin)


func _outward(dt: float) -> void:
	var last := front
	front += dt * float(cfg.nova_mps)
	for item: Array in near(origin, minf(front, float(cfg.nova_m))):
		var f: Fighter = item[0]
		if struck.has(f.get_instance_id()) or float(item[1]) < last - 0.57:
			continue
		var p: VoxelPart = item[2]
		var at := skin_at(f, origin)
		var d := origin.direction_to(at)
		if not f is Creature:
			at = _comes_in(p, at, d)
		if sees(origin, at):
			_stab(f, p, at, d, scale_at(origin.distance_to(at)), 1.0)
	if front >= float(cfg.nova_m):
		origin = Vector3.INF


func imbue() -> void:
	set_coat(_answer)
	_watch = court.solid
	_watch.blade_walls.append(self)
	cue("ice_grow", source.torso.global_position)


func _exit_tree() -> void:
	if is_instance_valid(_watch):
		_watch.blade_walls.erase(self)
	super()


func _answer(h: HitEvent, sleeve: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(sleeve):
		return
	coat = 0.0
	var at := sleeve.global_position
	shards(at)
	note("shed", at)
	if h.school == "fire":
		return
	for f: Fighter in others():
		if f.slot != h.caster_id:
			continue
		var p := brushes(f, at, float(cfg.reach_m))
		if p != null and sees(at, p.global_position):
			_stab(f, p, p.global_position, at.direction_to(p.global_position), shell, 1.0)
			note("burst_coat", at)
		break


## Solve the entry into the current shell, including a fast shot with both
## endpoints outside. Fire gets through and spends the shell, as does heat.
func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if coat <= 0.0 or retired or shell <= 0.0 or p.caster == source or motion.is_zero_approx() or not is_instance_valid(source):
		return {}
	var mid := source.torso.global_position
	var offset := p.pos - mid
	var r := shell_radius() + p.radius
	var dot := offset.dot(motion)
	var sq := motion.length_squared()
	var disc := dot * dot - sq * (offset.length_squared() - r * r)
	if disc < 0.0 or dot >= 0.0:
		return {}
	var u := (-dot - sqrt(disc)) / sq
	if u < 0.0 or u > 1.0:
		return {}
	var at := p.pos + motion * u
	if not sees(mid, at):
		return {}
	return {"curtain": self, "fraction": u, "at": at}


func shell_radius() -> float:
	return float(cfg.shell_m) * (0.52 + shell * 0.24)


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if coat <= 0.0:
		return false
	coat = 0.0
	shards(cut.at)
	if p.school == "fire":
		note("thawed", cut.at)
		return false
	_watch.cut_at_curtain(p, cut.at, -p.vel.normalized())
	note("burst_coat", cut.at)
	return true


func work(dt: float) -> void:
	tips = tips.filter(func(row): return age - float(row.born) < 0.26)
	for id: int in pins.keys():
		if retired or not pins[id].step(self, dt):
			pins.erase(id)
	if retired:
		coat = 0.0
		held = -1.0
		origin = Vector3.INF
		bank.clear()
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
		if not p.in_flight() or p.contacts > 0:
			continue
		var size := scale_at(ev.tip.distance_to(p.pos))
		_size(p, size, float(p.get_meta(&"icicle_share")))
		if _last_grow < 0.0:
			_last_grow = size
		if absf(size - _last_grow) > 0.57:
			cue("ice_grow" if size > _last_grow else "ice_crack", p.pos)
			_last_grow = size
	if coat > 0.0:
		shell = scale_at(float(cfg.grow_range_m) * age / float(cfg.shell_s))
	_extend(dt)
	if origin.is_finite():
		_outward(dt)
	if not bank.panels.is_empty():
		bank.step(self, dt)
	var f := sprung()
	if f != null:
		_spring(f, trap.at)
		trap.clear()


func shards(at: Vector3) -> void:
	splash(at, UP, 13, 2.92, 0.063, [Art.AMBER, Art.ICE, Art.SNOW], 0.62, 0.95)
	cue("ice_crack", at)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.half.z and sees(at, p.pos):
			p.state = SolidPieces.GONE
			shards(p.pos)
			note("thawed", p.pos)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		note("thawed", at)
	if coat > 0.0 and is_instance_valid(source) and source.torso.global_position.distance_to(at) <= shell_radius() + r:
		coat = 0.0
		shards(at)
		note("thawed", at)
	if not lance.is_empty() and Geometry3D.get_closest_point_to_segment(at, lance.a, lance.b).distance_to(at) <= r:
		_jam = age + float(cfg.melt_s)
		lance.clear()
		shards(at)
		note("thawed", at)
	for pin: Pin in pins.values():
		pin.cut(self, at, r, true)
	bank.melt(self, at, r)


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for pin: Pin in pins.values():
		for link: Dictionary in pin.links.duplicate():
			var pair := Geometry3D.get_closest_points_between_segments(a, b, link.at, link.anchor)
			if pair[0].distance_to(pair[1]) <= r:
				pin.cut(self, pair[0], r + 0.01, false)


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in bank.panels:
		if near_flat(q.at, at, 0.66):
			return q.at
	return Vector3.INF


func ice_points() -> Array:
	return bank.panels.map(func(q): return q.at + UP * q.size.y * 0.42)


func paint(out: Array) -> void:
	Art.paint(self, out)
