extends RefCounted
## The saw on its edge: it comes down on the floor in front of the hand, rolls, and goes through what stands there. What it takes
## out is everything of a thing under its own height and near its line, so the rest of the thing comes down after it. Each cut
## costs it pace; at walking pace it wobbles, falls on its side and lies there. Stone is only scored, and stops it.
## One row: {p (its place and way, in no list), r, k, left, met, sawn, lie, lean, spin, blunt, plate, drop}
const Field := preload("res://scripts/duel/pairs/iron_field.gd")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Art := preload("res://scripts/duel/pairs/disc_saw_art.gd")
const UP := Vector3.UP
const HARD := ["stone", "marble", "slate", "earth"]


static func send(c: Node, from: Vector3, way: Vector3, k: float, reach: float, r: float, mps: float, plate: VoxelPart = null) -> Dictionary:
	way = way.slide(UP).normalized()
	if way.is_zero_approx():
		way = c.flat_aim()
	var p := SolidPieces.Piece.new()
	p.pos = from
	p.vel = way * mps
	p.radius = r
	p.school = "metal"
	p.caster = c.source
	p.state = SolidPieces.FLY
	var d := {"p": p, "r": r, "k": k, "left": reach, "met": {}, "sawn": [], "lie": -1.0, "lean": 0.0, "spin": 0.0, "way": way,
		"plate": plate, "drop": 0.0, "born": c.age, "trail": from, "n": 0}
	c.rolls.append(d)
	return d


static func step(c: Node, d: Dictionary, dt: float) -> bool:
	var p: SolidPieces.Piece = d.p
	if float(d.lie) >= 0.0:
		d.lean = minf(PI * 0.5, float(d.lean) + dt * (1.4 + float(d.lean) * 7.0))
		_settle(c, d, dt)
		return c.age < float(d.lie) + float(c.cfg.lie_s)
	var pace := p.vel.slide(UP).length()
	if float(d.left) <= 0.0 or pace < float(c.cfg.fall_mps):
		lay(c, d)
		return true
	_steer(c, d, dt)
	if p.state != SolidPieces.FLY:
		return false
	d.spin += pace / float(d.r) * dt
	d.lean = sin(float(d.spin) * 0.5) * 0.35 * clampf(1.0 - (pace - float(c.cfg.fall_mps)) / 3.0, 0.0, 1.0)
	var go := pace * dt
	while go > 0.0001 and float(d.lie) < 0.0:
		var bit := minf(go, 0.1)
		go -= bit
		if not _forward(c, d, bit):
			break
	var v := p.vel.slide(UP)
	p.vel = v.move_toward(Vector3.ZERO, float(c.cfg.drag_mps2) * dt)
	_settle(c, d, dt)
	if (d.trail as Vector3).distance_to(p.pos) > 0.09 and float(d.drop) == 0.0:
		d.trail = p.pos
		c.groove(p.pos - UP * float(d.r), d.way)
		d.n += 1
		if int(d.n) % 3 == 0:
			c.sparks(p.pos - UP * float(d.r) * 0.95, -(d.way as Vector3) + UP * 0.7, 2, 3.4)
	return true


## Its edge on the floor. It falls to it from the hand, and off a step.
static func _settle(c: Node, d: Dictionary, dt: float) -> void:
	var p: SolidPieces.Piece = d.p
	var under := _under(c, d, p.pos)
	var high := lerpf(float(d.r), 0.05, float(d.lean) / (PI * 0.5) if float(d.lie) >= 0.0 else 0.0)
	if not under.is_finite():
		d.drop += 9.8 * dt
		p.pos.y -= float(d.drop) * dt
		if float(d.drop) > 12.0:
			d.left = 0.0
			d["gone"] = true
		return
	if p.pos.y > under.y + high + 0.02:
		d.drop += 26.0 * dt
		p.pos.y = maxf(under.y + high, p.pos.y - float(d.drop) * dt)
		if p.pos.y <= under.y + high + 0.001 and float(d.drop) > 1.0:
			c.sparks(under + UP * 0.03, UP - (d.way as Vector3) * 0.6, 9, 3.6)
			c.cue("brand_clang", under)
			d.drop = 0.0
	else:
		p.pos.y = under.y + high
		d.drop = 0.0


## The floor below it: never the shelf or the seat of something it is sawing through.
static func _under(c: Node, d: Dictionary, at: Vector3) -> Vector3:
	var skip: Array[RID] = []
	for b in d.sawn:
		if is_instance_valid(b):
			skip.append(b.get_rid())
	var world: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
	for i in 5:
		var q := PhysicsRayQueryParameters3D.create(at + UP * 0.05, at - UP * 4.0, VoxelPart.LAYER_WORLD, skip)
		var hit := world.intersect_ray(q)
		if hit.is_empty():
			break
		var b := hit.collider as Breakable
		if b == null or b.masonry or b.kind in HARD:
			return hit.position
		skip.append(hit.rid)
	return Vector3.INF


static func _steer(c: Node, d: Dictionary, dt: float) -> void:
	var p: SolidPieces.Piece = d.p
	if Field.field(c, p, Field.active(c), dt) or d.get("blunt", false) or p.has_meta(&"lightning_bent"):
		d.way = p.vel.slide(UP).normalized() if not p.vel.slide(UP).is_zero_approx() else d.way
		return
	var focus: Array = c._metal
	if is_instance_valid(d.plate) and not d.plate.severed and not d.plate.missing:
		focus = [{"at": d.plate.global_position}]
	elif c.spec.form not in ["burst"]:
		focus = focus.filter(func(q): return q.has("f"))        # (iron that somebody wears, not the yard's lanterns)
	var pace := p.vel.slide(UP).length()
	if Iron.steer(c, p, focus, dt, float(c.cfg.spread_deg) if c.spec.form == "burst" else float(c.cfg.steer_deg)) and not c.told.has("bent"):
		c.note("bent", p.pos)
	var v := p.vel.slide(UP)
	if not v.is_zero_approx():
		d.way = v.normalized()
	p.vel = (d.way as Vector3) * pace


static func _forward(c: Node, d: Dictionary, step_m: float) -> bool:
	var p: SolidPieces.Piece = d.p
	var way: Vector3 = d.way
	touch(c, d)
	if float(d.lie) >= 0.0 or p.state != SolidPieces.FLY:
		return false
	var hit := ahead(c, d, p.pos, way, float(d.r) + step_m)
	if not hit.is_empty() and not meet(c, d, hit):
		return false
	p.pos += way * step_m
	d.left -= step_m
	return true


## The first solid thing at its axle's height or by its foot. What it has gone through already does not count.
static func ahead(c: Node, d: Dictionary, at: Vector3, way: Vector3, far: float) -> Dictionary:
	var skip: Array[RID] = []
	for b in d.sawn:
		if is_instance_valid(b):
			skip.append(b.get_rid())
	var world: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
	for h: float in [0.0, -0.6, 0.45, 0.9]:
		var from := at + UP * h * float(d.r)
		var q := PhysicsRayQueryParameters3D.create(from, from + way * far, VoxelPart.LAYER_WORLD, skip)
		var hit := world.intersect_ray(q)
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.6:
			return hit
	# A seat or a low shelf lies between those lines: down along its own front edge.
	var front := at + way * far
	var down := PhysicsRayQueryParameters3D.create(front + UP * 0.95 * float(d.r), front - UP * 0.72 * float(d.r), VoxelPart.LAYER_WORLD, skip)
	var flat := world.intersect_ray(down)
	if not flat.is_empty() and flat.collider is Breakable and not (flat.collider as Breakable).masonry:
		flat.normal = -way
		return flat
	return {}


## True when it goes on through it.
static func meet(c: Node, d: Dictionary, hit: Dictionary) -> bool:
	var p: SolidPieces.Piece = d.p
	var b := hit.collider as Breakable
	if b == null or b.masonry or b.kind in HARD or d.get("blunt", false):
		if b != null:
			b.struck(hit.position, 9.0, d.way)
		c.sparks(hit.position, (hit.normal as Vector3) + UP * 0.6, 16, 4.4)
		c.cue("brand_clang", hit.position)
		c.home.scar.mark((hit.position as Vector3).lerp(p.pos, 0.1), 0.3, "char")
		c.note("cover", hit.position)
		p.vel = Vector3.ZERO
		lay(c, d)
		return false
	d.sawn.append(b)
	through(c, b, hit.position, d.way, float(d.r) * 2.0)
	var v := p.vel.length() - (float(c.cfg.iron_mps) if b.kind in ["iron", "bronze"] else clampf(float(b.hp_max) / 45.0, float(c.cfg.thing_mps[0]), float(c.cfg.thing_mps[1])))
	p.vel = (d.way as Vector3) * maxf(v, 0.0)
	return true


## Everything of `b` under `tall` and near the line comes off; what it carried comes down by the prop's own rules.
static func through(c: Node, b: Breakable, at: Vector3, way: Vector3, tall: float) -> void:
	if b.broken:
		return
	var floor_y := at.y - tall * 0.5
	var under: Vector3 = c.ground(at - way * 0.2)
	if under.is_finite():
		floor_y = under.y
	var kind := b.kind
	var riders := []
	for f: Fighter in c.others():
		if not f is Creature and f.state == "stand" and b.global_position.distance_to(f.torso.global_position) < b.reach() + 1.6:
			var foot: Vector3 = c.ground(f.torso.global_position)
			if foot.is_finite() and foot.y > floor_y + 0.3:
				riders.append(f)
	b.hit.emit(b, at, 24.0, way)
	b._assemble()
	b._hits += 1
	var side := way.cross(UP)
	var took := 0
	for i in b._chunks.size():
		var q: Dictionary = b._chunks[i]
		if not q.alive:
			continue
		var w: Vector3 = b.to_global(q.c)
		var off := (w - at).dot(side)
		if absf(off) < float(c.cfg.cut_m) and w.y < floor_y + tall * 1.25:
			b._release(i, at - way * 0.1 - side * signf(off) * 0.25, way, 7.0, 0.45)
			took += 1
	if took == 0:
		b.struck(at, 26.0, way)
	elif not b.broken:
		b._let_fall(at, way, 8.0)
		if not b.broken and b._alive_count() <= maxi(1, b._chunks.size() / 4):
			b.collapse(at, way, 10.0)
	var chip: Color = Breakable.KINDS.get(kind, Breakable.KINDS.wood).chip
	c.splash(at, UP - way * 0.7, 14, 3.4, 0.05, [chip.lightened(0.25), chip, chip.lightened(0.4)])
	c.sparks(at, UP * 0.8 - way, 12 if kind != "iron" else 22, 5.2)
	c.cue("splinter_burst" if kind in ["wood", "straw"] else "brand_clang", at)
	c.cue("brand_sizzle", at)
	c.sawn_n += 1
	c.note("sawn", b.model)
	for f: Fighter in riders:
		if is_instance_valid(f) and RuneTrap.claim_control(f, float(c.cfg.tip_s)):
			f.fall(float(c.cfg.tip_s))
			c.note("tipped", f)


## Shins, and whatever else of a body is as low as it is. A leap over it is a leap over it.
static func touch(c: Node, d: Dictionary) -> void:
	var p: SolidPieces.Piece = d.p
	for f: Fighter in c.others():
		var id := f.get_instance_id()
		if d.met.has(id) or (f.torso.global_position - p.pos).slide(UP).length() > 1.5 + float(d.r) + (2.5 if f is Creature else 0.0):
			continue
		# (Its lower two thirds bite: a leap of half a metre clears it.)
		var part: VoxelPart = c.brushes(f, p.pos - UP * 0.35 * float(d.r), float(d.r) * 0.75)
		if part == null:
			continue
		if not f is Creature:
			var shin: VoxelPart = c.leg(f)
			part = shin if is_instance_valid(shin) else part
		d.met[id] = true
		var plate: VoxelPart = Iron.armour(f) if not d.get("blunt", false) else null
		# On iron it climbs: the plate is what it is after.
		var target: VoxelPart = plate if plate != null and not f is Creature else part
		c._contact(f, target, _front(target, d.way) if target == plate else part.to_global(part.to_local(p.pos).clamp(-part.half_ext, part.half_ext)), d.way, float(d.k), d.get("blunt", false) or p.has_meta(&"lightning_bent"))
		if c.blocked.has(id):
			p.vel = Vector3.ZERO
			lay(c, d)
			return
		c.sparks(p.pos + (d.way as Vector3) * float(d.r), UP - (d.way as Vector3), 10, 4.0)
		if plate != null and target == plate and c.gnaws:
			p.state = SolidPieces.GONE        # (it is in his plate now)
			return
		p.vel = (d.way as Vector3) * maxf(0.0, p.vel.length() - float(c.cfg.body_mps))


## The face of a part that looks at what comes along `way`.
static func _front(p: VoxelPart, way: Vector3) -> Vector3:
	return p.to_global(p.to_local(p.global_position - way * 0.6).clamp(-p.half_ext, p.half_ext))


static func lay(c: Node, d: Dictionary) -> void:
	if float(d.lie) >= 0.0:
		return
	d.lie = c.age
	(d.p as SolidPieces.Piece).vel = Vector3.ZERO
	c.note("lay", d.p.pos)
	c.cue("brand_clang", d.p.pos)


static func look(c: Node, d: Dictionary) -> void:
	if not d.has("node"):
		d["node"] = Art.disc(c, float(d.r))
	Art.set_disc(d.node, d.p.pos, d.way, float(d.r), float(d.spin), float(d.lean), d.get("blunt", false))
