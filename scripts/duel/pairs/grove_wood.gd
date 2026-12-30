extends RefCounted
## A stand is one wall slot, made of independently breakable trunks. No
## volumes inside the forest: the openings are real, and either seat fits.
const UP := Vector3.UP
const Art := preload("res://scripts/duel/pairs/grove_art.gd")
var cast: Node3D
var cfg: Dictionary
var trees: Array[Dictionary] = []
var stumps: Array[Dictionary] = []       # Only the live stand can resprout them.
var planted := 0
var cover: SpellFx
var expires := INF


func _init(pair: Node3D) -> void:
	cast = pair
	cfg = pair.cfg


func _available(at: Vector3, width: float, high: float) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(width, high - 0.12, width)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, at + UP * (high + 0.12) * 0.5)
	q.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE
	return cast.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func seed(at: Vector3, scale_k: float) -> void:
	var width := float(cfg.width_m) * scale_k
	var high := float(cfg.height_m) * scale_k * (1.0 + 0.07 * sin(2.1 * planted))
	if not _available(at, width, high):
		return
	for other: Dictionary in trees:
		if (other.at as Vector3).distance_to(at) < (width + float(other.width)) * 0.5:
			return
	trees.append({"at": at, "width": width, "tall": high, "n": planted, "t": 0.0, "rise": 0.0,
		"body": null, "wet": float(cfg.wet_s), "frost": 0.0, "burn": 0.0, "pid": -1})
	planted += 1


func _wall() -> void:
	if cover != null:
		return
	expires = cast.age + float(cfg.life_s)
	cover = SpellFx.new()
	cover.name = "GroveCover"
	cast.add_child(cover)
	var spells: DuelSpells = cast.court.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null:
		# The normal wall queue calls finish_now on its oldest member.
		spells._track_wall(cast.ev.slot, cover)


func _room_full() -> bool:
	if cover == null or cast.duel != null:
		return false
	# The campaign has a separate field list. Never delete another
	# spell's field. Give it priority and fold the oldest stand instead.
	var slots := 1
	for field: Dictionary in cast.home.room.d.projectiles._fields:
		if not field.enemy and field.spec.form == "wall":
			slots += 1
	for other: Variant in cast.home.casts:
		if is_instance_valid(other) and other.cast_id > cast.cast_id and not other.retired and other.has_meta(&"briar_cover"):
			var briar: Variant = other.get_meta(&"briar_cover")
			if is_instance_valid(briar) and not briar.done:
				slots += 1
			continue
		if is_instance_valid(other) and other.cast_id > cast.cast_id and not other.retired and (other.spec.subject + "+" + other.spec.payload) in ["nature+water","water+nature","ice+nature"] \
				and other.get("stand") != null and other.stand.cover != null and not other.stand.cover.done:
			slots += 1
	return slots > Tuning.i("duel.max_walls")


func _grow(s: Dictionary) -> void:
	var at: Vector3 = s.at
	if not _available(at, s.width, s.tall):
		trees.erase(s)
		return
	_wall()
	var solid := CylinderShape3D.new()
	solid.height = float(s.tall) * float(s.rise)
	solid.radius = float(s.width) * 0.5
	var b := Breakable.make(cast, "", "wood", at, 0.0, solid, UP * solid.height * 0.5, [], {}, false, float(cfg.wood_hp_k))
	b.has_chunk_model = false
	if s.has("spring_k"):
		b.hp = minf(b.hp, b.hp_max * float(s.spring_k))
	# A growing prop outlives other broken props. Never recycle a map
	# pid (Matter keys its moisture and its burning wood by that id).
	b.set_meta(&"ord_live_hedge",true)
	b.pid = 1000000 + posmod(int(cast.cast_id), 1000000) * 64 + int(s.n)
	s.pid = b.pid
	s.body = b
	if is_instance_valid(Matter.current):
		Matter.current.prop_state(b).wet = _wetness()
	cast.home.scar.mark(at, float(s.width) * 0.67, "soil")
	cast.note("wood", planted)


func _wetness() -> float:
	return minf(1.0, Tuning.f("matter.douse_wet") + float(cfg.wet_s) * Tuning.f("matter.dry_per_s"))


func step(dt: float) -> void:
	if cover != null and (cover.done or cast.age >= expires or _room_full()):
		clear()
		return
	for s: Dictionary in trees.duplicate():
		s.t = float(s.t) + dt
		s.rise = smoothstep(0.0, float(cfg.rise_s), s.t)
		if int(s.pid) < 0:
			if float(s.rise) > 0.12:
				_grow(s)
			continue
		if not is_instance_valid(s.body) or s.body.broken:
			_fell(s, "broken")
			continue
		var b: Breakable = s.body
		if float(s.t) <= float(cfg.rise_s) + dt:
			var cyl := b.whole_shape.shape as CylinderShape3D
			cyl.height = float(s.tall) * float(s.rise)
			b.whole_shape.position = UP * cyl.height * 0.5
		s.wet = maxf(0.0, float(s.wet) - dt)
		s.frost = maxf(0.0, float(s.frost) - dt)
		# Matter also receives ordinary impacts and contact with burning
		# furniture. Re-wetting a burning trunk saves it before it falls.
		if is_instance_valid(Matter.current):
			var ps := Matter.current.prop_state(b)
			if float(ps.wet) >= Tuning.f("matter.douse_wet"):
				s.wet = maxf(float(s.wet), 0.01)
			if ps.burning and float(s.burn) <= 0.0:
				s.burn = float(cfg.burn_s)
			elif not ps.burning:
				s.burn = 0.0
		if float(s.burn) > 0.0:
			s.burn = float(s.burn) - dt
			if float(s.burn) <= 0.0:
				_fell(s, "burnt")
	if trees.is_empty() and cover != null:
		cover.finish_now()


func _touches(s: Dictionary, at: Vector3, r: float) -> bool:
	var base: Vector3 = s.at
	var p := base + UP * clampf(at.y - base.y, 0.0, float(s.tall) * float(s.rise))
	return at.distance_squared_to(p) <= pow(r + float(s.width) * 0.5, 2)


func fire(at: Vector3, r: float) -> void:
	for s: Dictionary in trees:
		if not _touches(s, at, r) or not is_instance_valid(s.body):
			continue
		var b: Breakable = s.body
		if float(s.frost) > 0.0:
			s.frost = 0.0
			s.wet = float(cfg.wet_s)
			if is_instance_valid(Matter.current):
				Matter.current.prop_state(b).wet = _wetness()
		if is_instance_valid(Matter.current):
			Matter.current.contact_prop(b, at, "fire")
		if float(s.wet) > 0.0:
			cast.note("steamed")
			cast.splash(at, UP, 8, 1.3, 0.09, Art.RAIN, 0.2, 1.0)
		else:
			s.burn = float(cfg.burn_s) if float(s.burn) <= 0.0 else s.burn
			cast.note("kindled")


func water(at: Vector3, r: float) -> void:
	for s: Dictionary in trees:
		if _touches(s, at, r):
			s.burn = 0.0
			s.wet = float(cfg.wet_s)
			if is_instance_valid(s.body) and is_instance_valid(Matter.current):
				Matter.current.contact_prop(s.body, at, "water")
				Matter.current.prop_state(s.body).wet = _wetness()
			cast.note("watered")


func freeze(at: Vector3, r: float) -> void:
	for s: Dictionary in trees:
		if _touches(s, at, r):
			s.burn = 0.0
			s.frost = float(cfg.frost_s)
			if is_instance_valid(s.body) and is_instance_valid(Matter.current):
				Matter.current.contact_prop(s.body, at, "ice")
			cast.note("brittle")


func shatter(at: Vector3, r: float) -> void:
	for s: Dictionary in trees.duplicate():
		if float(s.frost) > 0.0 and _touches(s, at, r):
			_fell(s, "shattered")


func cut(a: Vector3, b: Vector3, r: float) -> void:
	var nearest := INF
	var trunk := {}
	for s: Dictionary in trees:
		var at: Vector3 = s.at
		var top := at + UP * maxf(0.12, float(s.tall) * float(s.rise))
		var p := Geometry3D.get_closest_point_to_segment(b, at, top)
		if a != b:
			p = Geometry3D.get_closest_points_between_segments(a, b, at, top)[1]
		var edge := Geometry3D.get_closest_point_to_segment(p, a, b) if a != b else b
		if p.distance_to(edge) <= r + float(s.width) * 0.5 and a.distance_to(p) < nearest:
			trunk = s
			nearest = a.distance_to(p)
	if not trunk.is_empty():
		_fell(trunk, "felled")


func ice_points() -> Array:
	var out := []
	for s: Dictionary in trees:
		if float(s.frost) > 0.0:
			out.append(s.at + UP * float(s.tall) * 0.7)
	return out


func _forget(s: Dictionary) -> void:
	var m := Matter.current
	if int(s.pid) >= 0 and is_instance_valid(m) and m.props.has(s.pid):
		if m.surface.fires.has(s.pid):
			m.surface._out(s.pid)
		m.props.erase(s.pid)


func _fell(s: Dictionary, reason: String) -> void:
	var charred := reason == "burnt"
	var at: Vector3 = s.at
	var frost := float(s.frost) > 0.0
	_forget(s)
	if is_instance_valid(s.body) and not s.body.broken:
		s.body.away()
	trees.erase(s)
	if reason != "withered":
		if not s.has("spring_k"):
			stumps.append({"at":at, "width":s.width, "burnt":charred})
		cast.cue("ice_crack" if frost else "root_snap", at)
		cast.splash(at + UP * 0.92, UP, 24, 2.25, 0.14, Art.FIRE if charred else (Art.ICE if frost else Art.LEAVES))
		cast.home.scar.mark(at, 0.46, "char" if charred else ("frost" if frost else "soil"))
		cast.note(reason, at)


func clear() -> void:
	for s: Dictionary in trees.duplicate():
		_fell(s, "withered")
	stumps.clear()
	if cover != null:
		cover.finish_now()


func dispose() -> void:
	# Children are already leaving the tree at this point.
	for s: Dictionary in trees:
		_forget(s)
