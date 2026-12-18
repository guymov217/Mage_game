extends Node
## Ordan's Duelling Courtyard (scripts/ordan/courtyard.gd; docs/DESIGN.md "חצר הדו-קרבות"): its layout (an unbreakable floor and
## perimeter, the fountain in the middle with its water, 4 marble columns and 2 low stone walls as cover), the spawns 12 m apart
## facing each other, cover that falls in two strong blows, and build step 1's debug click that fells a column.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _court() -> Courtyard:
	return Courtyard.open(self, true)

func _done(c: Courtyard) -> void:
	c.queue_free()
	Physique.forced = ""

func test_the_layout_floor_perimeter_fountain_and_cover() -> void:
	var c := _court()
	await _steps(2)
	t.eq(c.columns.size(), 4, "four columns")
	t.eq(c.low_walls.size(), 2, "two low walls")
	var mine := 0
	for b in Breakable.all:
		if is_instance_valid(b) and (c.columns.has(b) or c.low_walls.has(b)):
			mine += 1
	t.eq(mine, 6, "all six are Breakable cover")
	var marble := c.columns.all(func(b): return b.kind == "marble" and b.model == "ac_column")
	var stone := c.low_walls.all(func(b): return b.kind == "stone" and b.model == "ac_low_wall")
	t.check(marble and stone, "marble columns and stone walls of the academy kit")
	# Everything breaks (docs/tech/destruction.md section 18): under the flagstones only the bedrock, around it all the ward;
	# the walls, the floor's top, the fountain and the founders are the structure's sleeping Breakables.
	t.check(c.floor_body is FloorLayer and c.floor_body.collision_layer == VoxelPart.LAYER_WORLD, "the floor's bottom is the bedrock (world: men stand on it once the stones above are gone)")
	t.check(c.perimeter.size() == 4 and c.perimeter.all(func(p): return not (p is CollisionObject3D)), "the perimeter is frames only: its walls are blocks")
	for tg in ["floor", "north_wall", "south_wall", "east_wall", "west_wall", "fountain", "founder_carto", "founder_scribe"]:
		var ids: Array = c.ids(tg)
		t.check(ids.size() > 0 and ids.all(func(n): return c.block(n) != null and c.block(n).collision_layer & VoxelPart.LAYER_WORLD != 0), "%s: %d Breakable blocks on the world layer" % [tg, ids.size()])
	var statics := c.find_children("*", "StaticBody3D", true, false).filter(func(n): return not (n is Breakable) and not (n is FloorLayer) and not (n is AcademyWard) and not (n.get_parent() is Debris) and not n.has_meta("heap_n"))
	t.eq(statics.size(), 0, "no other static body in the map (%s)" % [statics.map(func(n): return String(n.name))])
	t.check(c.ward != null and c.ward.x0 < -10.6 and c.ward.x1 > 10.6 and c.ward.z0 < -9.95 and c.ward.z1 > 9.95, "the academy's ward stands behind the walls")
	t.check(c.fountain.position.length() < 0.01, "the fountain is in the middle")
	var water := get_tree().get_nodes_in_group("water_source")
	t.check(water.size() == 1 and water[0] == c.water, "the fountain's water is the water source (%d)" % water.size())
	# Symmetric: each column has its mirror through the middle.
	var sym := 0
	for a in c.columns:
		for b in c.columns:
			if (a.position + b.position).length() < 0.01:
				sym += 1
	t.eq(sym, 4, "the columns stand in mirror pairs")
	t.check(absf(c.low_walls[0].position.x + c.low_walls[1].position.x) < 0.01, "so do the walls")
	_done(c)

func test_the_spawns_are_twelve_metres_apart_and_face_each_other() -> void:
	var c := _court()
	var a: Marker3D = c.spawns[0]
	var b: Marker3D = c.spawns[1]
	var d := a.position.distance_to(b.position)
	t.check(absf(d - Tuning.f("duel.spawn_distance_m")) < 0.001 and absf(d - 12.0) < 0.001, "12 m apart (%.2f)" % d)
	var ab := b.position - a.position
	t.check(absf(a.rotation.y - atan2(ab.x, ab.z)) < 0.001 and absf(b.rotation.y - atan2(-ab.x, -ab.z)) < 0.001, "each marker faces the other")
	await _steps(120)
	t.eq(c.wizards.size(), 2, "two wizards")
	for k in 2:
		var w: Wizard = c.wizards[k]
		var other: Wizard = c.wizards[1 - k]
		var fwd := w.f.torso.global_transform.basis.orthonormalized() * Vector3(0, 0, 1)
		var to := other.f.torso.global_position - w.f.torso.global_position
		to.y = 0.0
		t.check(fwd.dot(to.normalized()) > 0.9 and w.f.state == "stand", "%s stands facing the other (%.2f)" % [w.name, fwd.dot(to.normalized())])
	t.check(c.wizards[0].robe != c.wizards[1].robe, "in different robes")
	_done(c)

func test_two_strong_hits_fell_a_column_and_a_wall() -> void:
	var c := _court()
	await _steps(2)
	var J := Tuning.f("cover.strong_hit_J")
	for b: Breakable in [c.columns[0], c.low_walls[0]]:
		var at := b.global_position + Vector3(0, 0.6, 0)
		b.struck(at, J, Vector3(1, 0, 0))
		t.check(is_instance_valid(b) and not b.broken, "%s stands after one strong hit (%.0f hp left)" % [b.model, b.hp])
		b.struck(at, J, Vector3(1, 0, 0))
		t.check(b.broken, "and falls at the second")
	await _steps(2)
	t.check(not is_instance_valid(c.columns[0]) and not is_instance_valid(c.low_walls[0]), "both are gone from the scene")
	t.eq((c.columns + c.low_walls).filter(func(b): return is_instance_valid(b)).size(), 4, "the other four stand")
	_done(c)

func test_a_click_on_a_column_fells_it() -> void:
	var c := _court()
	await _steps(2)
	var col: Breakable = c.columns[1]
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = col.global_position + Vector3(-6, 2.0, 2.0)
	cam.look_at(col.global_position + Vector3(0, 1.5, 0))
	cam.current = true
	await _steps(2)
	var mp := cam.unproject_position(col.global_position + Vector3(0, 1.5, 0))
	var hit := c.click_at(cam, mp)
	t.check(hit == col, "the click's ray meets the column")
	t.check(col.broken, "one click (debug.click_J %.0f) knocks it down" % Tuning.f("debug.click_J"))
	var miss := c.click_at(cam, Vector2(2, 2))
	t.check(miss == null, "a click on the sky strikes nothing")
	cam.queue_free()
	_done(c)
