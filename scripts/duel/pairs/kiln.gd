extends "res://scripts/duel/pairs/ember_hour.gd"
## Matter crosses the rim at the field rate. Fire, thaw and drying keep
## the room clock. No second hold, no control renewal on a heat tick.
const Hour := preload("res://scripts/duel/pairs/hour_field.gd")
const PairForms := preload("res://scripts/duel/pairs/pair_forms.gd")
const Mud := preload("res://scripts/duel/pairs/mud_pool.gd")
var clockwork := Hour.new()
var walls := []
var flash_heat := {}
var silent_at := -1.0
var water_hits := 0
var quenched_at := -1.0
var caught := {}
var brands := []
var simmer_at := 0.0
var fired_wall := false
var lifetime := -1.0


func start() -> void:
	clockwork.bind(self)
	super()


func bolt() -> void:
	super()
	if not thrown.is_empty():
		var p: SolidPieces.Piece = thrown[0]
		var flight := clampf(ev.tip.distance_to(ev.lock_point) / float(cfg.strike_mps), 0.0, 0.77)
		p.g = float(cfg.gravity)
		p.vel.y += 0.5 * p.g * flight


func _add(a: Vector3, b: Vector3, r: float, shape: String) -> void:
	if silence or retired or not a.is_finite() or not b.is_finite():
		return
	if lifetime < 0.0:
		lifetime = age + float(cfg.bake_s)
		cue("orb_seat", a)
		note("oven", a)
	if age >= lifetime:
		return
	walls.append({"a":a, "b":b, "r":r, "shape":shape, "born":age})


func _synchronise(dt: float) -> void:
	clockwork.clear()
	for q: Dictionary in walls:
		clockwork.add(q.a, q.b, float(q.r), float(cfg.factor), lifetime - age)
	clockwork.step(dt)


func impact_once(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, late := false) -> bool:
	if not supports(f) or not live(p) or silence or retired:
		return false
	if warded(f, d if not d.is_zero_approx() else flat_aim(), at, "time"):
		return false
	if spec.form in ["bolt", "imbue"]:
		touch_down(at, d)
	if not walls.is_empty():
		_synchronise(0.0)
	return super(f, p, at, d, late)


func burst() -> void:
	plume(true)
	sweep(float(cfg.burst_m), true)


func nova() -> void:
	plume(false)
	sweep(float(cfg.nova_m), false)


func touch_down(at: Vector3, _dir: Vector3) -> void:
	if lifetime > 0.0:
		return
	var r := float(cfg.throat_m) if spec.form == "imbue" else float(cfg.radius_m)
	_add(at, at, r, spec.form)


func plume(cone: bool) -> void:
	var a := feet_point() + UP * 0.89
	if not cone:
		_add(a, a, float(cfg.nova_m), "nova")
		return
	for i in 5:
		var d := flat_aim().rotated(UP, deg_to_rad(float(cfg.half_deg)) * (i * 0.5 - 1.0))
		var far := a + d * (float(cfg.burst_m) - 0.61)
		var ray := PhysicsRayQueryParameters3D.create(a, far, MASK)
		var h := get_world_3d().direct_space_state.intersect_ray(ray)
		if not h.is_empty():
			far = h.position
		if far.distance_to(a) > 0.34:
			_add(a + d * minf(0.85, far.distance_to(a)), far, float(cfg.throat_m), "burst")


func spring(at: Vector3, radius: float, kind: String) -> void:
	if kind == "wall":
		if fired_wall:
			return
		fired_wall = true
		_add(line[0].at + UP * 0.97, line.back().at + UP * 0.97, float(cfg.gate_m), kind)
	elif kind == "raise":
		_add(at + UP * 0.17, at + UP * 2.18, radius, kind)
	else:
		_add(at + UP * 0.5, at + UP * 0.5, radius, kind)


func spray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		walls.clear()
		return
	var start_at: Vector3 = jet.from + jet.dir * minf(0.65, jet.from.distance_to(jet.to))
	if not jet.hit.is_empty() and is_instance_valid(jet.hit.get("fighter")):
		var f: Fighter = jet.hit.fighter
		if blocked.has(f.get_instance_id()) or (supports(f) and warded(f, jet.dir, jet.to, "time")):
			walls.clear()
			return
	walls.clear()
	_add(start_at, jet.to, float(cfg.throat_m), "beam")
	if not jet.hit.is_empty() and is_instance_valid(jet.hit.get("fighter")):
		receive(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)


func _point(q: Dictionary, at: Vector3) -> Vector3:
	return q.a if q.a.is_equal_approx(q.b) else Geometry3D.get_closest_point_to_segment(at, q.a, q.b)


func _inside(at: Vector3, margin := 0.0) -> bool:
	for q: Dictionary in walls:
		var mid := _point(q, at)
		if mid.distance_to(at) <= float(q.r) + margin and sees(mid, at):
			return true
	return false


func _thaw(f: Fighter) -> bool:
	var wet := false
	for p: VoxelPart in f.parts:
		if not live(p) or not _inside(p.global_position, 0.08):
			continue
		if is_instance_valid(Matter.current):
			var mat := Matter.current.read(p)
			if float(mat.wet) > 0.09 or float(mat.cold) > 0.09:
				wet = true
				Matter.current.add_part(p, "cold", -1.5)
				Matter.current.add_part(p, "wet", -1.0)
		var s := ClothLayer.surface(p, false)
		if s == null or not s.damp:
			continue
		for i: int in s.damp_cells.keys():
			if s.wet_of(i) >= Tuning.f("cloth.wet_stop") or s.frost_of(i) > 0.0:
				wet = true
			s.set_wet(i, 0.0)
			s.set_frost(i, 0.0)
			s.set_flag(i, ClothSurface.FROZEN, false)
	if ClothLayer.on():
		ClothLayer.current._soak.erase(f.get_instance_id())
	if wet:
		note("dried", f)
		cue("steam_hiss", f.torso.global_position)
	return wet


func fired(q: Dictionary) -> void:
	if water_hits > 1:
		return
	q.next = age
	q.lit = false
	flash_heat[q.f.get_instance_id()] = q


func _dry_pulse() -> void:
	if age < quenched_at + float(cfg.dry_s) * 0.57:
		return
	quenched_at = age
	water_hits += 1
	silent_at = age + float(cfg.dry_s)
	note("quenched" if water_hits > 1 else "hissed")


func _heat(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or not live(q.p) or not home.can_hit(q.f):
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var at := p.to_global(q.lp)
	if not _inside(at, 0.096) or DuelDodge.passing(f):
		return
	if _thaw(f):
		if q.lit and is_instance_valid(Matter.current):
			Matter.douse_part(p)
		q.lit = false
		_dry_pulse()
		q.next = age + float(cfg.dry_s)
		return
	if age < float(q.next) or age < silent_at or water_hits > 1:
		return
	q.next = age + float(cfg.cook_s)
	var share_k := clampf(spec.power * Tuning.f("combo.payload_share") * SpellHits.damage_scale(ev.slot, f), 0.0, 0.8)
	if share_k <= 0.0:
		return
	if not f is Creature:
		# One clock tick of fire, independent of the current movement
		# factor. Outside the rim no fresh heat is added.
		var span := float(cfg.cook_s) * 1.1
		Fire.add_spot(p, "fire", span * share_k * 1.4, at)
		if not q.lit:
			ClothLayer.ignite(f, p, at, float(cfg.heat_k) * share_k)
	else:
		var h := blow(f, p, at, q.dir, budget * 0.075 * share_k, "fire")
		if h != null:
			h.set_meta(&"school_trial", true)
			h.set_meta(&"bone_safe", true)
	q.lit = true
	note("roasted", p)
	flash(at, 0.32)


func _bake_at(at: Vector3, r: float) -> void:
	var spot := ground(at)
	if spot.is_finite() and at.distance_to(spot) < r + 0.11:
		if home.water_floor.wet_at(spot):
			_dry_pulse()
			home.water_floor.contact("fire", spot, r)
			note("steamed", spot)
			cue("steam_hiss", spot)
		home.scar.mark(spot, minf(r, 0.71), "char")
	for other: Variant in home.casts:
		if other == self or not is_instance_valid(other) or other.retired:
			continue
		if other is Mud and other.bog != null and spot.is_finite():
			# Use Mud's real baking transition without renewing its grip.
			for k: Vector2i in other.bog.around(spot, r):
				if float(other.bog.cells[k].s) > 0.0 and _inside(other.bog.place(k) + UP * 0.1):
					other.bog.cells[k].s = 0.0
					other.note("baked", spot)
					note("crust", spot)
		elif other is PairForms and (other.ice != null or not other.rimes.is_empty()):
			other.melt(at, maxf(0.14, r - 0.31))


func _kindle(a: Vector3, r: float) -> void:
	if not is_instance_valid(Matter.current) or age < silent_at or water_hits > 1:
		return
	var ball := SphereShape3D.new()
	ball.radius = r
	var check := PhysicsShapeQueryParameters3D.new()
	check.collision_mask = MASK
	check.shape = ball
	check.transform = Transform3D(Basis.IDENTITY, a)
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(check, 12):
		var b := Growth.fuel_of(hit.collider)
		if b == null or caught.has(b.get_instance_id()):
			continue
		var box := Growth.box_of(b)
		var point := a.clamp(box.position, box.end)
		if not sees(a, point.lerp(a, 0.11)):
			continue
		caught[b.get_instance_id()] = true
		Matter.current.contact_prop(b, point, "fire", null, spec.power * Tuning.f("combo.payload_share"))
		if Matter.current.prop_state(b).burning:
			note("charred_wood")


func _catch_fuel(dt: float) -> void:
	brands = brands.filter(func(p): return p.in_flight() and _inside(p.pos))
	if water_hits > 1 or age < silent_at or walls.is_empty() or not is_instance_valid(court.solid):
		return
	for p: SolidPieces.Piece in court.solid.pieces:
		if not p.in_flight() or p.mat not in ["wood_stake", "wood"] or p.heat > 0.0 or not _inside(p.pos):
			continue
		# Nature launches damp wood. A slow crossing gives the oven
		# time to dry it. Water or a short graze can carry it out cold.
		if p.wet > 0.0:
			p.wet = maxf(0.0, p.wet - dt / float(cfg.dry_s))
			continue
		p.heat = minf(0.82, spec.power * Tuning.f("combo.payload_share"))
		brands.append(p)
		note("hot_shot", p.id)


func _tick() -> void:
	if water_hits > 1:
		return
	for q: Dictionary in walls:
		var d: float = q.a.distance_to(q.b)
		var steps := mini(9, ceili(d / float(q.r)))
		for i in steps + 1:
			var centre: Vector3 = q.a.lerp(q.b, float(i) / maxi(1, steps))
			_bake_at(centre, float(q.r))
			if not q.has("primed"):
				_kindle(centre, float(q.r))
		q.primed = true
	if age < silent_at:
		return
	for f: Fighter in others():
		if not supports(f):
			continue
		for q: Dictionary in walls:
			var mid := _point(q, f.torso.global_position)
			var p := brushes(f, mid, float(q.r))
			if p != null and sees(mid, p.global_position):
				receive(f, p, p.global_position, mid.direction_to(p.global_position))
				break
	for q: Dictionary in flash_heat.values():
		_heat(q)


func water(at: Vector3, r: float) -> void:
	if not _inside(at, r):
		return
	_dry_pulse()
	for q: Dictionary in flash_heat.values():
		if is_instance_valid(q.p) and live(q.p) and is_instance_valid(Matter.current) and _inside(q.p.global_position, 0.15):
			Matter.douse_part(q.p)
			q.lit = false
	cue("steam_hiss", at)


func _pop() -> void:
	silence = true
	clockwork.clear()
	clockwork.step(0.0)
	jet = {}
	walls.clear()
	flash_heat.clear()
	brands.clear()
	held = -1.0
	trap = {}
	coat = 0.0
	line.clear()
	counters.clear()
	pending.clear()


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "chaos":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			p.state = SolidPieces.GONE
			_pop()
			note("popped")
			return
	if _inside(at, r) or (coat > 0.0 and near_flat(source.torso.global_position, at, r)) or hazard(at).is_finite():
		_pop()
		note("popped")
		cue("prism_split", at)


func work(dt: float) -> void:
	if silence or (lifetime > 0.0 and age >= lifetime):
		if not silence:
			_pop()
		bursts = bursts.filter(func(q): return age - float(q.born) < 0.43)
		flashes = flashes.filter(func(q): return age - float(q.born) < 0.44)
		return
	super(dt)
	if fired_wall or (spec.form == "raise" and lifetime > 0.0):
		line.clear()
	_synchronise(dt)
	_catch_fuel(dt)
	if not walls.is_empty() and age >= simmer_at:
		simmer_at = age + float(cfg.scan_s)
		_tick()


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in walls:
		var p := _point(q, at + UP * 0.81)
		if p.distance_to(at + UP * 0.81) <= float(q.r):
			return p
	return super(at)


func busy() -> bool:
	return super() or not walls.is_empty()


func retire() -> void:
	super()
	_pop()


func paint(out: Array) -> void:
	super(out)
	Lantern.kiln(self, out)
	for p: SolidPieces.Piece in brands:
		Lantern._tongue(out, p.pos, 0.6, age)


func glows() -> Array:
	return Lantern.burning(self)
