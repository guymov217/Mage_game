extends Node
## The Great Library (scripts/ordan/maps/library.gd; docs/DESIGN.md "המפות", "כללי בניית מפות ל-PvP";
## docs/maps/great_library.md; docs/style/environment_bar.md hard gates 1, 2, 3, 5, 10, 11). Every PvP map rule:
## a water source equidistant from the spawns, 3+ cover each falling in two strong hits, the hall built of the structure's
## sleeping blocks over bedrock (everything breaks; tests/test_lib_breaks.gd breaks it), symmetric
## spawns 12 m apart facing each other, the lane and the camera cylinders clear, no hiding place behind anything but cover,
## point symmetry of every collider and Breakable, the weakened bookcase marked as a hazard (lean, colour, sound);
## that everything wooden is Wrecksmith's "wood" and flammable (paper faster); the 24 animatable books; the budgets;
## determinism (two builds, headless and drawn, give the same colliders and Breakables in the same order).

var t

const LANE_X := 9.0
const LANE_Z := 3.0
const LANE_Y0 := 0.25
const LANE_Y1 := 2.4
const CAM_R := 3.9
const CAM_Y0 := 1.5
const CAM_Y1 := 4.2

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _lib(headless := true) -> GreatLibrary:
	var g := GreatLibrary.new()
	add_child(g)
	g.build(headless)
	return g

func _done(g: GreatLibrary) -> void:
	g.queue_free()
	Physique.forced = ""
	Breakable.quiet = false

## A structure block's world box.
func _block_box(b: Breakable) -> AABB:
	return b.global_transform * b.local_box

## Each collision body of the map (statics and Breakables): [body, world centre of its shape, a size key, kind].
func _bodies(g: GreatLibrary) -> Array:
	var out := []
	for b in g.statics + g.props:
		for cs in (b as Node).get_children():
			if cs is CollisionShape3D:
				var c: Vector3 = (cs as CollisionShape3D).global_position
				out.append([b, c, _size_key((cs as CollisionShape3D).shape), String(b.get("kind")) if b is Breakable else "static"])
	return out

func _size_key(s: Shape3D) -> String:
	if s is BoxShape3D:
		var v := (s as BoxShape3D).size
		var a := [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
		# (a box turned 90 or 180 degrees about y is the same box)
		return "box %.2f %.2f %.2f" % [minf(a[0], a[2]), a[1], maxf(a[0], a[2])]
	if s is CylinderShape3D:
		return "cyl %.2f %.2f" % [(s as CylinderShape3D).radius, (s as CylinderShape3D).height]
	return s.get_class()

## A collision shape's world AABB.
func _aabb(cs: CollisionShape3D) -> AABB:
	var s := cs.shape
	var local := AABB()
	if s is BoxShape3D:
		local = AABB(-(s as BoxShape3D).size * 0.5, (s as BoxShape3D).size)
	elif s is CylinderShape3D:
		var r := (s as CylinderShape3D).radius
		var h := (s as CylinderShape3D).height
		local = AABB(Vector3(-r, -h * 0.5, -r), Vector3(r * 2.0, h, r * 2.0))
	return cs.global_transform * local

func _in_lane(ab: AABB) -> bool:
	return ab.position.x < LANE_X and ab.end.x > -LANE_X and ab.position.z < LANE_Z and ab.end.z > -LANE_Z and ab.position.y < LANE_Y1 and ab.end.y > LANE_Y0

## Does the box reach into the camera cylinder round a spawn (its xz distance to the spawn under r, and the heights overlap)?
func _in_cam(ab: AABB, sp: Vector3) -> bool:
	if ab.position.y >= CAM_Y1 or ab.end.y <= CAM_Y0:
		return false
	var cx := clampf(sp.x, ab.position.x, ab.end.x)
	var cz := clampf(sp.z, ab.position.z, ab.end.z)
	return Vector2(cx - sp.x, cz - sp.z).length() < CAM_R

func _mesh_aabbs(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).is_visible_in_tree():
		out.append([n, (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()])
	for c in n.get_children():
		_mesh_aabbs(c, out)


func test_a_water_source_equidistant_from_both_spawns() -> void:
	var g := _lib()
	await _steps(2)
	var ws := get_tree().get_nodes_in_group("water_source")
	t.check(ws.size() >= 1 and ws.all(func(w): return w is Area3D), "at least one water source, an Area3D (%d)" % ws.size())
	var w: Area3D = g.water
	t.check(ws.has(w), "the cistern's water is in the group")
	var c := w.global_position
	var da := c.distance_to((g.spawns[0] as Marker3D).global_position)
	var db := c.distance_to((g.spawns[1] as Marker3D).global_position)
	t.check(da < 8.0 and db < 8.0, "within 8 m of both spawns (%.2f, %.2f)" % [da, db])
	t.check(absf(da - db) < 0.1, "equidistant (%.3f vs %.3f)" % [da, db])
	t.check(not (g.cistern is Breakable), "the cistern does not break")
	_done(g)

func test_six_cover_pieces_each_falls_in_two_strong_hits() -> void:
	var g := _lib()
	await _steps(2)
	t.check(g.cover.size() >= 3, "at least 3 cover pieces (%d)" % g.cover.size())
	t.eq(g.tables.size(), 2, "two reading tables")
	t.eq(g.cases.size(), 4, "four tall bookcases")
	var J := Tuning.f("cover.strong_hit_J")
	var sp: Array = g.spawns
	for b: Breakable in g.cover:
		var c := b.global_position + Vector3(0, 0.6, 0)
		var near: Vector3 = (sp[0] as Marker3D).global_position if c.distance_to((sp[0] as Marker3D).global_position) < c.distance_to((sp[1] as Marker3D).global_position) else (sp[1] as Marker3D).global_position
		var dir := (c - near)
		dir.y = 0.0
		dir = dir.normalized()
		b.struck(c, J, dir)
		t.check(is_instance_valid(b) and not b.broken, "%s at %s stands after one strong hit (%.0f of %.0f hp left)" % [b.name, str(b.position), b.hp, b.hp_max])
		b.struck(c, J, dir)
		t.check(b.broken, "%s falls at the second" % b.name)
	_done(g)

func test_the_hall_is_built_of_blocks_over_bedrock() -> void:
	# docs/DESIGN.md "החלטות על פיזיקה והרס" (everything in a map breaks): the flagstones, walls, arcades and galleries,
	# vaults, stairs and the cistern's kerb are the structure's Breakable blocks (lib_hall) on the world layer; under the
	# flagstones the bedrock never breaks; nothing else is static.
	var g := _lib()
	await _steps(2)
	t.check(g.floor_body is FloorLayer and g.floor_body.collision_layer == VoxelPart.LAYER_WORLD, "the bedrock is a FloorLayer on the world layer")
	t.eq(g.statics, [g.floor_body], "and it is the map's only static")
	var bed := Tuning.f("lib.bedrock_y_m")
	t.check(absf((g.floor_body as FloorLayer).top_y - bed) < 0.001, "its top at lib.bedrock_y_m (%.2f)" % bed)
	for tag in ["floor", "north_wall", "south_wall", "east_wall", "west_wall", "north_arcade", "south_arcade", "north_vault", "south_vault", "cistern", "spiral_0", "spiral_1", "spiral_2", "spiral_3"]:
		var n := 0
		var bad := 0
		for id in g.ids(tag):
			var b := g.block(id)
			if b == null:
				bad += 1
				continue
			n += 1
			if b.collision_layer != VoxelPart.LAYER_WORLD:
				bad += 1
		t.check(n >= 20 and bad == 0, "%s: %d Breakable blocks on the world layer (%d wrong)" % [tag, n, bad])
	t.check(g.masonry.size() <= Tuning.i("structure.max_nodes"), "the hall within structure.max_nodes (%d)" % g.masonry.size())
	t.eq(Array(g.structure.graph.floating()), [], "every block held at build")
	var space := get_viewport().world_3d.direct_space_state
	var flag := 0
	for x in [-8.0, 3.0, 8.0]:
		for z in [-5.5, 2.0, 5.5]:
			var p := Vector3(x, 0.0, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 1.0, VoxelPart.LAYER_WORLD))
			if not hit.is_empty() and hit.collider is Breakable and g.ids("floor").has(int((hit.collider as Breakable).node)) and absf((hit.position as Vector3).y) < 0.03:
				flag += 1
	t.eq(flag, 9, "a wizard stands on flagstones at y = 0 at all 9 sampled points")
	var wd: Dictionary = g.asset.get("ward", {})
	t.check(g.ward != null and float(wd.x0) < -11.8 and float(wd.x1) > 11.8 and float(wd.z0) < -9.8 and float(wd.z1) > 9.8, "the academy's ward stands behind the walls")
	t.check(g.masonry.all(func(b): return not (b as Node).is_in_group("flammable") or (b as Breakable).kind == "wood"), "the stone does not burn")
	_done(g)

func test_the_spawns_are_twelve_metres_apart_and_face_each_other() -> void:
	var g := _lib()
	t.eq(g.spawns.size(), 2, "two spawns")
	var a: Marker3D = g.spawns[0]
	var b: Marker3D = g.spawns[1]
	var d := a.position.distance_to(b.position)
	t.check(absf(d - Tuning.f("duel.spawn_distance_m")) < 0.01, "%.2f m apart (duel.spawn_distance_m)" % d)
	var ab := b.position - a.position
	t.check(absf(wrapf(a.rotation.y - atan2(ab.x, ab.z), -PI, PI)) < deg_to_rad(0.5) and absf(wrapf(b.rotation.y - atan2(-ab.x, -ab.z), -PI, PI)) < deg_to_rad(0.5), "each faces the other")
	t.check((a.position + b.position).length() < 0.01, "point-symmetric about the centre")
	_done(g)

func test_every_collider_and_breakable_has_its_point_symmetric_twin() -> void:
	var g := _lib()
	await _steps(1)
	var bodies := _bodies(g)
	var lone := []
	for e in bodies:
		var c: Vector3 = e[1]
		var twin := Vector3(-c.x, c.y, -c.z)
		var found := false
		for f in bodies:
			if (f[1] as Vector3).distance_to(twin) < 0.01 and f[2] == e[2] and f[3] == e[3]:
				found = true
				break
		if not found:
			lone.append("%s %s %s" % [(e[0] as Node).name, str(c), e[2]])
	t.check(lone.is_empty(), "every shape has its twin through the centre (missing: %s)" % ", ".join(lone))
	t.check(bodies.size() > 30, "and there are shapes to check (%d)" % bodies.size())
	var pairs := [["north_wall", "south_wall"], ["east_wall", "west_wall"], ["north_arcade", "south_arcade"], ["north_vault", "south_vault"], ["spiral_0", "spiral_1"], ["spiral_2", "spiral_3"]]
	for pr in pairs:
		var va := 0.0
		var vb := 0.0
		for id in g.ids(pr[0]):
			va += _block_box(g.block(id)).get_volume()
		for id in g.ids(pr[1]):
			vb += _block_box(g.block(id)).get_volume()
		t.check(absf(va - vb) < 0.1 * maxf(va, vb), "%s and %s are twins (their blocks' bulk %.1f vs %.1f m3)" % [pr[0], pr[1], va, vb])
	# The lights near the lane: symmetric under the point AND the x mirror (the moon across the duel axis).
	var pos := []
	for l in g.lights:
		if l is OmniLight3D:
			pos.append((l as Node3D).position)
	var bad := 0
	for p: Vector3 in pos:
		var pt := pos.any(func(q): return (q as Vector3).distance_to(Vector3(-p.x, p.y, -p.z)) < 0.01)
		var mx := pos.any(func(q): return (q as Vector3).distance_to(Vector3(-p.x, p.y, p.z)) < 0.01)
		if not (pt and mx):
			bad += 1
	t.eq(bad, 0, "every lamp has its point twin and its mirror twin")
	var moon: DirectionalLight3D = g.lights[0]
	var d := moon.global_transform.basis * Vector3(0, 0, -1)
	t.check(absf(d.x) < 0.001, "the moon shines across the duel axis (dir %s)" % str(d))
	_done(g)

func test_the_lane_and_the_camera_cylinders_are_clear() -> void:
	var g := _lib()
	await _steps(1)
	var allowed := g.cover.duplicate()
	var kerb := g.ids("cistern")
	var bad := []
	var sps := [(g.spawns[0] as Marker3D).position, (g.spawns[1] as Marker3D).position]
	for b in g.statics + g.props:
		for cs in (b as Node).get_children():
			if not (cs is CollisionShape3D):
				continue
			var ab := _aabb(cs)
			if b == g.floor_body:
				t.check(ab.end.y <= 0.001, "the floor's top is y = 0")
				continue
			if _in_lane(ab) and not allowed.has(b):
				bad.append("lane: %s %s" % [(b as Node).name, str(ab)])
			for sp: Vector3 in sps:
				if _in_cam(ab, sp) and not g.cover.has(b):
					bad.append("camera: %s %s" % [(b as Node).name, str(ab)])
	# The structure's blocks: flagstones lie flush (y <= 0), the cistern's kerb may stand in the lane.
	for b: Breakable in g.masonry:
		var ab := _block_box(b)
		if ab.end.y <= 0.02:
			continue
		if _in_lane(ab) and not kerb.has(b.node):
			bad.append("lane: %s %s" % [b.name, str(ab)])
		for sp: Vector3 in sps:
			if _in_cam(ab, sp):
				bad.append("camera: %s %s" % [b.name, str(ab)])
	t.check(bad.is_empty(), "nothing but cover and the cistern in the lane box, nothing but cover in the camera cylinders (%s)" % "; ".join(bad))
	# No hiding place: anything a wizard can stand behind in the walkable nave is cover, under 1 m, or flush with a wall.
	var nave := Tuning.f("lib.nave_half_z_m")
	var hide := []
	for b in g.statics + g.props:
		if b == g.floor_body or g.cover.has(b):
			continue
		for cs in (b as Node).get_children():
			if cs is CollisionShape3D:
				var ab := _aabb(cs)
				# (reaching into the walkable nave by more than 5 cm: the piers' faces are the nave's edge, engaged in the parapet)
				var in_nave := ab.position.z < nave - 0.05 and ab.end.z > -nave + 0.05 and ab.position.x < 10.5 and ab.end.x > -10.5
				if in_nave and ab.end.y > 1.0 and ab.position.y < 1.8:
					hide.append("%s %s" % [(b as Node).name, str(ab)])
	for b: Breakable in g.masonry:
		var ab := _block_box(b)
		var in_nave := ab.position.z < nave - 0.05 and ab.end.z > -nave + 0.05 and ab.position.x < 10.5 and ab.end.x > -10.5
		if in_nave and ab.end.y > 1.0 and ab.position.y < 1.8:
			hide.append("%s %s" % [b.name, str(ab)])
	t.check(hide.is_empty(), "no tall thing in the nave but cover (%s)" % "; ".join(hide))
	_done(g)

func test_the_drawing_keeps_out_of_the_lane_and_the_camera() -> void:
	# The drawn build (models, glass, water, shafts) checked by every mesh's box: floor-flush dressing (under 2 cm) is
	# allowed in the lane; what stands there must be part of the cover or the cistern (their boxes grown 10 cm).
	var g := _lib(false)
	await _steps(1)
	var meshes := []
	_mesh_aabbs(g, meshes)
	t.check(meshes.size() > 60, "the drawing is there (%d meshes)" % meshes.size())
	var owners := []
	for b in g.cover:
		for cs in (b as Node).get_children():
			if cs is CollisionShape3D:
				owners.append(_aabb(cs).grow(0.1))
	var kerb := AABB()
	for id in g.ids("cistern"):
		kerb = _block_box(g.block(id)) if kerb.size == Vector3.ZERO else kerb.merge(_block_box(g.block(id)))
	owners.append(kerb.grow(0.1))
	var sps := [(g.spawns[0] as Marker3D).position, (g.spawns[1] as Marker3D).position]
	var bad := []
	for e in meshes:
		var mi: MeshInstance3D = e[0]
		var ab: AABB = e[1]
		if mi.material_override is ShaderMaterial and String(((mi.material_override as ShaderMaterial).shader as Shader).resource_path).ends_with("lib_shaft.gdshader"):
			continue   # (moonlight, not a thing)
		if ab.end.y <= 0.02:
			continue
		var inside := owners.any(func(o): return (o as AABB).encloses(ab))
		if _in_lane(ab) and not inside:
			bad.append("lane: %s %s" % [mi.get_parent().name + "/" + mi.name, str(ab)])
		for sp: Vector3 in sps:
			if _in_cam(ab, sp) and not inside:
				bad.append("camera: %s %s" % [mi.get_parent().name + "/" + mi.name, str(ab)])
	t.check(bad.is_empty(), "no drawing in the lane or the camera cylinders but the cover's and the cistern's (%s)" % "; ".join(bad.slice(0, 6)))
	_done(g)

func test_each_foe_is_seen_whole_from_the_other_spawn() -> void:
	# The reading tables stand off the meridian (lib.table_z_m): from behind each spawn at the magister camera's height,
	# the foe on the other spawn is seen from his shins to his hat (nothing of the map between).
	var g := _lib()
	await _steps(2)
	var space := get_viewport().world_3d.direct_space_state
	var blocked := []
	for i in 2:
		var me := (g.spawns[i] as Marker3D).position
		var foe := (g.spawns[1 - i] as Marker3D).position
		var back := (me - foe).normalized()
		var eye := me + back * 3.4 + Vector3(0, 2.9, 0)
		for y in [0.6, 1.0, 1.4, 1.8, 2.2]:
			for side in [-0.3, 0.0, 0.3]:
				var to := foe + Vector3(0, y, side)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, VoxelPart.LAYER_WORLD))
				if not hit.is_empty():
					blocked.append("%s at y %.1f by %s" % ["B" if i == 0 else "A", y, (hit.collider as Node).name])
	t.check(blocked.is_empty(), "nothing between (%s)" % ", ".join(blocked))
	var tz := Tuning.f("lib.table_z_m")
	t.check((g.tables[0] as Breakable).position.z > 0.0 and absf((g.tables[0] as Breakable).position.z - tz) < 0.01 and absf((g.tables[1] as Breakable).position.z + tz) < 0.01, "A's table at +z, B's at -z (point-symmetric)")
	_done(g)

func test_the_duels_leave_their_traces_outside_the_lane() -> void:
	# The bar's storytelling: a duel register on a lectern in each aisle, fire buckets by each door; Breakables (all
	# breaks), point-symmetric, outside the lane box and under 1 m where a wizard walks.
	var g := _lib()
	await _steps(1)
	var lect := g.props.filter(func(b): return (b as Breakable).model == "lib_lectern")
	var buck := g.props.filter(func(b): return (b as Breakable).model == "lib_buckets")
	t.eq(lect.size(), 2, "two duel registers")
	t.eq(buck.size(), 2, "two pairs of fire buckets")
	for b: Breakable in lect + buck:
		t.check(absf(b.position.z) > LANE_Z or absf(b.position.x) > LANE_X, "%s at %s is outside the lane" % [b.name, str(b.position)])
	t.check(buck.all(func(b): return absf((b as Breakable).position.x) > 10.0), "the buckets stand by the doors")
	t.check(lect.all(func(b): return absf((b as Breakable).position.z) > Tuning.f("lib.arcade_z_m")), "the registers stand in the aisles, behind the parapet")
	_done(g)

func test_a_struck_bookcase_leans_away_and_is_marked_as_a_hazard() -> void:
	var g := _lib()
	await _steps(2)
	var c: Breakable = g.cases[0]
	var cs: CollisionShape3D = c.whole_shape
	var up0 := cs.global_transform.basis.y.normalized()
	var dir := Vector3(0, 0, -1) if c.global_position.z < 0.0 else Vector3(0, 0, 1)
	c.struck(c.global_position + Vector3(0, 1.3, 0) - dir * 0.3, Tuning.f("cover.strong_hit_J"), dir)
	await _steps(1)
	var up1 := cs.global_transform.basis.y.normalized()
	var ang := rad_to_deg(up0.angle_to(up1))
	t.check(absf(ang - Tuning.f("lib.case_lean_deg")) < 0.5, "it leans %.2f degrees (lib.case_lean_deg), its collider too" % ang)
	t.check(up1.dot(dir) > 0.0, "away from the blow")
	t.check(c.global_position.y > -0.01, "pivoting on its foot (not sunk into the floor)")
	var hz := get_tree().get_nodes_in_group("hazard")
	t.check(hz.has(c), "it is a hazard now")
	t.check(hz.all(func(h): return h.has_meta("hazard_color") and h.has_meta("hazard_sound")), "every hazard is marked in colour and in sound")
	var hc: Color = c.get_meta("hazard_color")
	t.check(hc.get_luminance() >= 0.6 and hc.s < 0.15, "its warning dust is pale and neutral against the dark wood (%s)" % str(hc))
	t.check(Tuning.i("lib.hazard_dust_n") >= 30 and Tuning.i("lib.hazard_books") >= 2, "a visible trickle (%d grains) and books sliding off (%d)" % [Tuning.i("lib.hazard_dust_n"), Tuning.i("lib.hazard_books")])
	c.struck(c.global_position + Vector3(0, 1.3, 0), Tuning.f("cover.strong_hit_J"), dir)
	t.check(c.broken, "and the second strong hit fells it")
	_done(g)

func test_wood_is_wreck_smiths_wood_and_burns_paper_faster() -> void:
	var g := _lib()
	await _steps(1)
	t.check(g.props.size() > 6, "the wooden props (%d)" % g.props.size())
	var wood := Breakable.KINDS["wood"]
	for b: Breakable in g.props:
		t.check(b.kind == "wood" and b.is_in_group("flammable"), "%s is Wrecksmith's wood and flammable" % b.name)
		t.check(absf(b.hp_max / float(wood.hp) - roundf(b.hp_max / float(wood.hp) * 100.0) / 100.0) < 0.01, "%s: its hit points are wood's times a multiplier" % b.name)
	var shelves := g.props.filter(func(b): return (b as Breakable).model in ["lib_shelf_wall", "lib_shelf_gallery", "lib_shelf_end", "lib_bookcase"])
	t.eq(shelves.size(), 16, "16 shelf units and bookcases")
	t.check(shelves.all(func(b): return absf(float(b.get_meta("burn_mul")) - Tuning.f("lib.paper_burn_mul")) < 0.001 and b.get_meta("material") == "paper"), "everything holding books burns at the paper rate (lib.paper_burn_mul)")
	t.check(Tuning.f("lib.paper_burn_mul") > 1.0, "paper burns faster than wood")
	var plain := g.props.filter(func(b): return (b as Breakable).model == "lib_balustrade")
	t.check(plain.size() == 4 and plain.all(func(b): return float(b.get_meta("burn_mul")) == 1.0), "the balustrades burn as plain wood")
	_done(g)

func test_twenty_four_animatable_books_and_book_chunks() -> void:
	var g := _lib()
	await _steps(1)
	var bk := get_tree().get_nodes_in_group("animatable_book")
	t.eq(bk.size(), Tuning.i("lib.loose_books"), "24 loose books")
	var ids := {}
	var lone := 0
	for m: Marker3D in bk:
		ids[int(m.get_meta("id"))] = true
		t.check(m.get_meta("size") in ["octavo", "folio"] and m.get_meta("on") in ["table", "floor", "cart"], "book %d tagged" % int(m.get_meta("id")))
		var p := m.global_position
		if not bk.any(func(o): return (o as Marker3D).global_position.distance_to(Vector3(-p.x, p.y, -p.z)) < 0.01):
			lone += 1
	t.eq(ids.size(), 24, "each its own id")
	t.eq(lone, 0, "point-symmetric")
	var floor_books := bk.filter(func(m): return m.get_meta("on") == "floor")
	t.check(floor_books.all(func(m): return absf((m as Marker3D).global_position.z) > LANE_Z), "the books on the floor lie outside the lane")
	for model in ["lib_bookcase", "lib_shelf_wall", "lib_shelf_gallery", "lib_shelf_end"]:
		var tpl := VoxelArt.make(model + "_chunks")
		var n := 0
		var bks := 0
		if tpl != null:
			for ch in tpl.get_children():
				n += 1
				if String(ch.name).ends_with("_bk"):
					bks += 1
			tpl.free()
		t.check(n > 0 and bks > 0 and bks < n, "%s breaks into %d pieces, %d of them books (tagged _bk)" % [model, n, bks])
	_done(g)

func test_budgets() -> void:
	var g := _lib(false)
	await _steps(1)
	var omni := 0
	var shadowed := 0
	for l in g.lights:
		if l is OmniLight3D or l is SpotLight3D:
			omni += 1
		if (l as Light3D).shadow_enabled:
			shadowed += 1
	t.check(omni <= 20, "lights: %d omni/spot (<= 20)" % omni)
	t.eq(shadowed, 1, "one shadowed light (the moon)")
	var shapes := 0
	for b in g.statics + g.props:
		for cs in (b as Node).get_children():
			if cs is CollisionShape3D:
				shapes += 1
	t.check(shapes <= 140, "static collision shapes: %d (<= 140)" % shapes)
	t.check(g.props.size() <= 40, "Breakables: %d (<= 40)" % g.props.size())
	t.check(g.emitters.size() <= 4, "particle emitters: %d (<= 4)" % g.emitters.size())
	var alive := 0
	for e in g.emitters:
		alive += (e as CPUParticles3D).amount
	t.check(alive <= 300, "particles: %d (<= 300)" % alive)
	var rigid := 0
	for n in _all(g):
		if n is RigidBody3D:
			rigid += 1
	t.eq(rigid, 0, "no rigid body at rest in the built map")
	t.check(g.masonry.size() <= Tuning.i("structure.max_nodes"), "structure blocks: %d (<= structure.max_nodes)" % g.masonry.size())
	print("   LIB_COUNTS lights=%d shadowed=%d shapes=%d breakables=%d emitters=%d particles=%d blocks=%d" % [omni, shadowed, shapes, g.props.size(), g.emitters.size(), alive, g.masonry.size()])
	_done(g)

func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out

func _signature(g: GreatLibrary) -> String:
	var s := ""
	for e in _bodies(g):
		var b: Node = e[0]
		var c: Vector3 = e[1]
		s += "%s|%s|%.3f,%.3f,%.3f|%s;" % [(b as Breakable).model if b is Breakable else b.get_class(), e[3], c.x, c.y, c.z, e[2]]
	for b: Breakable in g.props:
		s += "%d:%s:%.1f;" % [b.pid - (g.props[0] as Breakable).pid, b.model, b.hp_max]
	for b: Breakable in g.masonry:
		var c := b.global_position
		s += "%d:%s:%s:%.3f,%.3f,%.3f;" % [b.node, b.model, b.kind, c.x, c.y, c.z]
	return s

func test_deterministic_and_headless_builds_the_same_world() -> void:
	var g1 := _lib(true)
	var s1 := _signature(g1)
	_done(g1)
	await _steps(2)
	var g2 := _lib(true)
	var s2 := _signature(g2)
	_done(g2)
	await _steps(2)
	var g3 := _lib(false)
	var s3 := _signature(g3)
	_done(g3)
	await _steps(2)
	t.check(s1.length() > 1000, "a signature to compare (%d chars)" % s1.length())
	t.eq(s1.md5_text(), s2.md5_text(), "two headless builds: the same colliders and Breakables in the same order")
	t.eq(s1.md5_text(), s3.md5_text(), "headless and drawn: the same")

func test_a_felled_bookcase_settles() -> void:
	# Drawn (the pieces only exist when drawn): two strong hits fell a bookcase; 8 s later no piece is awake.
	var g := _lib(false)
	await _steps(2)
	var c: Breakable = g.cases[1]
	var J := Tuning.f("cover.strong_hit_J")
	c.struck(c.global_position + Vector3(0, 1.3, 0), J, Vector3(0, 0, 1))
	await _steps(30)
	c.struck(c.global_position + Vector3(0, 1.3, 0), J, Vector3(0, 0, 1))
	t.check(c.broken, "it fell")
	await _steps(12)
	var n := Breakable.pieces.size()
	t.check(n > 6, "into pieces (%d)" % n)
	await _steps(120 * 8)
	var awake := 0
	for p in Breakable.pieces:
		if is_instance_valid(p) and not (p as RigidBody3D).freeze and not (p as RigidBody3D).sleeping:
			awake += 1
	t.eq(awake, 0, "no piece awake 8 s after the last blow")
	_done(g)
