class_name Chunk
extends RigidBody3D
## A lump of flesh cut loose from a part (character.js looseChunk): its own voxels on a little
## body of its own, tumbling off the way the blow sent it. It lies on the sand for half a minute
## and then sinks away. Held in a mouth (`hold`), it rides on the jaw first and drops after a while.

const LIFE := 26.0
## Lying still this long, it is put to sleep: a heap of the dead and the gore lying on it was never let rest (a lump awake on a
## corpse kept the whole heap awake, every step, as long as it lay: a third of an Endless step late in a big fight).
const REST_AFTER := 1.5
## Asleep, it looks under itself now and then (as VoxelPart does): what it lay on gone from under it, it wakes and falls.
const UNDER_EVERY := 0.5
static var all: Array = []
static var made := 0            # how many have ever been made (who keeps a list of some of them knows by it when to look again)
## Ordan: how the blow being landed now lets its voxels fall (SpellHits.apply sets it round Fighter.apply_hit, then clears it):
## {piece_max: the most voxels in one piece (0: as Wrecksmith, one piece a blow), tint: Color whose alpha is how far each
## voxel's colour goes toward it (fire's char, frost's rime), fling_mps: the pieces thrown out from their middle at this speed}.
static var style := {}

## The chunks that hang on a fighter's parts by a strip or a joint, straight off one or off another that does (a flap, the links of the guts): Match._at_rest puts them to
## sleep with the dead man they hang on.
static func hanging_on(f: Node) -> Array:
	var out := []
	for c in all:
		if not is_instance_valid(c) or c.flap_of == null:
			continue
		var q: Node = c.flap_of
		var depth := 0
		while q is Chunk and is_instance_valid(q) and (q as Chunk).flap_of != null and depth < 64:
			q = (q as Chunk).flap_of
			depth += 1
		if q is VoxelPart and is_instance_valid(q) and (q as VoxelPart).fighter == f:
			out.append(c)
	return out

var t := 0.0
## A lump of stone (Stone.break_part): when it begins to sink away it crumbles in a puff of dust.
var dusty := false
var _dusted := false
var held_for := 0.0
var held_on: Node3D = null
var half := Vector3.ONE * 0.02
var flap_of: Node3D = null      # still hanging off this part by a strip of flesh
var boxes := 0                  # how many of its voxels are drawn as the part's own boxes
var cells := 0                  # and how many cells of a finer look it is drawn of (spawn)
var flap_joint: Joint3D = null
## Still for LEDGE_S in the hole a blow broke into a wall, or on a stone's edge, over nothing: it slides out and falls (a shred of cloth
## on a broken brick two metres up read as hanging in the air). Looked at once where it comes to lie.
const LEDGE_S := 0.3
const LEDGE_WALL := 0.3         # m: a wall stands this near on some side of it
const LEDGE_DROP := 0.45        # m: and on another there is this much air under it
var _ledge_n := 0
var _ledge_t := 0.0             # s it has not moved by more than 3 cm; under 0: looked at, it lies where a thing may lie
var _ledge_at := Vector3.ZERO
var _still_t := 0.0             # s it has lain still
var _under_t := 0.0             # s since it last looked under itself, asleep
## What it was set to pass through, kept here: asked of the physics server instead (its
## collision exceptions), every one of them freed since printed an error, a dozen at a time
## (user: chunk.gd _in_a_body(): Parameter "body" is null).
var passes: Array = []

func pass_through(b: PhysicsBody3D) -> void:
	add_collision_exception_with(b)
	passes.append(b)

func stop_passing(b: PhysicsBody3D) -> void:
	remove_collision_exception_with(b)
	passes.erase(b)

## `voxels` are what VoxelPart.remove_voxels returned ({p: world position, color}).
## `part` may also be a Weapon: a piece that broke off it.
static func spawn(part: Node3D, voxels: Array, dir: Vector3, hold: Node3D = null, hold_at := Vector3.ZERO, hold_for := 2.0, spin := Vector3.INF) -> Chunk:
	if voxels.is_empty() or not is_instance_valid(part) or not part.is_inside_tree() or part.mm == null:
		return null
	if not style.is_empty() and hold == null:
		return _spawn_styled(part, voxels, dir)
	var wpn := part is Weapon
	var host: Node = (part.get_parent() if wpn else part.get_parent().get_parent()) if part.get_parent() else null
	if host == null:
		return null
	var c := Vector3.ZERO
	for v in voxels:
		c += v.p as Vector3
	c /= float(voxels.size())
	var q := PD.quat_of(part)
	var inv := q.inverse()
	var ch := Chunk.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	# What each voxel is made of, for the shader (wet flesh, bone, skin...), when it is known.
	mm.use_custom_data = voxels[0].has("kind")
	mm.mesh = part.mm.mesh
	mm.instance_count = voxels.size()
	# What a finer look drew of them (a man's fine skin, his face, the flesh under them: VoxelPart.
	# piece_cells; a shell of armour's own voxels, given with the piece): the piece is drawn of
	# that, and the part's own boxes of it are not drawn (user: the piece that fell from him was
	# a piece of a square character that had nothing to do with him).
	var fine := PackedFloat32Array()
	var cell_mesh: Mesh = null
	if not wpn and part.has_method("piece_cells"):
		var pc: Dictionary = part.piece_cells(voxels)
		if not pc.is_empty():
			fine = pc.buf
			cell_mesh = pc.mesh
	for v in voxels:
		if v.has("cells") and v.get("cm") is Mesh:
			fine.append_array(v.cells)
			cell_mesh = v.cm
	var as_cells := cell_mesh != null and fine.size() >= 20
	var size: float = part.size_now() if part is VoxelPart else 1.0   # (a grown wizard's flesh comes off as large as it is: GrowingWizard)
	var lo := Vector3.ONE * 1e9
	var hi := -Vector3.ONE * 1e9
	for i in voxels.size():
		var d: Vector3 = inv * ((voxels[i].p as Vector3) - c)
		lo = lo.min(d)
		hi = hi.max(d)
		# A voxel a gladiator's look kept out of sight (Physique) stays out of sight on the
		# piece too; it is still part of the piece and its weight.
		var shown := 0.0 if voxels[i].get("veil", false) or (as_cells and (voxels[i].has("i") or voxels[i].has("cells"))) else 1.0
		# (A cube of an open break is smaller than a voxel, and turned with the bone it came off:
		# VoxelPart.break_bone_out.)
		var vb: Basis = voxels[i].get("b", Basis())
		ch.boxes += 1 if shown > 0.0 else 0
		mm.set_instance_transform(i, Transform3D(vb.scaled(Vector3.ONE * shown * size * float(voxels[i].get("s", 1.0))), d))
		mm.set_instance_color(i, voxels[i].color)
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, VoxelPart.kind_data(int(voxels[i].get("kind", 8))))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	ch.add_child(mmi)
	# (Ordan: the mean colour of what fell, as data: a headless run keeps no instance colours; the runes' tests read how each
	# rune took them, fire's char and frost's rime)
	var rgb := Color(0, 0, 0)
	for v in voxels:
		rgb += Color((v.color as Color).r, (v.color as Color).g, (v.color as Color).b, 0.0)
	ch.set_meta("rgb", rgb / float(voxels.size()))
	if as_cells:
		# (The cells lie in the part's frame: drawn under the piece where the part was.)
		var fmm := MultiMesh.new()
		fmm.transform_format = MultiMesh.TRANSFORM_3D
		fmm.use_colors = true
		fmm.use_custom_data = true
		fmm.mesh = cell_mesh
		fmm.instance_count = fine.size() / 20
		# (Kept in memory from the start: the engine reads a drawing it draws in between the
		# physics steps when the piece comes into the scene, and one given whole it read back
		# from the graphics card, the frames in hand waited for: every piece cut off was a stall.)
		FineBody._keep_in_memory(fmm)
		fmm.buffer = fine
		ch.cells = fmm.instance_count
		var fmi := MultiMeshInstance3D.new()
		fmi.name = "cells"
		fmi.multimesh = fmm
		fmi.transform = Transform3D(Basis(q), c).affine_inverse() * part.global_transform
		ch.add_child(fmi)
	var vs: float = part.vs if wpn else part.vf * part.part_scale * size
	ch.half = ((hi - lo) * 0.5 + Vector3.ONE * vs * 0.5).max(Vector3.ONE * 0.01)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = ch.half * 2.0
	shape.shape = box
	shape.position = (hi + lo) * 0.5
	ch.add_child(shape)
	if wpn:
		# (What came off a weapon weighs what its voxels do: the weapon is weighed again without them, Weapon.reweigh, and it and its chips together weigh what it did.)
		var kg := 0.0
		for v in voxels:
			kg += float(v.get("kg", 0.0))
		ch.mass = maxf(0.05, kg if kg > 0.0 else part.mass * float(voxels.size()) / maxf(1.0, float(part.alive_count())))
	else:
		ch.mass = maxf(0.05, voxels.size() * 0.0004 * pow(part.part_scale, 3.0) * float(part.fighter.MS if part.fighter else 1.0))
	ch.collision_layer = VoxelPart.LAYER_DEBRIS
	ch.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS
	# A piece starts inside what it came off: never against that body (or the blade it chipped
	# from and the hands holding it), or the push out of it threw a fighter off his feet at
	# every voxel a blow took.
	var own: Array = []
	if wpn:
		own.append_array(part.bodies())
		if part.holder and part.holder.get("parts"):
			own.append_array(part.holder.parts)
	elif part.get("fighter") and part.fighter.get("parts"):
		own.append_array(part.fighter.parts)
	else:
		own.append(part)
	for b in own:
		if b is PhysicsBody3D and is_instance_valid(b):
			ch.pass_through(b)
	ch.linear_damp = 0.2
	ch.angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.1
	ch.physics_material_override = pm
	if hold and is_instance_valid(hold):
		# In the mouth: drawn hanging from the jaw until it is let go.
		ch.freeze = true
		ch.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		ch.collision_layer = 0
		ch.collision_mask = 0
		hold.add_child(ch)
		ch.position = hold_at
		ch.held_on = hold
		ch.held_for = hold_for
	else:
		host.add_child(ch)
		ch.global_transform = Transform3D(Basis(q), c)
		ch.linear_velocity = part.velocity_at(c) + dir * 1.5 + Vector3(0, 0.8, 0)
		ch.angular_velocity = spin if spin.is_finite() else Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 8.0
		ch.collision_layer = 0
		ch._come_clear(0)
	all.append(ch)
	made += 1
	var cap := 40 if Fx.current and Fx.current.quality == "low" else 160
	while all.size() > cap:
		# The oldest that lies on the sand goes first; a flap still hanging on a body stays.
		var k := 0
		while k < all.size() - 1 and is_instance_valid(all[k]) and all[k].flap_of != null:
			k += 1
		var old = all.pop_at(k)
		if is_instance_valid(old):
			old.queue_free()
	return ch

## Born inside what it came off and, as often, inside whoever the blow struck, a piece passes
## through bodies (no layer of its own: only the sand and the other pieces stop it) until it is
## clear of them; then it is a thing they knock against. (Wedged between a man's head and his
## shoulder, a chip off a giant's blade drove him into the sand at 20 m/s.) One still in a body
## after three seconds stays passing through: it lies in a corpse, it does not burst out of it.
func _come_clear(tries: int) -> void:
	if not is_inside_tree():
		return
	var me := weakref(self)
	get_tree().create_timer(0.2, false, true).timeout.connect(func():
		var c = me.get_ref()
		if c == null or not c.is_inside_tree() or c.held_on != null or c.collision_layer != 0:
			return
		if not c._in_a_body():
			c.collision_layer = VoxelPart.LAYER_DEBRIS
		elif tries < 15:
			c._come_clear(tries + 1))

func _in_a_body() -> bool:
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = [get_rid()]
	for b in passes:
		if is_instance_valid(b):
			skip.append(b.get_rid())
	for s in get_children():
		if s is CollisionShape3D and s.shape != null:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = s.shape
			q.transform = s.global_transform
			q.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | VoxelPart.LAYER_WEAPON
			q.exclude = skip
			if not space.intersect_shape(q, 1).is_empty():
				return true
	return false

## The strip it hung by is cut (or the body is gone): it falls away as a piece like any other.
func let_go() -> void:
	if flap_joint and is_instance_valid(flap_joint):
		flap_joint.queue_free()
	flap_joint = null
	if flap_of and is_instance_valid(flap_of) and flap_of is PhysicsBody3D:
		pass_through(flap_of)
	collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS
	flap_of = null
	t = 0.0

func _physics_process(dt: float) -> void:
	if flap_of != null:
		if not is_instance_valid(flap_of) or not flap_of.is_inside_tree():
			let_go()
		else:
			return   # hanging on: it swings and does not age
	t += dt
	if held_on:
		held_for -= dt
		if held_for > 0.0 and is_instance_valid(held_on) and get_parent() == held_on:
			return
		# Let go: it drops out of the mouth into the world.
		var gt := global_transform
		var world: Node = held_on.get_parent()
		while world and (world is VoxelPart or world is Fighter or world is Node3D and world.get_parent() is VoxelPart):
			world = world.get_parent()
		held_on = null
		if world == null:
			queue_free()
			return
		get_parent().remove_child(self)
		world.add_child(self)
		global_transform = Transform3D(gt.basis.orthonormalized(), gt.origin)
		freeze = false
		collision_layer = VoxelPart.LAYER_DEBRIS
		collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS
		linear_velocity = Vector3(0, -0.5, 0)
		t = 0.0
		return
	if _ledge_t >= 0.0 and not freeze and collision_layer != 0 and flap_of == null:
		# (By where it is, not by its speed: what trembles on an edge lies there all the same, and the engine may let it sleep first.)
		_ledge_t += dt
		if global_position.distance_squared_to(_ledge_at) > 0.0009:
			_ledge_at = global_position
			_ledge_t = 0.0
		elif _ledge_t >= LEDGE_S:
			_ledge_t = 0.0 if _off_ledge() else -1.0
	if sleeping:
		_under_t += dt
		if _under_t >= UNDER_EVERY:
			_under_t = 0.0
			if not freeze and not test_move(global_transform, Vector3(0.0, -0.05, 0.0)):
				_still_t = 0.0
				_ledge_t = 0.0
				sleeping = false
	elif not freeze and collision_layer != 0:
		# (Still a spell, it is put to sleep again each step it is still while whatever it touches wakes it: what a corpse at rest does,
		# Match._at_rest. Moved by more than a nudge, the spell starts over.)
		if linear_velocity.length_squared() < 0.04 and angular_velocity.length_squared() < 0.09:
			_still_t += dt
			if _still_t > REST_AFTER:
				_under_t = 0.0
				sleeping = true
		else:
			_still_t = 0.0
	if t > LIFE - 2.0:
		if dusty and not _dusted:
			_dusted = true
			var fx_ = Fx.current
			if fx_ != null and not fx_.headless:
				fx_.burst("dust", global_position, 8, Vector3.UP, 0.5, Color(0.66, 0.64, 0.6, 0.35))
		freeze = true
		position.y -= dt * 0.15
	if t > LIFE:
		queue_free()

## Off the edge it lies on, to the side where there is room and nothing under it. Whether there was one.
func _off_ledge() -> bool:
	if _ledge_n >= 6 or not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	# (On a floor there is floor all round: four looks and no more.)
	var air := false
	for d: Vector3 in [Vector3(0.35, 0.1, 0.35), Vector3(-0.35, 0.1, 0.35), Vector3(0.35, 0.1, -0.35), Vector3(-0.35, 0.1, -0.35)]:
		air = air or space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + d, global_position + d + Vector3.DOWN * (LEDGE_DROP + 0.1), VoxelPart.LAYER_WORLD)).is_empty()
	if not air:
		return false
	var wall := false
	var best := Vector3.ZERO
	var far := 0.0
	for up: float in [0.02, 0.16, 0.3]:   # (from higher up where the hole's own lip stands before it)
		var from := global_position + Vector3.UP * up
		for i in 12:
			var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d, VoxelPart.LAYER_WORLD))
			var room := 1.0 if hit.is_empty() else from.distance_to(hit.position)
			wall = wall or room < LEDGE_WALL
			for r: float in [0.25, 0.5]:
				if room < r + 0.08:
					break
				var at := from + d * r
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * (LEDGE_DROP + up), VoxelPart.LAYER_WORLD)).is_empty():
					# (The nearest edge, and of two as near the one with more air before it.)
					var good := room - r * 2.0 + 2.0 - up
					if good > far:
						far = good
						best = d
					break
	if not wall or best == Vector3.ZERO:
		return false
	_ledge_n += 1
	# (What it lies on and what it is wedged between hold it no more: a shred hooks itself on every broken corner.)
	for cs in get_children():
		if cs is CollisionShape3D and cs.shape != null:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cs.shape
			q.transform = cs.global_transform.translated(Vector3.DOWN * 0.03)
			q.margin = 0.02
			q.collision_mask = VoxelPart.LAYER_WORLD
			for r: Dictionary in space.intersect_shape(q, 8):
				if r.collider is PhysicsBody3D and not passes.has(r.collider):
					pass_through(r.collider)
	sleeping = false
	linear_velocity = best * 1.7 + Vector3.UP * 0.8
	angular_velocity = Vector3.UP.cross(best) * 6.0
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		all.erase(self)


## A styled blow's voxels (style): tinted, then cut into pieces of at most piece_max (in a fixed order: by height, then
## across, so a piece is a run of neighbours), each its own Chunk, flung out from their middle. Returns the first piece.
static func _spawn_styled(part: Node3D, voxels: Array, dir: Vector3) -> Chunk:
	var st := style
	style = {}
	var tint: Color = st.get("tint", Color(0, 0, 0, 0))
	var vs := []
	for v: Dictionary in voxels:
		var w := v.duplicate()
		if tint.a > 0.0:
			w.color = (v.color as Color).lerp(Color(tint.r, tint.g, tint.b, (v.color as Color).a), tint.a)
		vs.append(w)
	var n := int(st.get("piece_max", 0))
	var groups := []
	if n <= 0 or vs.size() <= n:
		groups = [vs]
	else:
		vs.sort_custom(func(a, b):
			var pa: Vector3 = a.p
			var pb: Vector3 = b.p
			if not is_equal_approx(pa.y, pb.y):
				return pa.y < pb.y
			if not is_equal_approx(pa.x, pb.x):
				return pa.x < pb.x
			return pa.z < pb.z)
		var i := 0
		while i < vs.size():
			groups.append(vs.slice(i, i + n))
			i += n
	var mid := Vector3.ZERO
	for v: Dictionary in vs:
		mid += v.p as Vector3
	mid /= float(vs.size())
	var fling := float(st.get("fling_mps", 0.0))
	var first: Chunk = null
	for g: Array in groups:
		var gc := Vector3.ZERO
		for v: Dictionary in g:
			gc += v.p as Vector3
		gc /= float(g.size())
		var out := gc - mid
		var d := dir
		if fling > 0.0 and out.length() > 0.0001:
			d = dir + out.normalized() * fling
		var ch := spawn(part, g, d)
		if ch != null and tint.a > 0.0:
			_tint_cells(ch, tint)
		if first == null:
			first = ch
	return first


## The finer look's cells of a tinted piece (VoxelPart.piece_cells: 20 floats a cell, its colour at 12..15) take the tint too.
static func _tint_cells(ch: Chunk, tint: Color) -> void:
	var fmi := ch.get_node_or_null("cells") as MultiMeshInstance3D
	if fmi == null or fmi.multimesh == null:
		return
	var buf := fmi.multimesh.buffer
	for i in range(0, buf.size() - 19, 20):
		# (Torn cloth keeps the robe's colour: HitChips.finish.)
		var cloth := buf[i + 19] > 0.5 and roundi(buf[i + 16] * 16.0) % 16 == 8
		for k in 3:
			buf[i + 12 + k] = lerpf(buf[i + 12 + k], [tint.r, tint.g, tint.b][k], tint.a * (Tuning.f("chip.cloth_tint_k") if cloth else 1.0))
	fmi.multimesh.buffer = buf

