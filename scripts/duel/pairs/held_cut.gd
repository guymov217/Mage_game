extends Node3D
## One flat cut that is not noticed yet. A thing it went through stands whole for a second with a hair of light round it; then all
## that is above the cut moves off along it as one body, slowly, and falls and breaks as any piece does. What is left has a pale,
## smooth face. Walls and pillars that carry something only take the line.
## One row: {b (a Breakable) or body (a thing in flight), at, n, slide, born, line, state, top, ...}
const UP := Vector3.UP
const LINE := "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled, blend_add; uniform float k = 1.0; void fragment(){ ALBEDO = vec3(1.0, 0.98, 1.0) * k; ALPHA = k; }"
var c: Node
var rows: Array = []
var done := {}                          # what this cast has cut already
static var _lit: Shader


static func of(cast: Node) -> Node3D:
	var h: Node3D = (load("res://scripts/duel/pairs/held_cut.gd") as GDScript).new()
	h.c = cast
	h.top_level = true
	cast.add_child(h)
	h.global_transform = Transform3D.IDENTITY
	return h


func busy() -> bool:
	return not rows.is_empty()


func count() -> int:
	return done.size()


## The things a plane meets: those within `half` of the line from `from` along `way`, up to `far`, nearest first. Bare masonry ends it.
func along(from: Vector3, way: Vector3, n: Vector3, half: float, far: float) -> Array:
	var q := PhysicsRayQueryParameters3D.create(from, from + way * far, VoxelPart.LAYER_WORLD)
	var skip: Array[RID] = []
	for i in 8:
		q.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		if hit.collider is Breakable and not (hit.collider as Breakable).masonry:
			skip.append((hit.collider as Breakable).get_rid())
			continue
		far = from.distance_to(hit.position) + 0.05
		break
	var side := n.cross(way).normalized()
	var out := []
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or not b.is_inside_tree() or done.has(b.get_instance_id()):
			continue
		var d := b.global_position - from
		var t := d.dot(way)
		var wide := b.reach()
		if t + wide < 0.2 or t - wide > far or absf(d.dot(side)) > half + wide * 0.7:
			continue
		if spans(b, from, n):
			out.append([maxf(0.0, t - wide * 0.5), b])
	out.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1].pid < b[1].pid))
	return out


static func box(b: Breakable) -> AABB:
	var t := Breakable.template(b.model) if b.has_chunk_model else {}
	if t.is_empty():
		return AABB(Vector3(-b.reach(), 0.0, -b.reach()), Vector3(b.reach() * 2.0, 1.0, b.reach() * 2.0)) if b.local_box.size == Vector3.ZERO else b.local_box
	if not b.has_meta(&"cut_box"):
		var a := AABB()
		var first := true
		for i in (t.names as Array).size():
			var mi := Breakable.piece_mesh(t, i)
			var one := mi.mesh.get_aabb()
			mi.free()
			a = one if first else a.merge(one)
			first = false
		b.set_meta(&"cut_box", a)
	return b.get_meta(&"cut_box")


static func spans(b: Breakable, at: Vector3, n: Vector3) -> bool:
	var a := box(b)
	var lo := INF
	var hi := -INF
	for i in 8:
		var h := (b.to_global(a.get_endpoint(i)) - at).dot(n)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return lo < -0.05 and hi > 0.05


static func can(b: Breakable) -> bool:
	return is_instance_valid(b) and not b.broken and not b.masonry and b.has_chunk_model


## The cut itself: nothing moves. `slide`: which way the upper part will go.
func mark(b: Breakable, at: Vector3, n: Vector3, slide: Vector3, apart := false) -> bool:
	if not is_instance_valid(b) or b.broken or done.has(b.get_instance_id()):
		return false
	done[b.get_instance_id()] = true
	if not can(b):
		c.home.scar.mark(at, 0.2, "frost")
		c.note("line_only", b.model)
		return false
	if not spans(b, at, n):
		return false
	b._assemble()
	if b._chunks.is_empty():
		return false
	var e := {"b": b, "at": at, "n": n, "slide": (slide - n * slide.dot(n)).normalized(), "born": c.age, "state": "whole", "cut": {}, "apart": apart, "ends": []}
	var ln := b.global_basis.inverse() * n
	var lp := b.to_local(at)
	var pale: Color = (Breakable.KINDS.get(b.kind, Breakable.KINDS.wood).chip as Color).lightened(0.45)
	for i in b._chunks.size():
		var q: Dictionary = b._chunks[i]
		if not q.alive or not is_instance_valid(q.node):
			continue
		var mesh: Mesh = (q.node as MeshInstance3D).mesh
		var two := clip(mesh, lp, ln.normalized(), pale, paints(q.node))
		if not two.is_empty():
			e.cut[i] = two
			e.ends.append_array(two.rim)
	e["line"] = _hair(e.ends, b.global_transform)
	rows.append(e)
	c.note("standing", b.model)
	c.cue("snow_glint", at)
	return true


func _hair(rim: Array, xf: Transform3D) -> MeshInstance3D:
	if rim.is_empty() or DisplayServer.get_name() == "headless":
		return null
	if _lit == null:
		_lit = Shader.new()
		_lit.code = LINE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in rim:                                        # a thin cross-shaped thread along each edge of the cut
		var a: Vector3 = xf * (s[0] as Vector3)
		var b: Vector3 = xf * (s[1] as Vector3)
		var d := (b - a)
		if d.length() < 0.002:
			continue
		var u := d.cross(UP).normalized() * 0.0065
		if u.is_zero_approx():
			u = Vector3.RIGHT * 0.0065
		for w: Vector3 in [u, UP * 0.0065]:
			for v: Vector3 in [a - w, b - w, b + w, a - w, b + w, a + w]:
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = _lit
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## What each face of a drawn thing is painted with, its own paint over the model's.
static func paints(mi: MeshInstance3D) -> Array:
	return range(mi.mesh.get_surface_count()).map(func(s: int) -> Material: return mi.get_active_material(s)) if mi.mesh != null else []


## A mesh in two at a plane, each half with a flat pale face where it was cut. {} when the plane does not go through it.
static func clip(mesh: Mesh, at: Vector3, n: Vector3, pale: Color, paint_ := []) -> Dictionary:
	if mesh == null:
		return {}
	var bb := mesh.get_aabb()
	var lo := INF
	var hi := -INF
	for i in 8:
		var h := (bb.get_endpoint(i) - at).dot(n)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	if lo > -0.004 or hi < 0.004:
		return {}
	var up := ArrayMesh.new()
	var down := ArrayMesh.new()
	var rim := []
	var clouds := [PackedVector3Array(), PackedVector3Array()]
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var ar := mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var ns: Variant = ar[Mesh.ARRAY_NORMAL]
		var cs: Variant = ar[Mesh.ARRAY_COLOR]
		var uv: Variant = ar[Mesh.ARRAY_TEX_UV]
		var ix: Variant = ar[Mesh.ARRAY_INDEX]
		var total: int = ix.size() if ix != null and ix.size() > 0 else vs.size()
		var tools := [SurfaceTool.new(), SurfaceTool.new()]
		var used := [0, 0]
		for t: SurfaceTool in tools:
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, total - 2, 3):
			var tri := []
			for k in 3:
				var j: int = ix[t + k] if ix != null and ix.size() > 0 else t + k
				tri.append([vs[j], ns[j] if ns != null and ns.size() > j else UP, cs[j] if cs != null and cs.size() > j else Color.WHITE, uv[j] if uv != null and uv.size() > j else Vector2.ZERO, (vs[j] - at).dot(n)])
			for side in 2:
				var sg := 1.0 if side == 0 else -1.0
				var poly := []
				var cutp := []
				for k in 3:
					var a: Array = tri[k]
					var b: Array = tri[(k + 1) % 3]
					var ha: float = a[4] * sg
					var hb: float = b[4] * sg
					if ha >= 0.0:
						poly.append(a)
					if (ha > 0.0 and hb < 0.0) or (ha < 0.0 and hb > 0.0):
						var u := ha / (ha - hb)
						var v := [(a[0] as Vector3).lerp(b[0], u), (a[1] as Vector3).lerp(b[1], u), (a[2] as Color).lerp(b[2], u), (a[3] as Vector2).lerp(b[3], u), 0.0]
						poly.append(v)
						cutp.append(v[0])
				if side == 0 and cutp.size() == 2:
					rim.append(cutp)
				for k in range(1, poly.size() - 1):
					for v: Array in [poly[0], poly[k], poly[k + 1]]:
						tools[side].set_normal(v[1])
						tools[side].set_color(v[2])
						tools[side].set_uv(v[3])
						tools[side].add_vertex(v[0])
						clouds[side].append(v[0])
					used[side] += 1
		for side in 2:
			if used[side] > 0:
				var into: ArrayMesh = up if side == 0 else down
				tools[side].commit(into)
				into.surface_set_material(into.get_surface_count() - 1, paint_[s] if s < paint_.size() and paint_[s] != null else mesh.surface_get_material(s))
	if rim.is_empty() or clouds[0].is_empty() or clouds[1].is_empty():
		return {}
	var mid := Vector3.ZERO
	for s: Array in rim:
		mid += (s[0] as Vector3) + (s[1] as Vector3)
	mid /= rim.size() * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = pale
	mat.roughness = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(-n if side == 0 else n)
		for s: Array in rim:
			for v: Vector3 in [mid, s[0], s[1]]:
				st.add_vertex(v)
		var into: ArrayMesh = up if side == 0 else down
		st.commit(into)
		into.surface_set_material(into.get_surface_count() - 1, mat)
	return {"up": up, "down": down, "rim": rim, "up_pts": clouds[0], "down_pts": clouds[1]}


static func _hull(pts: PackedVector3Array) -> ConvexPolygonShape3D:
	var seen := {}
	var out := PackedVector3Array()
	for p: Vector3 in pts:
		var key := Vector3i((p * 200.0).round())
		if not seen.has(key):
			seen[key] = true
			out.append(p)
	var s := ConvexPolygonShape3D.new()
	s.points = out
	return s


func step(dt: float) -> void:
	for e: Dictionary in rows.duplicate():
		match e.state:
			"whole":
				var u := (float(c.age) - float(e.born)) / float(c.cfg.stand_s)
				if is_instance_valid(e.line):
					(e.line as MeshInstance3D).material_override.set_shader_parameter("k", 1.0 if u > 0.12 else u / 0.12)
				if not is_instance_valid(e.b) or e.b.broken:
					_drop(e)
				elif u >= 1.0:
					_part(e)
			"slides":
				var top: RigidBody3D = e.top if is_instance_valid(e.top) else null
				if top == null:
					_drop(e)
					continue
				e.t += dt
				var ease_ := minf(1.0, float(e.t) / 0.16)
				top.global_position += (e.slide as Vector3) * float(c.cfg.slide_mps) * ease_ * dt
				if is_instance_valid(e.line):
					(e.line as MeshInstance3D).material_override.set_shader_parameter("k", maxf(0.0, 1.0 - float(e.t) * 3.0))
				if e.get("apart", false):
					top.global_basis = Basis((e.slide as Vector3).cross(e.n).normalized(), -0.35 * dt) * top.global_basis
				if e.t >= float(e.span):
					top.freeze = false
					top.linear_velocity = (e.slide as Vector3) * float(c.cfg.slide_mps) * 1.3
					top.angular_velocity = UP.cross(e.slide) * (1.7 if absf((e.n as Vector3).y) > 0.5 else 2.4)
					e.state = "falls"
					e.t = 0.0
					c.note("falls", top)
			"falls":
				if not _fall(e, dt):
					_drop(e)


func _drop(e: Dictionary) -> void:
	if is_instance_valid(e.line):
		e.line.queue_free()
	rows.erase(e)


## All above the plane becomes one body; what the plane goes through gives it its upper half and keeps the lower.
func _part(e: Dictionary) -> void:
	var b: Breakable = e.b
	var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.wood)
	var holder: Node = b._pieces_of if is_instance_valid(b._pieces_of) else b.get_parent()
	var lots := []                                              # [index, mesh, shape, litres]
	var kg := 0.0
	var com := Vector3.ZERO
	for i in b._chunks.size():
		var q: Dictionary = b._chunks[i]
		if not q.alive or not is_instance_valid(q.node):
			continue
		var share := 1.0
		var mid: Vector3 = q.c
		var row: Array
		if e.cut.has(i):
			var two: Dictionary = e.cut[i]
			var a: AABB = (two.up as ArrayMesh).get_aabb()
			share = clampf(a.get_volume() / maxf(0.0001, (q.node as MeshInstance3D).mesh.get_aabb().get_volume()), 0.05, 0.95)
			mid = a.get_center()
			row = [i, two.up, _hull(two.up_pts), float(q.litres) * share]
		elif (b.to_global(q.c) - (e.at as Vector3)).dot(e.n) > 0.0:
			row = [i, (q.node as MeshInstance3D).mesh, Breakable._shapes.get("%s:%d" % [b.model, i]), float(q.litres)]
		else:
			continue
		lots.append(row)
		var m := maxf(0.2, float(row[3]) * float(info.density))
		row.append(m)
		kg += m
		com += mid * m
	if lots.is_empty():
		_drop(e)
		return
	com /= kg
	var top := Breakable.Piece.new()
	FallingShaft._piece_setup(top, kg)
	top.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	top.freeze = true
	top.contact_monitor = true
	top.max_contacts_reported = 8
	holder.add_child(top)
	top.global_transform = b.global_transform * Transform3D(Basis(), com)
	top.add_collision_exception_with(b)
	for row: Array in lots:
		var q: Dictionary = b._chunks[row[0]]
		var src: MeshInstance3D = q.node
		var mi := MeshInstance3D.new()
		mi.mesh = row[1]
		mi.material_override = src.material_override
		mi.layers = src.layers
		if not e.cut.has(row[0]):
			for s in src.get_surface_override_material_count():
				mi.set_surface_override_material(s, src.get_surface_override_material(s))
		top.add_child(mi)
		mi.position = -com
		var cs := CollisionShape3D.new()
		cs.shape = row[2]
		cs.position = -com
		top.add_child(cs)
		mi.set_meta(&"kg", row[4])
		mi.set_meta(&"shape", cs)
		if e.cut.has(row[0]):
			var two: Dictionary = e.cut[row[0]]
			src.mesh = two.down
			for s in src.get_surface_override_material_count():
				src.set_surface_override_material(s, null)
			q.litres = maxf(0.05, float(q.litres) - float(row[3]))
			q.c = (two.down as ArrayMesh).get_aabb().get_center()
			if is_instance_valid(q.shape):
				q.shape.shape = _hull(two.down_pts)
		else:
			q.alive = false
			if is_instance_valid(q.shape):
				q.shape.queue_free()
			src.queue_free()
	Debris.count(top)
	b.hp = minf(b.hp, b.hp_max * 0.5)
	b._let_fall(e.at, e.slide, 6.0)
	if not b.broken and b._alive_count() == 0:
		b.collapse(e.at, e.slide, 6.0)
	e.top = top
	e.kg = kg
	e.kind = b.kind
	e.state = "slides"
	e.t = 0.0
	e.span = float(c.cfg.slide_s)
	e.hit = {}
	c.note("slides", top)
	c.cue("stone_whistle" if b.kind != "wood" else "wood_groan", e.at)


## It falls as one, meets whoever is under it once, and comes to bits on the ground.
func _fall(e: Dictionary, dt: float) -> bool:
	var top: RigidBody3D = e.top if is_instance_valid(e.top) else null
	if top == null or top.is_queued_for_deletion():
		return false
	e.t += dt
	var v: Vector3 = e.get("v", top.linear_velocity)
	for body in top.get_colliding_bodies():
		var part := body as VoxelPart
		if part != null and part.fighter is Fighter and not part.severed and v.length() > 1.0:
			var f: Fighter = part.fighter
			if f == c.source or c.friend(f) or e.hit.has(f.get_instance_id()) or not c.home.can_hit(f):
				continue
			e.hit[f.get_instance_id()] = true
			c.crush(f, part, v, float(e.kg))
			e["broke"] = true
	var lost := v.length() - top.linear_velocity.length()
	e["v"] = top.linear_velocity
	if (e.has("broke") or (lost > 1.4 and e.t > 0.05)) and e.t > 0.05:
		_burst(e, top, v)
		return false
	return e.t < 3.0 and not top.freeze


func _burst(e: Dictionary, top: RigidBody3D, v: Vector3) -> void:
	c.note("lands", top.global_position)
	c.cue("impact_wood" if e.kind in ["wood", "straw"] else ("impact_ice" if e.kind in ["glass", "ice"] else "stone_burst"), top.global_position)
	var meshes := top.get_children().filter(func(m): return m is MeshInstance3D)
	if meshes.size() < 2:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c.cast_id, meshes.size(), int(e.kg * 10.0)])
	for mi: MeshInstance3D in meshes:
		var p := Breakable.Piece.new()
		var mid := mi.mesh.get_aabb().get_center()
		FallingShaft._piece_setup(p, float(mi.get_meta(&"kg")))
		top.get_parent().add_child(p)
		p.global_transform = top.global_transform * Transform3D(Basis(), mi.position + mid)
		var cs: CollisionShape3D = mi.get_meta(&"shape")
		mi.reparent(p, true)
		cs.reparent(p, true)
		p.free_of(0.08)
		p.linear_velocity = v * 0.35 + Vector3(rng.randf() - 0.5, rng.randf() * 0.7, rng.randf() - 0.5) * 2.2
		p.angular_velocity = Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 6.0
		Debris.count(p)
	top.queue_free()


## A thing in flight that went through the sheet: it flies on whole, and a second later there are two of it.
func mark_flying(body: RigidBody3D, n: Vector3) -> void:
	if done.has(body.get_instance_id()):
		return
	done[body.get_instance_id()] = true
	flying.append({"body": body, "born": c.age, "n": body.global_basis.inverse() * n})
	c.note("standing", body.name)


var flying: Array = []


func step_flying() -> void:
	for e: Dictionary in flying.duplicate():
		if not is_instance_valid(e.body) or e.body.is_queued_for_deletion():
			flying.erase(e)
			continue
		if float(c.age) - float(e.born) < float(c.cfg.stand_s):
			continue
		flying.erase(e)
		var body: RigidBody3D = e.body
		for mi in body.get_children():
			if not mi is MeshInstance3D:
				continue
			var n: Vector3 = (mi as MeshInstance3D).transform.basis.inverse() * (e.n as Vector3)
			var two := clip(mi.mesh, (mi as MeshInstance3D).transform.affine_inverse() * Vector3.ZERO, n.normalized(), Color("d8c8a8"), paints(mi))
			if two.is_empty():
				continue
			for k: String in ["up", "down"]:
				var p := Breakable.Piece.new()
				FallingShaft._piece_setup(p, maxf(0.2, body.mass * 0.5))
				body.get_parent().add_child(p)
				p.global_transform = body.global_transform
				var half := MeshInstance3D.new()
				half.mesh = two[k]
				half.material_override = mi.material_override
				half.layers = mi.layers
				half.transform = mi.transform
				p.add_child(half)
				var cs := CollisionShape3D.new()
				cs.shape = _hull(two[k + "_pts"])
				cs.transform = mi.transform
				p.add_child(cs)
				p.free_of(0.2)
				p.linear_velocity = body.linear_velocity + body.global_basis * (e.n as Vector3) * (0.9 if k == "up" else -0.9)
				p.angular_velocity = body.angular_velocity
				Debris.count(p)
			c.note("in_two", body.name)
			body.queue_free()
			break
