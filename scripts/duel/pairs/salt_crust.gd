extends "res://scripts/duel/pairs/tide_clock.gd"
## Salt follows actual ground. Every tile ages separately. Erasing a tile
## also blocks pending fronts there, so a new pool cannot be salted twice.
const Salt := preload("res://scripts/duel/pairs/salt_ground.gd")
var flats: Zone
var _washed := {}
var _step_at := 0.0
var _last_boot := Vector3.INF
var _inspect := 0.0
var _dried := {}


func start() -> void:
	flats = Zone.new(self, 8.7)
	flats.cap = int(cfg.cap_cells)
	add_to_group(Salt.GROUP)
	super()


func radius() -> float:
	return float(cfg.bubble_m)


func factor() -> float:
	return float(cfg.factor)


func stations(at: Vector3) -> void:
	var axis := flat_aim()
	for i in 8:
		var mid := at + axis.rotated(UP, TAU * i / 8.0) * 1.89
		if sees(at, mid):
			_pocket(mid, mid)


func clothe() -> void:
	_boots()


func answer() -> void:
	# The salt is on the actual wearer. A hit across the room cannot
	# teleport a bubble to its shooter or be charged as a second cast.
	_last_boot = Vector3.INF
	_boots()


func _boots() -> void:
	if coat <= 0.0 or source.in_air():
		return
	var at := feet_point()
	if _last_boot.is_finite() and _last_boot.distance_to(at) < float(cfg.stride_m):
		return
	_last_boot = at
	_pour(at, 0.53)
	_dry(source, true)
	note("boots", at)


func prepare(f: Fighter, _p: VoxelPart, h: HitEvent, axis: Vector3, k: float, q: Dictionary) -> void:
	h.wet = 0.0
	if not q.is_empty():
		q["who"] = f
		q["dir"] = axis
		q["k"] = k


func _dry(f: Fighter, boots_only: bool) -> void:
	for p: VoxelPart in f.parts:
		if not _live(p):
			continue
		var low := p.low_y() <= f.ground_level + 0.41
		if boots_only and not low:
			continue
		if is_instance_valid(Matter.current):
			Matter.current.add_part(p, "wet", -1.0)
			Matter.current.add_part(p, "heat", -maxf(0.0, float(Matter.current.read(p).heat)))
		if not f is Creature:
			ClothLayer.soak(f, p, p.global_position, -1.0)
		if p.spots.any(func(s): return s.kind == "fire"):
			Matter.douse_part(p)
			note("doused", p)
		elif not f is Creature:
			ClothLayer.douse(p)


func _pour(at: Vector3, r: float) -> void:
	if not at.is_finite() or flats.cells.size() >= flats.cap or _washed.has(Zone.key_of(at)):
		return
	flats.pour(at, r)
	if not told.has("salt"):
		note("salt", at)
		cue("steam_hiss", at)


func _evaporate(q: Dictionary) -> void:
	q["aged"] = true
	var a: Vector3 = q.a
	var b: Vector3 = q.b
	var strips := clampi(ceili(a.distance_to(b) / 1.21), 1, 14) if a != b else 0
	var r := float(cfg.salt_m)
	if spec.form == "burst":
		r *= 0.74
	elif spec.form == "nova":
		r *= 0.73
	elif spec.form == "beam" or spec.form == "wall":
		r *= 0.64
	for i in strips + 1:
		var drip := a.lerp(b, float(i) / maxi(1, strips))
		var foot := ground(drip)
		if foot.is_finite() and sees(drip, foot + UP * 0.08):
			_pour(foot, r)
	# Share of the aged splash. Only the struck body, only inside, only
	# the remaining water impulse. No second hit or control is claimed.
	if is_instance_valid(q.get("who")) and _allowed(q.who):
		var who: Fighter = q.who
		var skin := skin_at(who, a)
		var guarded_beast := who is Creature and (who as Creature).reactor() != null and (who as Creature).reactor().guarded()
		if not guarded_beast and not Knockback.guarded(who) and skin.distance_to(a) <= float(q.r) and sees(a, skin):
			var payload := Tuning.f("combo.payload_share") * clampf(spec.power * float(q.k), 0.15, 1.0)
			var rush: Vector3 = q.dir * payload * minf(float(home.room.yields(who)), 1.0) * 0.91
			if who.has_meta(&"hour_grip"):
				rush *= float(who.get_meta(&"hour_grip").speed(who))
			for p: VoxelPart in who.parts:
				if _live(p) and not p.freeze:
					p.apply_central_impulse(rush * p.mass)
			note("brine", who)
	# Only one dousing per body and cast. The crust is not a lasting
	# immunity to direct rain, lightning, frost, or a fresh flame.
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or blocked.has(f.get_instance_id()) or DuelDodge.passing(f) or _dried.has(f.get_instance_id()):
			continue
		var mid := closest(q, f.torso.global_position)
		var place := skin_at(f, mid)
		if mid.distance_to(place) > float(q.r) or not sees(mid, place):
			continue
		_dried[f.get_instance_id()] = true
		_dry(f, false)
		note("dry", f)
	splash(a, UP, 6, 1.03, 0.059, [Art.PEARL, Art.FOAM, Art.WHITE], 0.46, 0.44)


func advance(dt: float) -> void:
	for q: Dictionary in pockets:
		if not q.get("aged", false) and age >= float(q.born) + float(cfg.evaporate_s):
			_evaporate(q)
	if coat > 0.0 and age >= _step_at:
		_step_at = age + float(cfg.step_s)
		_boots()
	if flats.cells.is_empty() and not flats.running():
		return
	flats.grow(dt)
	var life := Tuning.f("combo.salt_crust.s")
	for k: Vector2i in flats.cells.keys():
		if _washed.has(k) or float(flats.cells[k].t) >= life:
			flats.cells.erase(k)
	if age >= _inspect:
		_inspect = age + 0.18
		_soften()


func _soften() -> void:
	# Ordinary ice panels have real HP. Submerge the base once, leave
	# neighbouring cover, stone, rubble and already weaker panels alone.
	for obj: Variant in Breakable.all:
		if not is_instance_valid(obj) or obj.broken or obj.kind != "ice" or obj.model != "sp_wall_ice" or not court.is_ancestor_of(obj):
			continue
		if salted(obj.global_position) and float(obj.hp) > float(obj.hp_max) * float(cfg.soft_k):
			obj.hp = float(obj.hp_max) * float(cfg.soft_k)
			note("softened", obj)


func salted(point: Vector3) -> bool:
	return not retired and flats != null and flats.has(point) and not _washed.has(Zone.key_of(point))


func dry_steps(f: Fighter) -> bool:
	if retired or not home.can_hit(f) or f.in_air():
		return false
	if f == source and coat > 0.0:
		return true
	var centre := f.torso.global_position
	centre.y = f.ground_level
	if salted(centre):
		return true
	for foot: Vector3 in Growth.feet(f):
		if salted(foot):
			return true
	return false


func wash(at: Vector3, r: float) -> void:
	if retired or flats == null or flats.cells.is_empty() or not at.is_finite():
		return
	if not flats.near(at, r + Zone.CELL).is_finite():
		return
	var mid := Zone.key_of(at)
	var dist := ceili(minf(r, 4.5) / Zone.CELL)
	var lost := false
	for x in range(-dist, dist + 1):
		for z in range(-dist, dist + 1):
			var k := mid + Vector2i(x, z)
			var point := Vector3((k.x + 0.5) * Zone.CELL, at.y, (k.y + 0.5) * Zone.CELL)
			if point.distance_to(at) > r or not flats.cells.has(k) or not sees(at + UP * 0.12, point + UP * 0.12):
				continue
			if absf(float(flats.cells[k].y) - point.y) > 0.42:
				continue
			flats.cells.erase(k)
			lost = true
			_washed[k] = true
	if lost:
		note("washed", at)
		splash(at, UP, 6, 1.6, 0.042, Art.SPRAY, 0.31)


func water(at: Vector3, r: float) -> void:
	var foot := ground(at, 0.6)
	if foot.is_finite() and absf(at.y - foot.y) <= 0.54:
		wash(foot, r)


func cold(_at: Vector3, _r: float) -> void:
	# PairCast normally treats cold as water. Here it cannot dissolve salt.
	pass


func active() -> bool:
	return flats != null and (not flats.cells.is_empty() or flats.running())


func clear_objects() -> void:
	if is_in_group(Salt.GROUP):
		remove_from_group(Salt.GROUP)
	if flats != null:
		flats.cells.clear()
		flats.pours.clear()
	_washed.clear()


func picture(out: Array, t: float) -> void:
	Art.crust(out, flats, t, Tuning.f("combo.salt_crust.s"))
