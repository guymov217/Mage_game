class_name FallingShaft
extends RigidBody3D
## (Ordan) A column that goes over whole (docs/DESIGN.md "החלטות על פיזיקה והרס": columns and low walls are Breakables of
## pieces; "כל מחסה נשבר בשתי פגיעות חזקות"). Breakable.collapse on a prop that `topples`:
##   1. The pieces whose middle is below the blow's height (held to cover.topple_cut_m) stay standing: the stump, one
##      fixed body of rubble.
##   2. The rest is ONE body, this: a compound of the pieces' own shapes, its mass theirs (litres x density). It turns over
##      the stump's edge on the side away from the blow (driven about that edge by its own weight, from the blow's kick
##      cover.topple_kick_rad_s) until it leans cover.topple_hinge_release_deg, then falls free.
##   3. Where it lands (a knock of cover.topple_break_J once leaning cover.topple_land_deg) it breaks into 2-4 long pieces,
##      by height along the shaft (one per cover.topple_band_m), each a Breakable.Piece keeping the shaft's motion
##      (cover.topple_band_keep): they lie as a long fallen column, still and then fixed, cover a wizard can hide behind.
##   4. A wizard it falls on takes one blunt blow per fall, its speed at the contact x cover.topple_hit_kg, held to
##      cover.topple_hit_J_max, through HitQueue (SpellHits).
## Deterministic (no draw of chance), and the same headless (Breakable.solid_rubble): the pieces are bodies, not a look.

signal landed(shaft: FallingShaft, pieces: Array)

var prop_model := ""
var prop_kind := ""
var pid := -1
var stump: RigidBody3D = null     # the fixed stump (a frozen Breakable.Piece), or null
var axis := Vector3.RIGHT          # what it turns about (world)
var pivot := Vector3.ZERO          # the stump's edge it turns over (world)
var hinged := true
var w := 0.0                       # its turn about the edge (rad/s) while hinged
var k2 := 0.0                      # its own radius of gyration squared about its middle (m^2)
var age := 0.0
var tilt_deg := 0.0
var split := false
var bands: Array = []              # the pieces it broke into
var crushed := {}                  # fighter instance id -> the blow it took (N s)
var land_J := 0.0                  # the knock that broke it
var land_t := -1.0                 # when (s after it started to fall)
var _chunks: Array = []            # {mi, cs, com (the piece's middle, prop frame), kg, y (its height on the prop)}
var _com := Vector3.ZERO           # its middle, in the prop's frame
var _prop_xf := Transform3D()      # the prop's frame
var _holder: Node = null
## (Ordan, everything breaks) A stack of Breakables (a column's drums, a statue's parts) going over as one: where it lands
## it splits into its blocks, one piece each (not into height bands), and the stack's material's dust and grains play.
var stack_split := false
var stack_kind := ""


## Breakable `b` (assembled) goes over from a blow `J` at `at` going `dir`. False when it cannot (too few pieces above the
## cut, or none below the top): then it bursts as before.
static func fell(b: Breakable, at: Vector3, dir: Vector3, J: float) -> bool:
	var live := []
	for i in b._chunks.size():
		if b._chunks[i].alive and is_instance_valid(b._chunks[i].node):
			live.append(i)
	if live.size() < 3:
		return false
	var cut_lim: Array = Tuning.arr("cover.topple_cut_m")
	var cut := clampf(b.to_local(at).y, float(cut_lim[0]), float(cut_lim[1]))
	var low := []
	var high := []
	for i in live:
		if (b._chunks[i].c as Vector3).y < cut:
			low.append(i)
		else:
			high.append(i)
	if high.size() < 2:
		return false
	# Which way it goes: the blow's way along the ground (in the prop's frame), else away from the blow's point.
	var d_loc := b.global_transform.basis.inverse() * dir
	d_loc.y = 0.0
	if d_loc.length() < 0.01:
		d_loc = -b.to_local(at)
		d_loc.y = 0.0
	if d_loc.length() < 0.01:
		d_loc = Vector3(1, 0, 0)
	d_loc = d_loc.normalized()
	var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone)
	var holder: Node = b._pieces_of if is_instance_valid(b._pieces_of) else b.get_parent()
	var xf := b.global_transform
	# The stump: what stands below the cut, fixed where it stood.
	var st: RigidBody3D = null
	if not low.is_empty():
		st = _body_of(b, low, info, holder, xf)
		st.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		st.freeze = true
		st.set_physics_process(false)
	# The shaft.
	var s := FallingShaft.new()
	s.name = "FallingShaft"
	s.prop_model = b.model
	s.prop_kind = b.kind
	s.pid = b.pid
	s._prop_xf = xf
	s._holder = holder
	s.stump = st
	var kg := 0.0
	var com := Vector3.ZERO
	var top := -INF
	var bottom := INF
	var reach := 0.0
	for i in high:
		var c: Dictionary = b._chunks[i]
		var m := maxf(0.3, float(c.litres) * float(info.density))
		kg += m
		com += (c.c as Vector3) * m
		var ab: AABB = (c.node as MeshInstance3D).mesh.get_aabb()
		top = maxf(top, ab.end.y)
		bottom = minf(bottom, ab.position.y)
		if (c.c as Vector3).y < cut + 1.0:
			for k in 8:
				reach = maxf(reach, ab.get_endpoint(k).dot(d_loc))
	com /= kg
	s._com = com
	s.mass = kg
	s.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	s.center_of_mass = Vector3.ZERO
	s.collision_layer = Breakable.LAYER_RUBBLE
	s.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	s.continuous_cd = true
	s.contact_monitor = true
	s.max_contacts_reported = 16
	s.can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.02
	s.physics_material_override = pm
	holder.add_child(s)
	s.global_transform = xf * Transform3D(Basis(), com)
	for i in high:
		s._take(b, i, info, com)
	if st != null:
		s.add_collision_exception_with(st)
	# It turns over the stump's edge on the far side: about UP x dir, from the blow's kick.
	var length := top - bottom
	s.k2 = length * length / 12.0
	var d_w := (xf.basis * d_loc).normalized()
	s.axis = Vector3.UP.cross(d_w).normalized()
	s.pivot = xf * (Vector3(0, bottom, 0) + d_loc * maxf(reach, 0.05))
	# (From the kick, or at least what lifts its middle over the edge with a fifth to spare: a short top, cut high, would
	# rock back otherwise.)
	var r0 := s.global_position - s.pivot
	var rise := r0.length() - r0.dot(Vector3.UP)
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	s.w = maxf(Tuning.f("cover.topple_kick_rad_s"), 1.2 * sqrt(2.0 * g * rise / (s.k2 + r0.length_squared())))
	s.linear_velocity = (s.axis * s.w).cross(s.global_position - s.pivot)
	s.angular_velocity = s.axis * s.w
	return true


## (Ordan, docs/tech/destruction.md 6.5) The blocks of a stack above a lost one (`blocks`, bottom first: a column's drums
## and capital, a statue's parts on its plinth's cap) go over as ONE body: a compound of their whole shapes and meshes,
## its mass theirs, tipped away from the blow `dir` with cover.topple_kick_rad_s about the bottom edge of the lowest,
## falling free (what was under it is gone: it drops onto what is left and goes over). Where it lands it splits into its
## blocks (one Breakable.Piece each). A wizard under it takes one capped blow (HitQueue). Returns the shaft, or null.
static func fell_stack(blocks: Array, at: Vector3, dir: Vector3, J: float) -> FallingShaft:
	var live: Array = blocks.filter(func(b): return b is Breakable and is_instance_valid(b) and not (b as Breakable).broken)
	if live.is_empty():
		return null
	var b0: Breakable = live[0]
	var holder: Node = b0._pieces_of if is_instance_valid(b0._pieces_of) else b0.get_parent()
	var s := FallingShaft.new()
	s.name = "FallingStack"
	s.prop_model = b0.model
	s.prop_kind = b0.kind
	s.pid = b0.pid
	s._holder = holder
	s.stack_split = true
	s.stack_kind = b0.kind
	s.hinged = false
	var kg := 0.0
	var com := Vector3.ZERO
	var parts := []
	for b: Breakable in live:
		var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone)
		var m := maxf(0.3, b.litres_total * float(info.density))
		kg += m
		com += b.global_position * m
		parts.append([b, m])
	com /= kg
	s.mass = kg
	s.collision_layer = Breakable.LAYER_RUBBLE
	s.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	s.continuous_cd = true
	s.contact_monitor = true
	s.max_contacts_reported = 16
	s.can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.02
	s.physics_material_override = pm
	holder.add_child(s)
	s.global_transform = Transform3D(Basis(), com)
	s._prop_xf = Transform3D(Basis(), com)
	s._com = Vector3.ZERO
	for pr in parts:
		var b: Breakable = pr[0]
		var xf_rel := Transform3D(Basis(), -com) * b.global_transform
		var mi := MasonryDraw.whole_mesh(b.model)
		if mi != null:
			s.add_child(mi)
			mi.transform = xf_rel
		var cs := CollisionShape3D.new()
		if is_instance_valid(b.whole_shape):
			cs.shape = b.whole_shape.shape
			cs.transform = xf_rel * b.whole_shape.transform
		else:
			# (Chipped: its pieces' shapes are gone with its pieces; it goes over as its box.)
			var bs := BoxShape3D.new()
			bs.size = b.local_box.size
			cs.shape = bs
			cs.transform = xf_rel * Transform3D(Basis(), b.local_box.get_center())
		s.add_child(cs)
		s._chunks.append({"mi": mi, "cs": cs, "com": xf_rel.origin, "kg": pr[1], "y": xf_rel.origin.y, "model": b.model, "pid": b.pid, "litres": b.litres_total})
		Riders.move_to(b, s)
		b.broken = true
		b.carrying = false
		b._gone()
	var d := dir
	d.y = 0.0
	if d.length() < 0.01:
		d = Vector3(1, 0, 0)
	d = d.normalized()
	s.axis = Vector3.UP.cross(d).normalized()
	s.angular_velocity = s.axis * Tuning.f("cover.topple_kick_rad_s")
	s.linear_velocity = d * 0.4
	return s


## A body made of the prop's pieces `idx` (their meshes and shapes moved onto it, the prop's own shapes for them gone).
static func _body_of(b: Breakable, idx: Array, info: Dictionary, holder: Node, xf: Transform3D) -> RigidBody3D:
	var kg := 0.0
	var com := Vector3.ZERO
	for i in idx:
		var m := maxf(0.3, float(b._chunks[i].litres) * float(info.density))
		kg += m
		com += (b._chunks[i].c as Vector3) * m
	com /= kg
	var p := Breakable.Piece.new()
	_piece_setup(p, kg)
	holder.add_child(p)
	p.global_transform = xf * Transform3D(Basis(), com)
	for i in idx:
		var c: Dictionary = b._chunks[i]
		c.alive = false
		if is_instance_valid(c.shape):
			(c.shape as CollisionShape3D).queue_free()
		var mi: MeshInstance3D = c.node
		mi.get_parent().remove_child(mi)
		p.add_child(mi)
		mi.position = -com
		var cs := CollisionShape3D.new()
		cs.shape = Breakable._shapes.get("%s:%d" % [b.model, i])
		cs.position = -com
		p.add_child(cs)
	_count(p)
	return p


## A piece of rubble as Breakable._release makes one (solid to the men, their weapons and the dead; still, then fixed).
static func _piece_setup(p: RigidBody3D, kg: float) -> void:
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	p.mass = kg
	p.continuous_cd = true
	p.linear_damp = 0.4
	p.angular_damp = 1.4
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	pm.bounce = 0.05
	p.physics_material_override = pm


## Counted with the loose pieces (Breakable.CAP: the oldest go first).
static func _count(p: Node) -> void:
	Debris.count(p)


## Piece `i` of the prop moves onto the shaft.
func _take(b: Breakable, i: int, info: Dictionary, com: Vector3) -> void:
	var c: Dictionary = b._chunks[i]
	c.alive = false
	if is_instance_valid(c.shape):
		(c.shape as CollisionShape3D).queue_free()
	var mi: MeshInstance3D = c.node
	mi.get_parent().remove_child(mi)
	add_child(mi)
	mi.position = -com
	var cs := CollisionShape3D.new()
	cs.shape = Breakable._shapes.get("%s:%d" % [b.model, i])
	cs.position = -com
	add_child(cs)
	_chunks.append({"mi": mi, "cs": cs, "com": c.c, "kg": maxf(0.3, float(c.litres) * float(info.density)), "y": (c.c as Vector3).y})


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	age += dt
	var up := state.transform.basis.y.normalized()
	tilt_deg = rad_to_deg(acos(clampf(up.dot(Vector3.UP), -1.0, 1.0)))
	if hinged:
		# Turning on the stump's edge: its weight's pull about the edge over its inertia about it.
		var r := state.transform.origin - pivot
		var lever := r.cross(Vector3.DOWN).dot(axis)   # torque of gravity about the edge, per kg and per g
		var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
		w += g * lever / (k2 + r.length_squared()) * dt
		w = clampf(w, 0.05, Tuning.f("cover.topple_spin_max_rad_s"))   # (never rocks back onto the stump)
		state.angular_velocity = axis * w
		state.linear_velocity = (axis * w).cross(r)
		if tilt_deg >= Tuning.f("cover.topple_hinge_release_deg"):
			hinged = false
	else:
		var cap := Tuning.f("cover.topple_spin_max_rad_s")
		if state.angular_velocity.length() > cap:
			state.angular_velocity = state.angular_velocity.normalized() * cap
	if split:
		return
	var land := false
	for i in state.get_contact_count():
		var col := state.get_contact_collider_object(i)
		var cp := state.get_contact_collider_position(i)
		if col is VoxelPart:
			_crush(state, col as VoxelPart, cp)
			continue
		if col == stump:
			continue
		var imp := state.get_contact_impulse(i).length()
		if not hinged and tilt_deg >= Tuning.f("cover.topple_land_deg") and imp >= Tuning.f("cover.topple_break_J"):
			land = true
			land_J = maxf(land_J, imp)
	# (Caught leaning on something, or lying with no knock hard enough: it breaks where it is.)
	if not land and not hinged and ((tilt_deg > 80.0 and state.linear_velocity.length() < 0.3) or age > Tuning.f("cover.topple_max_s")):
		land = true
	if land:
		split = true
		land_t = age
		_split.call_deferred()


## A wizard under it: one blow per fall, as hard as its speed there x cover.topple_hit_kg, held to cover.topple_hit_J_max.
func _crush(state: PhysicsDirectBodyState3D, part: VoxelPart, at: Vector3) -> void:
	var f = part.fighter
	if not (f is Fighter) or not is_instance_valid(f) or crushed.has(f.get_instance_id()):
		return
	var v := state.linear_velocity + state.angular_velocity.cross(at - state.transform.origin)
	var J := minf(v.length() * Tuning.f("cover.topple_hit_kg"), Tuning.f("cover.topple_hit_J_max"))
	if J < Breakable.J_MIN:
		return
	crushed[f.get_instance_id()] = J
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.point = at
	ev.velocity = v
	ev.mass_kg = J / maxf(v.length(), 0.001)
	ev.normal = -v.normalized() if v.length() > 0.001 else Vector3.UP
	if HitQueue.current != null and is_instance_valid(HitQueue.current):
		HitQueue.current.push(ev, f, part, J, at)
	else:
		SpellHits.apply.call_deferred(ev, f, part, J, at)   # (not inside the physics step's own callback)


## Where it landed: 2-4 pieces along it, by the pieces' heights on the column (the biggest gaps between them), each a
## Breakable.Piece with the shaft's motion at that point (x cover.topple_band_keep).
func _split() -> void:
	if not is_inside_tree():
		return
	if stack_split:
		_split_stack()
		return
	var lim: Array = Tuning.arr("cover.topple_bands")
	var ys := []
	for c in _chunks:
		ys.append(float(c.y))
	ys.sort()
	var span: float = ys[ys.size() - 1] - ys[0]
	var n := clampi(int(roundf(span / Tuning.f("cover.topple_band_m"))), int(lim[0]), int(lim[1]))
	n = mini(n, _chunks.size())
	# The n-1 widest gaps between the sorted heights are where it breaks.
	var gaps := []
	for k in range(1, ys.size()):
		gaps.append([float(ys[k]) - float(ys[k - 1]), k])
	gaps.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var cuts := []
	for k in mini(n - 1, gaps.size()):
		cuts.append((float(ys[gaps[k][1]]) + float(ys[gaps[k][1] - 1])) * 0.5)
	cuts.sort()
	var groups := []
	for k in cuts.size() + 1:
		groups.append([])
	for c in _chunks:
		var g := 0
		while g < cuts.size() and float(c.y) > float(cuts[g]):
			g += 1
		(groups[g] as Array).append(c)
	var keep := Tuning.f("cover.topple_band_keep")
	var xf := global_transform
	for grp: Array in groups:
		if grp.is_empty():
			continue
		var kg := 0.0
		var bc := Vector3.ZERO
		for c in grp:
			kg += float(c.kg)
			bc += (c.com as Vector3) * float(c.kg)
		bc /= kg
		var p := Breakable.Piece.new()
		_piece_setup(p, kg)
		_holder.add_child(p)
		p.global_transform = xf * Transform3D(Basis(), bc - _com)
		for c in grp:
			var mi: MeshInstance3D = c.mi
			var cs: CollisionShape3D = c.cs
			remove_child(mi)
			remove_child(cs)
			p.add_child(mi)
			p.add_child(cs)
			mi.position = -bc
			cs.position = -bc
		p.linear_velocity = (linear_velocity + angular_velocity.cross(p.global_position - global_position)) * keep
		p.angular_velocity = angular_velocity * keep
		for o in bands:
			p.add_collision_exception_with(o)
		if is_instance_valid(stump):
			p.add_collision_exception_with(stump)
		bands.append(p)
		_count(p)
	if not Breakable.quiet and Fx.current != null:
		for p in bands:
			var info: Dictionary = Breakable.KINDS.get(prop_kind, Breakable.KINDS.stone)
			Fx.current.burst("dust", (p as Node3D).global_position, 26, Vector3.UP, 1.0, info.dust)
		if Sfx != null:
			Sfx.play("thud", global_position, 1.0)
			Sfx.play(String((Breakable.KINDS.get(prop_kind, Breakable.KINDS.stone).snd as Array)[1]), global_position, 0.9)
	landed.emit(self, bands)
	queue_free()


## (Ordan) A stack splits into its blocks where it lands: each a piece of its own with the stack's motion there (x
## cover.topple_band_keep); the impact's dust ring and the material's chunk burst.
func _split_stack() -> void:
	var keep := Tuning.f("cover.topple_band_keep")
	var xf := global_transform
	var info: Dictionary = Breakable.KINDS.get(stack_kind, Breakable.KINDS.stone)
	for c in _chunks:
		var p := Breakable.Piece.new()
		_piece_setup(p, float(c.kg))
		_holder.add_child(p)
		var at: Vector3 = xf * (c.com as Vector3)
		var mi: MeshInstance3D = c.mi
		var cs: CollisionShape3D = c.cs
		var rel_mi := Transform3D()
		var rel_cs := Transform3D()
		if is_instance_valid(mi):
			rel_mi = mi.transform
			remove_child(mi)
		rel_cs = cs.transform
		remove_child(cs)
		p.global_transform = xf * Transform3D(Basis(), c.com as Vector3)
		var back := Transform3D(Basis(), -(c.com as Vector3))
		if is_instance_valid(mi):
			p.add_child(mi)
			mi.transform = back * rel_mi
		p.add_child(cs)
		cs.transform = back * rel_cs
		p.linear_velocity = (linear_velocity + angular_velocity.cross(at - global_position)) * keep
		p.angular_velocity = angular_velocity * keep
		p.set_meta("kind", stack_kind)
		p.set_meta("litres", float(c.litres))
		p.add_to_group("ammo")
		for o in bands:
			p.add_collision_exception_with(o)
		bands.append(p)
		_count(p)
		DustFx.ring(at, info.dust, float(c.litres))
	ChunkSound.burst(String(info.get("chunk", "stone")), 400, global_position, 1.0)
	if not Breakable.quiet and Sfx != null:
		Sfx.play("thud", global_position, 1.0)
	landed.emit(self, bands)
	queue_free()
