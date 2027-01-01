class_name FallingBlock
extends RigidBody3D
## One block falling whole (docs/tech/destruction.md section 7.1-7.2). Breakable.fall_whole makes it in the block's place:
## its whole shape (or, chipped, its box), its whole mesh (or its pieces still on it), its mass (litres left x density),
## from rest (gravity does it). Where it lands, on a contact impulse of masonry.land_break_J (by kind) once it has fallen
## masonry.land_min_drop_m, it bursts into its pieces (the cached template), keeping its motion x masonry.land_keep;
## if the step's burst budget is spent or the live-piece budget is full, it lies whole (good rubble, good cover). A wizard
## under it takes ONE blunt blow per fall through HitQueue (its speed x masonry.fall_hit_kg, held to
## masonry.fall_hit_J_max, above Breakable.J_MIN). At rest it fixes itself as Breakable.Piece does (1 s still, 7 s most).

const Smash := preload("res://scripts/duel/party_smash.gd")

signal landed(fb: FallingBlock, burst: bool)

var model := ""
var kind := ""
var pid := -1
var node := -1
var litres := 0.0
var top_y := 0.0
var age := 0.0
var still := 0.0
var done := false             # it has landed (burst, or lying whole)
var burst := false
var land_J := 0.0
var land_at := Vector3.INF
var crushed := {}             # fighter instance id -> the blow it took
var alive_idx: Array = []     # the template's pieces still on it
var _holder: Node = null
var _layers := 1               # the light it stood in (Breakable.lit_layers)


static func make(b: Breakable, _cause: int) -> FallingBlock:
	var fb := FallingBlock.new()
	fb.name = "FallingBlock"
	fb.model = b.model
	fb.kind = b.kind
	fb.pid = b.pid
	fb.node = b.node
	var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone)
	var t := Breakable.template(b.model)
	var lit := b.litres_total
	if b._assembled and not b._chunks.is_empty():
		lit = 0.0
		for i in b._chunks.size():
			if b._chunks[i].alive:
				fb.alive_idx.append(i)
				lit += float(b._chunks[i].litres)
	elif not t.is_empty():
		for i in (t.names as Array).size():
			fb.alive_idx.append(i)
	fb.litres = lit
	fb.mass = maxf(0.3, lit * float(info.density))
	fb.collision_layer = Breakable.LAYER_RUBBLE
	fb.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	fb.continuous_cd = true
	fb.contact_monitor = true
	fb.max_contacts_reported = 8
	fb.linear_damp = 0.05
	fb.angular_damp = 0.6
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.03
	fb.physics_material_override = pm
	var holder: Node = b._pieces_of if is_instance_valid(b._pieces_of) else b.get_parent()
	fb._holder = holder
	holder.add_child(fb)
	fb.global_transform = b.global_transform
	fb.top_y = b.global_position.y
	var cs := CollisionShape3D.new()
	if is_instance_valid(b.whole_shape) and not b._assembled:
		cs.shape = b.whole_shape.shape
		cs.transform = b.whole_shape.transform
	else:
		var bs := BoxShape3D.new()
		bs.size = b.local_box.size.max(Vector3.ONE * 0.05)
		cs.shape = bs
		cs.position = b.local_box.get_center()
	fb.add_child(cs)
	# What is drawn: its pieces still on it (chipped), else its whole mesh.
	if not Breakable.quiet:
		if b._assembled and is_instance_valid(b._root):
			var r := b._root
			b.remove_child(r)
			fb.add_child(r)
			r.transform = Transform3D()
			b._root = null
		else:
			var mi := MasonryDraw.whole_mesh(b.model)
			if mi != null:
				mi.layers = b.lit_layers()
				fb.add_child(mi)
	fb._layers = b.lit_layers()
	Riders.move_to(b, fb)
	Debris.count(fb)
	return fb


## A block can burst, sink, or leave whole with its map. Its pieces have their own registrations.
func _exit_tree() -> void:
	Breakable.pieces.erase(self)
	Debris.forget(self)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if done:
		return
	var drop := top_y - state.transform.origin.y
	var land := false
	for i in state.get_contact_count():
		var col := state.get_contact_collider_object(i)
		if col is VoxelPart:
			var part := (col as VoxelPart).host_part(state.get_contact_collider_shape(i))
			if not part.missing and not part.severed:
				_crush(state, part, state.get_contact_collider_position(i))
			continue
		var imp := state.get_contact_impulse(i).length()
		if imp > land_J or not land_at.is_finite():
			land_J = imp
			land_at = state.get_contact_collider_position(i)
		if drop >= Tuning.f("masonry.land_min_drop_m") and imp >= float((Tuning.value("masonry.land_break_J") as Dictionary).get(kind, 90.0)):
			land = true
	# (A short drop, or no knock hard enough: it lies whole once still.)
	if not land and state.get_contact_count() > 0 and state.linear_velocity.length() < 0.2 and age > 0.3:
		done = true
		landed.emit(self, false)
		_land_fx.call_deferred(false)
	if land:
		done = true
		_land.call_deferred()


## At rest a second (or seven at most), it is fixed where it lies, as Breakable.Piece is (here, not in the solver's
## callback: a sleeping body gets no callback).
func _physics_process(dt: float) -> void:
	age += dt
	if freeze:
		return
	if global_position.y < -4.0:
		queue_free()
		return
	if sleeping or (linear_velocity.length_squared() < 0.0025 and angular_velocity.length_squared() < 0.01):
		still += dt
	else:
		still = 0.0
	if (still > 1.0 or age > 7.0) and Debris.settled(self):
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		freeze = true
		contact_monitor = false
		set_physics_process(false)


## A wizard under it: one blow per fall.
func _crush(state: PhysicsDirectBodyState3D, part: VoxelPart, at: Vector3) -> void:
	var f = part.fighter
	if not (f is Fighter) or not is_instance_valid(f) or crushed.has(f.get_instance_id()):
		return
	var v := state.linear_velocity + state.angular_velocity.cross(at - state.transform.origin)
	var J := minf(v.length() * Tuning.f("masonry.fall_hit_kg"), Tuning.f("masonry.fall_hit_J_max"))
	if J < Breakable.J_MIN:
		return
	var ev := HitEvent.new()
	J = Smash.under(ev, f, part, J)
	crushed[f.get_instance_id()] = J
	if J <= 0.0:
		return
	ev.kind = "blunt"
	ev.set_meta(&"wreck", preload("res://scripts/duel/party_smash.gd").thrown(f))
	ev.part = String(part.part_name)
	ev.point = at
	ev.velocity = v
	ev.mass_kg = J / maxf(v.length(), 0.001)
	ev.normal = -v.normalized() if v.length() > 0.001 else Vector3.UP
	if HitQueue.current != null and is_instance_valid(HitQueue.current):
		HitQueue.current.push(ev, f, part, J, at)
	else:
		SpellHits.apply.call_deferred(ev, f, part, J, at)


## Where it landed: its pieces, if the budgets allow; else it lies whole.
func _land() -> void:
	if not is_inside_tree():
		return
	var s := Structure.current
	var can := Debris.room() and (s == null or not is_instance_valid(s) or s.take_burst())
	var t := Breakable.template(model)
	if not can or t.is_empty() or alive_idx.size() < 2:
		landed.emit(self, false)
		_land_fx(false)
		return
	burst = true
	if s != null and is_instance_valid(s):
		s.events.append([s.tick, "land", node, alive_idx.size()])
	var info: Dictionary = Breakable.KINDS.get(kind, Breakable.KINDS.stone)
	var keep := Tuning.f("masonry.land_keep")
	var xf := global_transform
	var v0 := linear_velocity
	var w0 := angular_velocity
	var small := Tuning.f("debris.gameplay_litres")
	for i in alive_idx:
		var c: Vector3 = (t.c as Array)[i]
		var li := float((t.litres as Array)[i])
		var at := xf * c
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%d:%d:land" % [pid, i])
		var out := (at - global_position)
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else Vector3(rng.randf() - 0.5, 0.0, rng.randf() - 0.5).normalized()
		var v := (v0 + w0.cross(at - global_position)) * keep + out * (0.6 + rng.randf() * 1.2) + Vector3(0, 0.6 + rng.randf() * 0.8, 0)
		if li < small:
			DustFx.specks(at, v.normalized(), li, info.chip, land_J)
			continue
		var p := Breakable.Piece.new()
		p.collision_layer = Breakable.LAYER_RUBBLE
		p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
		p.mass = maxf(0.3, li * float(info.density))
		p.continuous_cd = true
		p.linear_damp = 0.4
		p.angular_damp = 1.4
		var pm := PhysicsMaterial.new()
		pm.friction = 1.0
		pm.bounce = 0.05
		p.physics_material_override = pm
		_holder.add_child(p)
		p.global_transform = xf * Transform3D(Basis(), c)
		if not Breakable.quiet:
			var mi := Breakable.piece_mesh(t, i)
			mi.layers = _layers
			p.add_child(mi)
			mi.transform = Transform3D(Basis(), -c) * (t.xf as Array)[i]
		var cs := CollisionShape3D.new()
		cs.shape = Breakable._shapes.get("%s:%d" % [model, i])
		if cs.shape == null:
			Breakable.warm(model, true)
			cs.shape = Breakable._shapes.get("%s:%d" % [model, i])
		cs.position = -c
		p.add_child(cs)
		p.linear_velocity = v
		p.angular_velocity = w0 * keep + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 4.0
		p.set_meta("kind", kind)
		p.set_meta("litres", li)
		p.add_to_group("ammo")
		ChunkSound.knocker(p, String(info.get("chunk", "stone")), li)
		Debris.count(p)
	_land_fx(true)
	landed.emit(self, true)
	# Its riders (a torch) go with it.
	for n in get_children():
		if n is Node3D and not (n is CollisionShape3D) and not (n is MeshInstance3D) and n.name != model + "_chunks":
			if n.find_children("*", "Light3D", true, false).size() > 0 or n is Light3D:
				var gx := (n as Node3D).global_transform
				remove_child(n)
				_holder.add_child(n)
				(n as Node3D).global_transform = gx
				Riders.fade(n as Node3D)
	queue_free()


func _land_fx(broke: bool) -> void:
	if Breakable.quiet:
		return
	var info: Dictionary = Breakable.KINDS.get(kind, Breakable.KINDS.stone)
	var at := land_at if land_at.is_finite() else global_position
	DustFx.ring(at, info.dust, litres)
	if broke:
		DustFx.burst_cloud(at, info.dust, litres, kind)
	ChunkSound.burst(String(info.get("chunk", "stone")), clampi(int(litres * (2.0 if broke else 0.5)), 3, 400), at, 1.0 if broke else 0.7)
	if Sfx != null:
		Sfx.play("thud", at, clampf(litres / 300.0, 0.4, 1.0))
