extends "res://scripts/duel/pairs/gravity_cast.gd"
## A pointed blow with one payment per body. Ice structures occupy one
## wall slot per cast and only grow into space that is actually empty.
const Facet := preload("res://scripts/duel/pairs/gravity_ice_art.gd")
var posts := []
var cover: SpellFx
var retired_wall := false
var _serial := 0
var _next_support := 0.0


func release_look() -> Dictionary:
	return {"chunks":Facet.COLD, "sparks":[Facet.WHITE, Facet.SEA], "light":Facet.LAKE if spec.subject == "gravity" else Facet.VIOLET, "n":13}


func _impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.severed or p.missing or p.fighter != f:
		return false
	d = flat_aim() if d.is_zero_approx() else d.normalized()
	if not sky and warded(f, d, at, "ice"):
		return false
	var crown := p == f.head and not f is Creature
	var share_k := clampf(k, 0.0, 1.0) * (0.39 if crown else 1.0)
	var h := blow(f, p, at, d, budget * float(cfg.hit_k) * share_k, spec.subject, "stab")
	if h == null:
		return false
	# Chill the edge without applying SpellHits' separate cold slow.
	# The swing or one shoulder lock spends this cast's control.
	h.set_meta(&"school_trial", true)
	if not sky or crown or p == f.torso or spec.size_class != RecognitionResult.Size.LARGE or k < 0.6:
		h.set_meta(&"bone_safe", true)
	h.set_meta(&"wsz", 0.43 if crown else 0.61)
	var depth := clampf(sqrt(k * spec.power), 0.55, 1.0) * (0.47 if crown else 1.0)
	h.set_meta(&"depth_k", depth)
	eats(h, float(cfg.pit_m) * depth)
	var across := d.slide(UP).normalized()
	if across.is_zero_approx():
		across = flat_aim()
	var dv := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.68, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, across, dv, Facet.coating(sky), spec.subject)
	ClothLayer.frost(f, p, at, 0.36)
	splash(at, -d, 11, 2.4, 0.062, Facet.COLD, 0.65, 0.91)
	note("pressure", f.get_instance_id())
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	note("puncture", {"p":p, "at":at, "way":d, "J":h.momentum()})
	landed(f, p, false)
	return true


func _slot() -> void:
	if cover != null:
		return
	cover = SpellFx.new()
	cover.name = "GlacierCover"
	add_child(cover)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null:
		spells._track_wall(ev.slot, cover)


func _crowded() -> bool:
	if not is_instance_valid(cover) or cover.done:
		return true
	if duel != null:
		return false
	var slots := 1
	for field: Dictionary in home.room.d.projectiles._fields:
		if not field.enemy and field.spec.form == "wall":
			slots += 1
	for c: Variant in home.casts:
		if not is_instance_valid(c) or c.retired or c.source != source or c.cast_id <= cast_id:
			continue
		if c.has_method("glacier_cover") and c.glacier_cover():
			slots += 1
		elif c.spec.form == "wall":
			slots += 1
	return slots > Tuning.i("duel.max_walls")


func glacier_cover() -> bool:
	return is_instance_valid(cover) and not cover.done and not posts.is_empty()


func _plant(at: Vector3, big: bool, point: bool) -> bool:
	if not at.is_finite() or retired or retired_wall:
		return false
	var width := float(cfg.pillar_w if big else cfg.post_w)
	var height := float(cfg.pillar_h if big else cfg.post_h)
	var shape: Shape3D
	if point:
		var spike := ConvexPolygonShape3D.new()
		var hull := PackedVector3Array([UP * height])
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 6.0)
			hull.append(d * width * 0.39)
			hull.append(d * width * 0.49 + UP * height * 0.57)
		spike.points = hull
		shape = spike
	else:
		var block := BoxShape3D.new()
		block.size = Vector3(width, height, width * 0.81)
		shape = block
	var offset := UP * (0.045 if point else 0.045 + height * 0.5)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at + offset)
	query.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		note("occupied", at)
		return false
	for old: Dictionary in posts:
		if (at - (old.at as Vector3)).length() < (width + float(old.w)) * 0.57:
			return false
	_slot()
	if _crowded():
		retired_wall = true
		return false
	var body := Breakable.make(self, "", "ice", at, 0.0, shape, offset, [], {}, false, float(cfg.ice_hp_k) * (1.68 if big else 1.0))
	body.has_chunk_model = false
	_serial += 1
	body.pid = 176000000 + posmod(cast_id, 1000000) * 16 + _serial
	body.local_box = AABB(Vector3(-width * 0.5, 0.04, -width * 0.5), Vector3(width, height, width))
	posts.append({"at":at, "w":width, "h":height, "body":body, "pid":body.pid, "point":point, "born":age, "end":age + float(cfg.span_s)})
	note("planted", body)
	return true


func _lose(post: Dictionary, why: String) -> void:
	posts.erase(post)
	if is_instance_valid(Matter.current):
		Matter.current.props.erase(post.pid)
	if is_instance_valid(post.body) and not post.body.broken and post.body.is_inside_tree():
		post.body.away()
	if why != "removed" and not retired:
		splash(post.at + UP * 0.81, UP, 18, 2.16, 0.086, Facet.COLD, 0.49, 0.77)
		cue("steam_hiss" if why == "melted" else "ice_crack", post.at)
		note(why, post.at)


func _erase_post(at: Vector3, r: float, why: String) -> void:
	for q: Dictionary in posts.duplicate():
		var near_at := Geometry3D.get_closest_point_to_segment(at, q.at, q.at + UP * float(q.h))
		if at.distance_to(near_at) <= r + float(q.w) * 0.5:
			_lose(q, why)


func shatter(at: Vector3, r: float) -> void:
	if not retired:
		_erase_post(at, r, "broken")


func flame(at: Vector3, r: float) -> void:
	if not retired:
		_erase_post(at, r, "melted")
		if posts.is_empty() and is_instance_valid(cover):
			cover.finish_now()
			retired_wall = true


func after(_dt: float) -> void:
	if posts.is_empty():
		if is_instance_valid(cover) and not cover.done:
			cover.finish_now()
			retired_wall = true
		return
	if _crowded():
		retired_wall = true
	var support := age >= _next_support
	if support:
		_next_support = age + 0.13
	for q: Dictionary in posts.duplicate():
		if not is_instance_valid(q.body) or q.body.broken:
			_lose(q, "broken")
		elif retired_wall or age >= float(q.end):
			_lose(q, "removed")
		elif support:
			# A broken bridge cannot leave a spike hanging over the gap.
			var omit: Array[RID] = [q.body.get_rid()]
			var test := PhysicsRayQueryParameters3D.create(q.at + UP * 0.11, q.at - UP * 0.18, MASK, omit)
			if get_world_3d().direct_space_state.intersect_ray(test).is_empty():
				_lose(q, "crumbled")
	if posts.is_empty() and is_instance_valid(cover):
		cover.finish_now()
		retired_wall = true


func busy() -> bool:
	return super() or not posts.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	for q: Dictionary in posts.duplicate():
		_lose(q, "removed")
	if is_instance_valid(cover):
		cover.finish_now()


func paint(out: Array) -> void:
	Facet.paint(self, out)


func glows() -> Array:
	var a := marks + fields + posts
	if a.is_empty():
		return []
	return [{"at":a[0].at + UP * 0.61, "e":1.17, "r":2.28, "c":Facet.LAKE if sky else Facet.VIOLET}]
