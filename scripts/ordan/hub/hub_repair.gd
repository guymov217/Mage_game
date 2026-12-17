class_name HubRepair
extends Node
## The academy repairs what breaks in the hub (docs/style/hud_hub.md B5), as a visible effect. Every Breakable the hub
## places (HubKit.piece) is tracked here with its model, its intact transform and its slot (the node that holds it and,
## once it is struck, its loose pieces). Left alone for hub.repair_quiet_s after its last blow, and with no wizard
## standing in its footprint, it comes back:
##   1. anticipation (hub.repair_anticip_s): the loose pieces tremble and shed dust;
##   2. return: they lift and fly back along a curved path (ease in-out), turning into place, bottom-up by height
##      (staggered over hub.repair_stagger_s), at most hub.repair_live_max at once;
##   3. re-weaving: pieces that are gone (the 220-piece cap freed them, or they fell away) are woven back from a
##      brass-parchment lattice (the academy ward's own language, never a school's colour) that fills in;
##   4. the seam glint: the whole piece, intact again, glints brass along its edges for hub.repair_glint_s.
## Then the pieces and the lattice go and an intact Breakable is made again in the same place (and dressed again: its
## light, its flame). Repairs are kinematic tweens, not physics; deterministic, driven by the physics clock.
## Headless (no pieces are made): the prop is simply made again after the quiet time.
## Sound: a soft patter of tuned clicks while the pieces fly, one clean tock at the end.

signal repaired(b: Breakable)

class Rec:
	var model := ""
	var kind := "stone"
	var xform := Transform3D()
	var shape: Shape3D
	var shape_at := Vector3.ZERO
	var dress := Callable()
	var hp_mul := 1.0
	var slot: Node3D
	var b: Breakable
	var zone := ""
	var last_hit := -INF
	var hurt := false
	var job: Dictionary = {}      # while repairing: {t, items: [{node, from, to, delay, ghost}], end}

var recs: Array = []
var clock := 0.0
var visuals := true
var done_count := 0
## Where the wizards stand (Callable() -> Array of Vector3): a repair waits while one is inside its footprint.
var blockers := Callable()
var _weave_mat: ShaderMaterial
var _glint_mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7741
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func track(b: Breakable, slot: Node3D, shape: Shape3D, shape_at: Vector3, dress: Callable, hp_mul: float, zone: String) -> Rec:
	var r := Rec.new()
	r.model = b.model
	r.kind = b.kind
	r.xform = b.transform
	r.shape = shape
	r.shape_at = shape_at
	r.dress = dress
	r.hp_mul = hp_mul
	r.slot = slot
	r.b = b
	r.zone = zone
	recs.append(r)
	b.hit.connect(_on_hit.bind(r))
	return r


func _on_hit(_prop: Breakable, _at: Vector3, _J: float, _dir: Vector3, r: Rec) -> void:
	r.last_hit = clock
	r.hurt = true


## The record of a placed Breakable (or null).
func rec_of(b: Breakable) -> Rec:
	for r: Rec in recs:
		if r.b == b:
			return r
	return null


## How many are broken or hurt and not yet back.
func pending() -> int:
	var n := 0
	for r: Rec in recs:
		if r.hurt:
			n += 1
	return n


func repairing() -> int:
	var n := 0
	for r: Rec in recs:
		if not r.job.is_empty():
			n += 1
	return n


func _physics_process(dt: float) -> void:
	clock += dt
	var live := 0
	for r: Rec in recs:
		if not r.job.is_empty():
			live += _step(r, dt)
	for r: Rec in recs:
		if not r.hurt or not r.job.is_empty():
			continue
		if clock - r.last_hit < Tuning.f("hub.repair_quiet_s"):
			continue
		if _blocked(r):
			continue
		if live >= Tuning.i("hub.repair_live_max"):
			break
		live += _start(r)


## A wizard stands inside its footprint (its solid's box, grown a little).
func _blocked(r: Rec) -> bool:
	if not blockers.is_valid():
		return false
	var ab := _footprint(r)
	for p: Vector3 in blockers.call():
		if ab.has_point(Vector3(p.x, ab.get_center().y, p.z)):
			return true
	return false


func _footprint(r: Rec) -> AABB:
	var local := AABB(r.shape_at - Vector3.ONE * 0.5, Vector3.ONE)
	if r.shape is BoxShape3D:
		var sz: Vector3 = (r.shape as BoxShape3D).size
		local = AABB(r.shape_at - sz * 0.5, sz)
	elif r.shape is CylinderShape3D:
		var c := r.shape as CylinderShape3D
		local = AABB(r.shape_at - Vector3(c.radius, c.height * 0.5, c.radius), Vector3(c.radius * 2.0, c.height, c.radius * 2.0))
	elif r.shape is ConcavePolygonShape3D or r.shape is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (r.shape as ConcavePolygonShape3D).get_faces() if r.shape is ConcavePolygonShape3D else (r.shape as ConvexPolygonShape3D).points
		if pts.size() > 0:
			local = AABB(pts[0] + r.shape_at, Vector3.ZERO)
			for p in pts:
				local = local.expand(p + r.shape_at)
	var g := r.slot.global_transform * r.xform * local
	return g.grow(0.35)


# ------------------------------------------------------------------------------------------------ one repair

## Gathers the loose pieces and what is missing, and starts the tweens. Returns how many pieces fly.
func _start(r: Rec) -> int:
	var items: Array = []
	var have := {}
	var base := r.slot.global_transform * r.xform
	if visuals:
		for ch in r.slot.get_children():
			if ch is Breakable.Piece and is_instance_valid(ch):
				var piece := ch as RigidBody3D
				var mi: MeshInstance3D = null
				for c in piece.get_children():
					if c is MeshInstance3D:
						mi = c
				if mi == null:
					continue
				have[String(mi.name)] = true
				Breakable.pieces.erase(piece)
				piece.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
				piece.freeze = true
				piece.collision_layer = 0
				piece.collision_mask = 0
				piece.set_physics_process(false)
				piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				var com := -mi.position
				items.append({"node": piece, "from": piece.global_transform, "to": base * Transform3D(Basis(), com), "ghost": false})
		# What still stands of it (a chipped prop) stays where it is; what is gone is woven back.
		if is_instance_valid(r.b) and r.b._root != null and is_instance_valid(r.b._root):
			for c in r.b._root.get_children():
				have[String(c.name)] = true
		var tpl := VoxelArt.make(r.model + "_chunks")
		if tpl != null:
			for c in tpl.get_children():
				if c is MeshInstance3D and not have.has(String(c.name)):
					var g := MeshInstance3D.new()
					g.mesh = (c as MeshInstance3D).mesh
					g.material_override = _weave()
					g.set_instance_shader_parameter("fill", 0.0)
					g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					r.slot.add_child(g)
					g.global_transform = base
					items.append({"node": g, "from": base, "to": base, "ghost": true})
			tpl.free()
	# Bottom-up: the lowest leave first; the rest wait their turn within the live budget.
	var ymin := INF
	var ymax := -INF
	for it in items:
		var y: float = (it.to as Transform3D).origin.y
		ymin = minf(ymin, y)
		ymax = maxf(ymax, y)
	items.sort_custom(func(a, b): return (a.to as Transform3D).origin.y < (b.to as Transform3D).origin.y)
	var stagger := Tuning.f("hub.repair_stagger_s")
	var fly := Tuning.f("hub.repair_fly_s")
	var cap := Tuning.i("hub.repair_live_max")
	for k in items.size():
		var it: Dictionary = items[k]
		var y: float = (it.to as Transform3D).origin.y
		it.delay = stagger * ((y - ymin) / maxf(ymax - ymin, 0.01)) + float(k / cap) * fly
		it.jit = Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5)
	var end := Tuning.f("hub.repair_anticip_s") + fly
	for it in items:
		end = maxf(end, Tuning.f("hub.repair_anticip_s") + float(it.delay) + fly)
	r.job = {"t": 0.0, "items": items, "end": end, "dust": false, "ticks": 0}
	return items.size()


## One physics step of a repair; returns how many pieces are in flight.
func _step(r: Rec, dt: float) -> int:
	var j := r.job
	j.t = float(j.t) + dt
	var t: float = j.t
	var ant := Tuning.f("hub.repair_anticip_s")
	var fly := Tuning.f("hub.repair_fly_s")
	var flying := 0
	if not j.dust and visuals:
		j.dust = true
		var n := 0
		for it in j.items:
			if not it.ghost and n < 6 and Fx.current != null:
				Fx.current.burst("dust", (it.from as Transform3D).origin, 4, Vector3.DOWN, 0.4, Color(0.6, 0.58, 0.55, 0.35))
				n += 1
	for it in j.items:
		var node: Node3D = it.node
		if not is_instance_valid(node):
			continue
		var from: Transform3D = it.from
		var to: Transform3D = it.to
		if it.ghost:
			# The lattice fills in over the flight of the pieces round it.
			var k := clampf((t - ant - float(it.delay)) / fly, 0.0, 1.0)
			(node as GeometryInstance3D).set_instance_shader_parameter("fill", k)
			continue
		if t < ant:
			# Tremble: a few millimetres of shake, faster as the moment comes.
			var a := 0.012 + 0.02 * (t / ant)
			var jit: Vector3 = it.jit
			node.global_transform = Transform3D(from.basis, from.origin + Vector3(sin(t * 61.0 + jit.x * 9.0), sin(t * 53.0 + jit.y * 9.0) * 0.5, sin(t * 47.0 + jit.z * 9.0)) * a)
			continue
		var u := clampf((t - ant - float(it.delay)) / fly, 0.0, 1.0)
		if u > 0.0 and u < 1.0:
			flying += 1
		var e := u * u * (3.0 - 2.0 * u)
		var dist := from.origin.distance_to(to.origin)
		var mid := (from.origin + to.origin) * 0.5 + Vector3.UP * (Tuning.f("hub.repair_lift_m") + dist * 0.25)
		var p := from.origin.lerp(mid, e).lerp(mid.lerp(to.origin, e), e)
		var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), e)
		node.global_transform = Transform3D(Basis(q), p)
	# The patter: a soft tick now and then while they fly.
	if visuals and flying > 0 and int(j.ticks) < 6 and fmod(t, 0.16) < dt:
		j.ticks = int(j.ticks) + 1
		Sfx.play("tick", r.slot.global_transform * r.xform.origin, 0.25)
	if t >= float(j.end):
		_finish(r)
	return flying


func _finish(r: Rec) -> void:
	for it in r.job.get("items", []):
		if is_instance_valid(it.node):
			(it.node as Node).queue_free()
	r.job = {}
	if is_instance_valid(r.b):
		r.b.queue_free()
		Breakable.all.erase(r.b)
	var b := Breakable.make(r.slot, r.model, r.kind, r.xform.origin, 0.0, r.shape, r.shape_at, [], {}, visuals, r.hp_mul)
	b.transform = r.xform
	b.name = r.model.trim_prefix("hub_").capitalize().replace(" ", "")
	if r.dress.is_valid():
		r.dress.call(b)
	b.hit.connect(_on_hit.bind(r))
	r.b = b
	r.hurt = false
	done_count += 1
	if visuals:
		_glint(b)
		Sfx.play("thump", b.global_position + Vector3.UP * 0.5, 0.35)
	repaired.emit(b)


## The seam glint: a brass rim over the intact piece for a few frames.
func _glint(b: Breakable) -> void:
	if b.visual == null:
		return
	var holder := Node3D.new()
	b.add_child(holder)
	for mi in VoxelArt._mesh_instances(b.visual):
		var g := MeshInstance3D.new()
		g.mesh = (mi as MeshInstance3D).mesh
		g.material_override = _glint_m()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(g)
		g.transform = b.visual.transform * (mi as Node3D).transform
	var tw := holder.create_tween()
	var set_k := func(v: float) -> void:
		for c in holder.get_children():
			(c as GeometryInstance3D).set_instance_shader_parameter("strength", v)
	set_k.call(1.0)
	tw.tween_method(set_k, 1.0, 0.0, Tuning.f("hub.repair_glint_s"))
	tw.tween_callback(holder.queue_free)


func _weave() -> ShaderMaterial:
	if _weave_mat == null:
		_weave_mat = ShaderMaterial.new()
		_weave_mat.shader = load("res://shaders/hub_weave.gdshader")
	return _weave_mat


func _glint_m() -> ShaderMaterial:
	if _glint_mat == null:
		_glint_mat = ShaderMaterial.new()
		_glint_mat.shader = load("res://shaders/hub_glint.gdshader")
	return _glint_mat
