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
##   4. A wizard it falls on is shoved by it (the shaft is on the weapon layer while it falls: his parts meet it both ways)
##      and takes one blunt blow per fall, its speed at the contact x cover.topple_hit_kg, held to
##      cover.topple_hit_J_max, through HitQueue (SpellHits).
## No draw of chance, and the same headless (Breakable.solid_rubble): the pieces are bodies, not a look. The same fall
## gives the same pieces in a fresh process and after other suites have run (the gate). Still, a guest is told where the
## rubble lies (networked), never left to work it out: Jolt is not promised to agree across machines.

signal landed(shaft: FallingShaft, pieces: Array)

const Smash := preload("res://scripts/duel/party_smash.gd")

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
var crush_raw := {}                # fighter instance id -> the blow before the cap (N s: speed at the contact x hit_kg)
var land_J := 0.0                  # the knock that broke it
var land_at := Vector3.INF
var land_t := -1.0                 # when (s after it started to fall)
var _chunks: Array = []            # {mi, cs, com (the piece's middle, prop frame), kg, y (its height on the prop)}
var _com := Vector3.ZERO           # its middle, in the prop's frame
var _prop_xf := Transform3D()      # the prop's frame
var _holder: Node = null
var _lv := Vector3.ZERO            # its motion at the end of the step before (a contact is reported after the solver met
var _av := Vector3.ZERO            # it: the speed it struck with is the one before, not what is left of it)
var _slow_t := 0.0                 # how long it has lain still, free of its stump (s)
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
	# (On the weapon layer too while it falls: every part of a wizard has LAYER_WEAPON in its mask and none has
	# LAYER_RUBBLE, so on the rubble layer alone the shaft met him one way, as a post of infinite mass: 2.2 t glanced off
	# his head and he did not sway. Combat reads only Weapons and VoxelParts, so this is no blade; its bands, once it
	# breaks, are rubble only again, as Wrecksmith's pieces are: they do not shove men.)
	s.collision_layer = Breakable.LAYER_RUBBLE | VoxelPart.LAYER_WEAPON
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
			mi.layers = b.lit_layers()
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


## Counted with the loose pieces, marked "cover": over Breakable.CAP the oldest chips go, never these (Breakable.trim).
static func _count(p: Node) -> void:
	p.set_meta("cover", true)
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
	var lv0 := _lv
	var av0 := _av
	_lv = state.linear_velocity
	_av = state.angular_velocity
	var land := false
	for i in state.get_contact_count():
		var col := state.get_contact_collider_object(i)
		var cp := state.get_contact_collider_position(i)
		if col is VoxelPart:
			var part := (col as VoxelPart).host_part(state.get_contact_collider_shape(i))
			if not part.missing and not part.severed:
				_crush(state, part, cp, lv0, av0)
			continue
		if col == stump:
			continue
		var imp := state.get_contact_impulse(i).length()
		if not hinged and tilt_deg >= Tuning.f("cover.topple_land_deg") and imp >= Tuning.f("cover.topple_break_J"):
			land = true
			if imp > land_J:
				land_J = imp
				land_at = cp
	# (Caught leaning on something, or lying with no knock hard enough: it breaks where it is.)
	if not hinged and state.linear_velocity.length() < 0.3 and state.angular_velocity.length() < 0.3:
		_slow_t += dt
	else:
		_slow_t = 0.0
	if not land and not hinged and ((tilt_deg > 80.0 and _slow_t > 0.0) or _slow_t > Tuning.f("cover.topple_rest_s") or age > Tuning.f("cover.topple_max_s")):
		land = true
	if land:
		split = true
		land_t = age
		_split.call_deferred()


## A wizard under it: one blow per fall, as hard as its speed there x cover.topple_hit_kg, held to cover.topple_hit_J_max.
## (The speed at the contact is the faster of this step's and the step before's: the solver has already met him when the
## contact is reported, and what is left of the shaft's speed there is a fraction of what struck.)
func _crush(state: PhysicsDirectBodyState3D, part: VoxelPart, at: Vector3, lv0: Vector3, av0: Vector3) -> void:
	var f = part.fighter
	if not (f is Fighter) or not is_instance_valid(f) or crushed.has(f.get_instance_id()):
		return
	var r := at - state.transform.origin
	var v := state.linear_velocity + state.angular_velocity.cross(r)
	var v0 := lv0 + av0.cross(r)
	if v0.length() > v.length():
		v = v0
	var raw := v.length() * Tuning.f("cover.topple_hit_kg")
	var J := minf(raw, Tuning.f("cover.topple_hit_J_max"))
	if J < Breakable.J_MIN:
		return
	var ev := HitEvent.new()
	J = Smash.under(ev, f, part, J)
	crushed[f.get_instance_id()] = J
	crush_raw[f.get_instance_id()] = raw
	if J <= 0.0:
		return
	ev.kind = "blunt"
	ev.set_meta(&"wreck", preload("res://scripts/duel/party_smash.gd").thrown(f))
	ev.part = String(part.part_name)
	ev.can_sever = false   # (the map's own falling stone is no player's spell: it breaks, it never severs, DESIGN "מלכודות במפות לא כורתות")
	ev.point = at
	ev.velocity = v
	ev.mass_kg = J / maxf(v.length(), 0.001)
	ev.normal = -v.normalized() if v.length() > 0.001 else Vector3.UP
	if HitQueue.current != null and is_instance_valid(HitQueue.current):
		HitQueue.current.push(ev, f, part, J, at)
	else:
		SpellHits.apply.call_deferred(ev, f, part, J, at)   # (not inside the physics step's own callback)
	# (A column on him puts him on the ground: the shaft bends him under it, but its pieces, once it breaks, are rubble
	# that does not press on a man, and his legs would stand him straight back up through them.)
	if J >= Tuning.f("cover.topple_fell_J"):
		(f as Fighter).fall.call_deferred(Tuning.f("cover.topple_down_s"), true)


## Where it landed: 2-4 pieces along it, by the pieces' heights on the column (the biggest gaps between them), each a
## Breakable.Piece with the shaft's motion at that point (x cover.topple_band_keep).
func _split() -> void:
	if not is_inside_tree():
		return
	if stack_split:
		_split_stack()
		return
	var lim: Array = Tuning.arr("cover.topple_bands")
	# (Its head, where it has one, comes off by itself and rolls on: the last of it to lie still.)
	var head := _head()
	var ys := []
	for c in _chunks:
		if not c in head:
			ys.append(float(c.y))
	ys.sort()
	var span: float = ys[ys.size() - 1] - ys[0]
	var n := clampi(int(roundf(span / Tuning.f("cover.topple_band_m"))), int(lim[0]), int(lim[1]) - int(not head.is_empty()))
	n = mini(n, ys.size())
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
		if c in head:
			continue
		var g := 0
		while g < cuts.size() and float(c.y) > float(cuts[g]):
			g += 1
		(groups[g] as Array).append(c)
	if not head.is_empty():
		groups.append(head)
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
		# (They part where it broke: each is let go a little further out than the one before, and turned a little askew.)
		if not bands.is_empty():
			p.linear_velocity += xf.basis.y.slide(Vector3.UP) * Tuning.f("cover.topple_part_m_s") * bands.size()
			p.angular_velocity += Vector3.UP * Tuning.f("cover.topple_part_rad_s") * (1.0 if bands.size() % 2 == 0 else -1.0)
		# (Fixed where it lies cover.topple_settle_s after it lands, still or not: Breakable.Piece fixes a piece at 7 s of
		# age. A band rocking against the stump or a chip under it never came to rest within that in one run of the gate.)
		p.age = maxf(0.0, 7.0 - Tuning.f("cover.topple_settle_s"))
		if is_same(grp, head):
			_roll(p, xf.basis.y)
		for o in bands:
			p.add_collision_exception_with(o)
		# (Not with the stump any more: a band that came down across it rests on it, never in it.)
		bands.append(p)
		_count(p)
	ys.append_array(head.map(func(c): return float(c.y)))
	if not Breakable.quiet:
		# Where it struck the ground, all along it (Smash.landed).
		var line := []
		var kg_all := 0.0
		for c in _chunks:
			kg_all += float(c.kg)
		var steps := maxi(2, int(ceilf(span / 0.45)))
		for k in steps + 1:
			line.append(xf * (Vector3(_com.x, lerpf(ys[0], ys[-1], float(k) / float(steps)), _com.z) - _com))
		Breakable.Smash.landed(self, line, prop_kind, kg_all / float(Breakable.KINDS.get(prop_kind, Breakable.KINDS.stone).density))
		if Sfx != null:
			var contact := land_at if land_at.is_finite() else global_position
			Sfx.play("thud", contact, 1.0)
			Sfx.play(String((Breakable.KINDS.get(prop_kind, Breakable.KINDS.stone).snd as Array)[1]), contact, 0.9)
	landed.emit(self, bands)
	queue_free()


## The pieces of its head (a capital): what lies wholly within cover.topple_head_m of its top, of a shaft long enough to
## lie as cover without it. Empty where it has none.
func _head() -> Array:
	var top := -INF
	var foot := INF
	for c in _chunks:
		var box: AABB = (c.mi as MeshInstance3D).mesh.get_aabb()
		top = maxf(top, box.end.y)
		foot = minf(foot, box.position.y)
	if top - foot < 2.2:
		return []
	var out := _chunks.filter(func(c): return (c.mi as MeshInstance3D).mesh.get_aabb().position.y > top - Tuning.f("cover.topple_head_m"))
	return out if out.size() > 0 and _chunks.size() - out.size() >= 3 else []


## It lies across the way the fall went, so it rolls off sideways like a wheel, to where the ground is open (the court's
## middle), and lies still a little after all the rest.
func _roll(p: RigidBody3D, up: Vector3) -> void:
	var along := up.slide(Vector3.UP)
	along = along.normalized() if along.length() > 0.1 else Vector3.UP.cross(axis)
	p.linear_damp = 0.1
	p.angular_damp = 0.5
	var side := along.cross(Vector3.UP)
	if side.dot(global_position) > 0.0:
		side = -side
	var way := (side + along * 0.3).normalized()
	p.linear_velocity = way * Tuning.f("cover.topple_head_m_s") + Vector3.UP * 1.3
	p.angular_velocity = Vector3.UP.cross(side) * Tuning.f("cover.topple_head_m_s") * 2.4
	(p as Breakable.Piece).age = maxf(0.0, 7.0 - Tuning.f("cover.topple_settle_s") - 1.5)


## (Ordan) A stack splits into its blocks where it lands: each a piece of its own with the stack's motion there (x
## cover.topple_band_keep); the impact's dust ring and the material's chunk burst.
func _split_stack() -> void:
	var keep := Tuning.f("cover.topple_band_keep")
	var xf := global_transform
	var info: Dictionary = Breakable.KINDS.get(stack_kind, Breakable.KINDS.stone)
	var top: Dictionary = _chunks.reduce(func(a, c): return c if float(c.y) > float(a.y) else a)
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
		if c == top and _chunks.size() >= 3 and float(c.litres) < 260.0:
			_roll(p, xf.basis.y)
		p.set_meta("kind", stack_kind)
		p.set_meta("litres", float(c.litres))
		p.add_to_group("ammo")
		for o in bands:
			p.add_collision_exception_with(o)
		bands.append(p)
		_count(p)
		DustFx.ring(at, info.dust, float(c.litres))
	if not Breakable.quiet:
		var line := []
		var litres := 0.0
		for c in _chunks:
			line.append(xf * (c.com as Vector3))
			litres += float(c.litres)
		Breakable.Smash.landed(self, line, stack_kind, litres)
	var contact := land_at if land_at.is_finite() else global_position
	ChunkSound.burst(String(info.get("chunk", "stone")), 400, contact, 1.0)
	if not Breakable.quiet and Sfx != null:
		Sfx.play("thud", contact, 1.0)
	landed.emit(self, bands)
	queue_free()
