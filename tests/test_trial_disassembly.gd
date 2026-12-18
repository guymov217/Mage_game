extends Node
## Real bodies on both sides of a cut. Check that particles come from the
## missing voxels, and that a refold or a second hit cannot spend them twice.
var t


func _debris() -> Array:
	return get_tree().get_nodes_in_group(Creature.CHIP_GROUP)


func _spawn(id: String) -> Creature:
	var fixture = preload("res://tests/test_trial_bodies.gd").new()
	add_child(fixture)
	return fixture._spawn(id, Vector3.UP * 4.0)


func test_blade_detaches_a_connected_slab_in_the_blade_plane() -> void:
	var a := _spawn("foldling_box")
	var p := a.torso
	var untouched := a.total_mass()
	var point := p.to_global(Vector3(-0.5, -0.5, -0.5) * p.vf)
	var hit := a.apply_hit(p, {"type":"edge", "point":point, "axis":Vector3.RIGHT, "dir":Vector3.FORWARD, "impulse":120.0})
	var n := a.visual.cell_count() as int
	t.eq(a.last_cells.size(), 100, "the edge cuts one whole 10 x 10 layer")
	t.eq(n, 600, "the disconnected five layers separate from the six remaining layers")
	t.eq(hit.removed.size(), 2, "one local cut plus one detached island of matter")
	t.eq(int(hit.dmg), 1200-n, "damage includes both the cut and the island")
	var cells := n
	var kg := a.total_mass()
	for ch: Chunk in _debris():
		kg += ch.mass
		cells += ch.boxes
	t.eq(cells,1200,"each voxel is on the body or one physical piece")
	t.check(is_equal_approx(untouched,kg), "body, knot and moving pieces conserve mass")
	t.eq(a.erase_cells(a.last_cells,true),0,"a second cut in an empty slot takes nothing")
	a.change_model("foldling_sheet")
	t.eq(a.visual.cell_count(),n,"unfolding preserves both the hole and the severed island")


func test_diagonal_cut_releases_joint_and_keeps_sibling() -> void:
	var a := _spawn("foldling_crane")
	var left: Creature.Core = a.body_for("wing_l")
	var right: Creature.Core = a.body_for("wing_r")
	var previous := left.joint
	var origin := a.part_target("wing_l")
	var axis := Vector3(1.0,1.0,0.0).normalized()
	var result := a.apply_hit(left, {"point":origin,"type":"edge","dir":Vector3.FORWARD,"axis":axis,"impulse":18.0})
	t.check(result.dmg > 0 and not a.last_cells.is_empty(), "diagonal strike removed material")
	var plane := axis.cross(Vector3.FORWARD)
	for k: Vector3i in a.last_cells:
		var offset: Vector3 = a.torso.to_global(a.visual.posed_point(k))-origin
		t.check(absf(plane.dot(offset)) < left.vf, "edge keeps the incoming blade angle")
	a.sever_piece("wing_l")
	t.check(not is_instance_valid(previous) and left.severed, "lost wing releases its hinge")
	t.check(not left.collision_layer and left.alive_count == 0, "no invisible collider where the wing was")
	t.check(is_instance_valid(right.joint) and not right.severed, "other wing keeps its own hinge")
	a.collapse()
	t.check(not a.active_part("wing_l"), "collapse never regenerates the severed wing")
	t.check(not a.alive and a.visual.cell_count() < 1200, "the dead page retains missing cells")


func test_ink_half_volume_and_frozen_shards() -> void:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_drops"),true)
	var a := d.spawn("ink_drops",Vector3.UP*1.5,"great_ink_drop")
	var volume := a.torso.half_ext.x * a.torso.half_ext.y * a.torso.half_ext.z
	CreatureDirector.Chapter._ink_size(a,3)
	var half := a.torso.half_ext.x * a.torso.half_ext.y * a.torso.half_ext.z
	t.check(is_equal_approx(half,volume*0.5) and is_equal_approx(a.torso.mass,3.6), "the collider and mass shrink with the liquid")
	d.impact(a,"ice","bolt",1.0,a.pos(),Vector3.DOWN)
	t.eq(a.memory.state,"frozen","ice freezes the body")
	var before := _debris().size()
	d.impact(a,"earth","bolt",1.0,a.pos(),Vector3.DOWN)
	t.check(not a.alive and _debris().size() > before, "stone shatters frozen ink into physical pieces")
	t.eq(a.visual.cell_count(),0,"there is no duplicate solid drop inside the ice shards")
	t.check(not get_tree().get_nodes_in_group(&"ordan_ink_marks").is_empty(), "the melting ink marks the floor")


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = down
	get_viewport().push_input(ev)


func test_player_can_squeeze_and_throw_the_gripped_page() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"),true)
	var a: Creature = d.active.front()
	await get_tree().physics_frame
	d.impact(a,"telekinesis","bolt",0.1,a.pos(),Vector3.RIGHT)
	for tick in 54:
		await get_tree().physics_frame
	t.check(d.held == a, "a crumpled ball follows the casting hand")
	var n: int = a.visual.cell_count()
	_key(KEY_Q,true)
	for tick in 25:
		await get_tree().physics_frame
	_key(KEY_Q,false)
	t.check(a.visual.cell_count() < n, "squeezing tears the actual paper")
	var after: int = a.visual.cell_count()
	_key(KEY_E,true)
	_key(KEY_E,false)
	for tick in 4:
		await get_tree().physics_frame
	t.check(d.held == null and a.torso.linear_velocity.dot(d.aim()) > 5.0,"throw releases the ball along the sight line")
	t.eq(a.visual.cell_count(),after,"letting go stops the squeeze")


func test_ink_grip_squeezes_and_preserves_aim_on_throw() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"),true)
	while d.active.size() > 1:
		d.defeat(d.active.back(),false)
	var a: Creature = d.active.front()
	await get_tree().physics_frame
	d.impact(a,"telekinesis","bolt",0.1,a.pos(),Vector3.RIGHT)
	var kg := a.total_mass()
	_key(KEY_Q,true)
	for tick in 16:
		await get_tree().physics_frame
	_key(KEY_Q,false)
	t.check(d.held == a and a.total_mass() < kg,"holding Q squeezes ink out of the drop")
	_key(KEY_E,true)
	_key(KEY_E,false)
	for tick in 4:
		await get_tree().physics_frame
	t.check(d.held == null and a.torso.linear_velocity.dot(d.aim()) > 5.0, "E throws the live drop")


func test_wounded_drops_conserve_the_remaining_ink_on_merge_and_split() -> void:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_drops"),true)
	while d.active.size() > 2:
		d.defeat(d.active.back(),false)
	var a: Creature = d.active[0]
	var b: Creature = d.active[1]
	b.torso.global_position = a.pos()+Vector3.RIGHT*0.35
	for drop: Creature in [a,b]:
		CreatureDirector.Chapter._splat(drop, 0.2)
	var left := a.total_mass()+b.total_mass()
	t.check(left < 2.4,"liquid was spilled")
	for i in Engine.physics_ticks_per_second:
		await get_tree().physics_frame
	if not t.eq(d.active.size(),1,"the pair merged"):
		return
	t.check(is_equal_approx(left,a.total_mass()),"the spilled ink stays on the floor during the merge")
	CreatureDirector.Chapter._scatter(a)
	var kg := 0.0
	for drop: Creature in d.active:
		kg += drop.total_mass()
	t.check(is_equal_approx(kg,left), "the split does not refill wounded drops")
	t.eq(d.active.size(),2,"two survivors")
