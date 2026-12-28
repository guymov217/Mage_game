extends "res://scripts/duel/pairs/kiln_cast.gd"
## Wet clay is a local weakness. A wall keeps all unrelated supports,
## and a marked cell keeps the imprint of each subsequent real blow.
const SOFT := &"soft_course"
var tracks := {}


# Both clay orders spread from the caster to the visible outer course.
# Four tight water eddies belong to a different spell. Overlapping
# patches still share the original cast's single strike per opponent.
func nova() -> void:
	_point(feet_point(), 1.24, 0.87, 0.11)
	for tile: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		_point(tile, float(cfg.nova_m), 0.77, 0.14)


func placed(q: Dictionary) -> void:
	q.radius = minf(float(q.r), Tuning.f("alchemy.disc_m") * Tuning.f("combo.payload_share"))
	if spec.form in ["wall", "raise", "beam", "nova"]:
		var a: Vector3 = q.at + UP * (0.57 if spec.form == "beam" else 0.91)
		var d := flat_aim() if spec.form != "nova" else (a - feet_point()).slide(UP).normalized()
		if d.is_zero_approx():
			return
		var ray := PhysicsRayQueryParameters3D.create(a - d * 0.81, a + d * 1.12, MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			var b := SolidPieces.breakable_of(hit.collider)
			if is_instance_valid(b):
				contact_prop(b, hit.position, hit.normal)


func contact_prop(b: Breakable, at: Vector3, n: Vector3) -> void:
	if b.broken or b.has_meta(SOFT) or slabs.size() >= 3 or b.has_meta(&"stone_span"):
		return
	var face := n.normalized()
	if face.is_zero_approx():
		face = -flat_aim()
	var q := {"b":b, "at":at, "n":face, "r":Tuning.f("alchemy.disc_m") * Tuning.f("combo.payload_share"),
		"born":age, "end":age + float(cfg.patch_s), "hard":false, "dents":[], "sunk":false, "packed":false}
	q["reply"] = _wall_blow.bind(q)
	b.set_meta(SOFT, get_instance_id())
	b.hit.connect(q.reply)
	slabs.append(q)
	note("softened", at)
	cue("rain_blown", at)


func _wall_blow(b: Breakable, at: Vector3, j: float, _dir: Vector3, q: Dictionary) -> void:
	if retired or b.broken or not b.has_meta(SOFT) or b.get_meta(SOFT) != get_instance_id() or at.distance_to(q.at) > float(q.r):
		return
	if not q.packed and age - float(q.born) < 0.071:
		return
	if q.dents.size() < 4:
		q.dents.append(at)
	if q.packed:
		b.hp = 0.0
	elif q.hard:
		# Fracture the fired course, never demolish unrelated storeys.
		b.hp -= minf(b.hp_max * 0.35, j * 4.2)
		if b.hp > 0.0:
			_slump(q, true)
	else:
		b.hp -= j * j * Breakable.DAMAGE_K * (1.0 / float(Data.material("clay").hardness) - 1.0)
	note("pottery" if q.hard else "wall_dent", at)
	splash(at, q.n, 13, 2.62, 0.066, Wheel.IVORY if q.hard else Wheel.MUD, 0.83)


func _slump(q: Dictionary, cracked := false) -> void:
	q.sunk = true
	var b: Breakable = q.b
	if b.broken or b.is_queued_for_deletion():
		return
	if b.has_chunk_model and not b.model.is_empty():
		if is_instance_valid(b.structure):
			b.structure.unbatch(b.node)
		b._assemble()
	if not b._chunks.is_empty():
		var options := []
		for i in b._chunks.size():
			var ch: Dictionary = b._chunks[i]
			var d := b.to_global(ch.c).distance_to(q.at)
			if ch.alive and d <= float(q.r):
				options.append([d, i])
		options.sort_custom(func(a, other): return a[0] < other[0])
		var count := 3 if cracked or spec.form == "beam" else 1
		for i in mini(options.size(), mini(count, maxi(0, b._alive_count() - 1))):
			b._release(options[i][1], q.at, Vector3.DOWN, 7.8, 0.39)
		b._let_fall(q.at, Vector3.DOWN, 7.8)
		b._check_carry()
	else:
		# Procedural covers have one collider. Lower its local resistance
		# through the hit listener rather than shrinking its entire body.
		b.hp = maxf(1.0, b.hp - minf(b.hp * 0.18, 7.0))
	splash(q.at, Vector3.DOWN, 11, 1.8, 0.078, Wheel.MUD, 0.44)
	note("slumped", q.at)


func clear_slab(q: Dictionary) -> void:
	if is_instance_valid(q.b):
		if q.b.get_meta(SOFT, 0) == get_instance_id():
			q.b.remove_meta(SOFT)
		if q.b.hit.is_connected(q.reply):
			q.b.hit.disconnect(q.reply)
	q.erase("reply")


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	super(q, dt, read)
	if not read or q.hard or spec.form != "rune":
		return
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not eligible(f) or not accepted_hits.has(id) or q.spots.has(id) or f.in_air() or flat_gap(f, q.at) > float(q.radius):
			continue
		var foot := ground(f.torso.global_position)
		if not foot.is_finite() or not sees(q.at + UP * 0.13, foot + UP * 0.13):
			continue
		q.spots[id] = true
		q.trace.append(foot)
		note("footprint", foot)
		var span := control(f, float(cfg.slow_s))
		if span > 0.0 and not f.has_meta(&"clay_step"):
			var factor := 0.43 if full else 0.65
			f.set_meta(&"clay_step", get_instance_id())
			f.mods.speed = float(f.mods.get("speed", 1.0)) * factor
			tracks[id] = {"f":f, "q":q, "until":age + span, "factor":factor, "foot":foot}


func _lift(id: int) -> void:
	var a: Dictionary = tracks[id]
	if is_instance_valid(a.f) and a.f.get_meta(&"clay_step", 0) == get_instance_id():
		a.f.remove_meta(&"clay_step")
		a.f.mods.speed = float(a.f.mods.get("speed", 1.0)) / float(a.factor)
	tracks.erase(id)


func after(dt: float) -> void:
	super(dt)
	for q: Dictionary in slabs:
		if not q.packed and not q.hard and absf(q.n.y) < 0.65 and not q.sunk and age - float(q.born) >= float(cfg.slump_s):
			_slump(q)
	for id: int in tracks.keys():
		var a: Dictionary = tracks[id]
		if not is_instance_valid(a.f) or not a.f.alive or not Forge.other_side(self, a.f) or age >= float(a.until) or a.q.hard or age >= float(a.q.end) or flat_gap(a.f, a.foot) > 0.92:
			_lift(id)
		elif full:
			carry(a.f, Vector3.ZERO, 18.2, dt)


func finish_floor() -> void:
	for id: int in tracks.keys():
		_lift(id)


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	var changed := false
	for s: Dictionary in stains.values():
		if not s.baked and is_instance_valid(s.p) and s.p.to_global(s.lp).distance_to(at) <= r + s.r:
			s.baked = true
			changed = true
	for q: Dictionary in slabs + fields:
		if not q.hard and q.at.distance_to(at) < float(q.r) + r:
			q.hard = true
			changed = true
	if changed:
		note("baked", at)
		cue("steam_hiss", at)
		splash(at, UP, 11, 2.3, 0.068, Wheel.IVORY, 0.92)


func cold(at: Vector3, r: float) -> void:
	if not full:
		deflect(at, r)


func details(out: Array) -> void:
	for q: Dictionary in slabs:
		if q.packed:
			continue
		var side: Vector3 = (q.n as Vector3).cross(UP).normalized() if absf(q.n.y) < 0.89 else Vector3.RIGHT
		var down := (q.n as Vector3).cross(side)
		var palette := Wheel.IVORY if q.hard else Wheel.MUD
		var t := age - float(q.born)
		var slump := 0.04 if q.hard else clampf(t / float(cfg.slump_s), 0.0, 1.0)
		for i in range(-5, 6):
			var hung := slump * (0.153 + 0.17 * sin(3.56 * i + 1.7))
			for j in range(-4, 5):
				if i*i + j*j > 25 or (q.sunk and i*i + j*j < 5):
					continue
				var p: Vector3 = q.at + side * i * 0.139 + down * j * 0.163 + q.n * (0.044 + hung * 0.16) - UP * hung
				var shade: Color = palette[absi(3 * i + j) % 3]
				for dent: Vector3 in q.dents:
					if p.distance_to(dent) < 0.245:
						p -= q.n * 0.071
						shade = palette[0]
				out.append(VoxelShape.cube(p, 0.168, shade, 0.47))
			if not q.hard and i % 2:
				var u := fposmod(t * 1.33 + i * 0.62, 1.0)
				var p: Vector3 = q.at + side * i * 0.141 + q.n * 0.14 - UP * (0.34 + hung + 0.63 * u * u)
				out.append(VoxelShape.cube(p, 0.12 - u * 0.054, Wheel.OCHRE, 0.54))
