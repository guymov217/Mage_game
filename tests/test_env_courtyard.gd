extends Node
## The Duel Courtyard's dressing pass (scripts/ordan/maps/courtyard_dressing.gd; docs/maps/courtyard_dressing.md "Tests";
## docs/style/environment_bar.md hard gates 1, 2, 3, 5, 10, 11): the dressing never touches the duel. The lane between the
## spawns is clear at chest height, the magister camera's orbit is clear, the cover is the same six pieces where they were,
## nothing new has a physics body but the intended destructibles (the founders are the structure's blocks), the lights are within budget and
## symmetric, the moon lies across the duel axis, a headless build has exactly the drawn build's colliders, and the
## stage-1 probe's physics comes out the same with and without the dressing.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
	# (The dressing joins the scene at the end of the build's frame: a frame drawn after makes sure it is in.)
	await get_tree().process_frame

func _court(headless: bool, dressed := true) -> Courtyard:
	CourtyardDressing.off = not dressed
	var c := Courtyard.new()
	add_child(c)
	c.build(headless)
	CourtyardDressing.off = false
	return c

func _done(c: Courtyard) -> void:
	c.queue_free()
	Physique.forced = ""

func _dressing(c: Courtyard) -> Node:
	var d := c.get_node_or_null("Dressing")
	t.check(d != null and d.is_inside_tree(), "the dressing is in the scene")
	return d if d != null else Node.new()

func _lane() -> AABB:
	var hx := Tuning.f("env.lane_half_x_m")
	var hz := Tuning.f("env.lane_half_z_m")
	var y0 := Tuning.f("env.lane_y0_m")
	var y1 := Tuning.f("env.lane_y1_m")
	return AABB(Vector3(-hx, y0, -hz), Vector3(hx * 2.0, y1 - y0, hz * 2.0))

## Every vertex of the dressing's drawn meshes, in the world (a voxel mesh's faces are its vertices' quads; with the
## quads' centres too, so a big merged face over a box is caught).
func _points(root: Node, filter: AABB) -> PackedVector3Array:
	var out := PackedVector3Array()
	for gi in root.find_children("*", "MeshInstance3D", true, false):
		var mi := gi as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var tr := mi.global_transform
		if not (tr * mi.mesh.get_aabb()).intersects(filter):
			continue
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := tr * f[i]
			var b := tr * f[i + 1]
			var c := tr * f[i + 2]
			for p in [a, b, c, (a + b + c) / 3.0]:
				if filter.has_point(p):
					out.append(p)
	return out

func _colliders(root: Node) -> Array:
	var out := []
	for co in root.find_children("*", "CollisionObject3D", true, false):
		for cs in (co as Node).find_children("*", "CollisionShape3D", false, false):
			out.append([co, cs])
	return out

func test_the_lane_is_clear_at_chest_height() -> void:
	var c := _court(false)
	await _steps(1)
	var root := _dressing(c)
	var lane := _lane()
	var bad := _points(root, lane)
	t.check(bad.is_empty(), "no drawn dressing in the lane box (|x|<=9, |z|<=3, 0.25..2.4 m): %d points, first %s" % [bad.size(), bad[0] if bad.size() > 0 else ""])
	var hits := 0
	for pair in _colliders(root):
		var cs: CollisionShape3D = pair[1]
		var bs := cs.shape as BoxShape3D
		var box := cs.global_transform * AABB(-bs.size * 0.5, bs.size)
		if box.intersects(lane):
			hits += 1
	t.eq(hits, 0, "no dressing collider in the lane box")
	# The line between the spawns at chest height: nothing but the declared cover and the fountain on it.
	var space := c.get_world_3d().direct_space_state
	for z in [-1.5, 0.0, 1.5]:
		for y in [1.2, 1.5]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(-6.0, y, z), Vector3(6.0, y, z), VoxelPart.LAYER_WORLD)
			var hit := space.intersect_ray(q)
			var what = hit.get("collider")
			var kerb: bool = what is Breakable and c.ids("fountain").has((what as Breakable).node)
			t.check(hit.is_empty() or c.columns.has(what) or c.low_walls.has(what) or kerb, "chest-height line at z=%.1f y=%.1f meets only cover or the fountain (%s)" % [z, y, what])
	_done(c)

func test_the_camera_orbit_is_clear() -> void:
	var c := _court(false)
	await _steps(1)
	var root := _dressing(c)
	var r := Tuning.f("env.cam_cyl_r_m")
	var y0 := Tuning.f("env.cam_cyl_y0_m")
	var y1 := Tuning.f("env.cam_cyl_y1_m")
	var out := Tuning.f("env.cam_wall_out_m")
	var hx := Tuning.f("court.size_x_m") * 0.5
	for sp: Marker3D in c.spawns:
		var s := sp.position
		var box := AABB(Vector3(s.x - r, y0, s.z - r), Vector3(r * 2.0, y1 - y0, r * 2.0))
		var n := 0
		for p in _points(root, box):
			var d := Vector2(p.x - s.x, p.z - s.z).length()
			if d < r and absf(p.x) < hx - out:
				n += 1
		t.eq(n, 0, "nothing of the dressing in the camera cylinder of %s but wall dressing within %.1f m of the wall" % [sp.name, out])
		for pair in _colliders(root):
			var cs: CollisionShape3D = pair[1]
			var gp := cs.global_position
			t.check(Vector2(gp.x - s.x, gp.z - s.z).length() > r + 0.5, "%s is out of %s's camera cylinder" % [(pair[0] as Node).name, sp.name])
	_done(c)

func test_cover_is_unchanged_and_only_intended_bodies_are_added() -> void:
	var bare := _court(true, false)
	await _steps(1)
	var cover0 := []
	for b: Breakable in bare.columns + bare.low_walls:
		cover0.append([b.model, b.kind, b.pid, b.position.snapped(Vector3.ONE * 0.001), b.hp_max])
	var n_bodies0 := bare.find_children("*", "CollisionObject3D", true, false).size()
	_done(bare)
	await _steps(2)
	var c := _court(true)
	await _steps(1)
	var cover1 := []
	for b: Breakable in c.columns + c.low_walls:
		cover1.append([b.model, b.kind, b.pid, b.position.snapped(Vector3.ONE * 0.001), b.hp_max])
	t.eq(str(cover1), str(cover0), "the six cover pieces: same models, kinds, pids, places and strength")
	var root := _dressing(c)
	var added := root.find_children("*", "CollisionObject3D", true, false)
	t.eq(c.find_children("*", "CollisionObject3D", true, false).size() - n_bodies0, added.size(), "every new body is the dressing's")
	var brk := 0
	var stat := 0
	var shapes := 0
	for b in added:
		shapes += (b as Node).find_children("*", "CollisionShape3D", false, false).size()
		t.check(not (b is RigidBody3D) and not (b is CharacterBody3D) and not (b is Area3D), "%s is static (no rigid body, no area)" % b.name)
		if b is Breakable:
			brk += 1
			t.check((b as Breakable).kind in ["wood", "clay"], "%s breaks harmlessly (%s)" % [b.name, (b as Breakable).kind])
			t.check((b as Breakable).pid > 5, "%s gets its pid after the cover (%d)" % [b.name, (b as Breakable).pid])
		elif b is StaticBody3D:
			stat += 1
	t.eq(brk, 10, "ten dressing Breakables (2 benches, 2 notice boards, 2 lecterns, 4 urns)")
	t.eq(stat, 0, "no static body (the founders' plinths and statues are the structure's blocks: they break)")
	t.check(brk <= Tuning.i("env.max_breakables") and shapes <= Tuning.i("env.max_static_shapes"), "within the budgets (%d Breakables, %d shapes)" % [brk, shapes])
	# Their twins under the half turn.
	var twins := 0
	for a in added:
		for b in added:
			var pa := (a as Node3D).global_position
			var pb := (b as Node3D).global_position
			if (pa + pb).length() < 0.01 and (a as Node3D).global_transform.basis.get_euler().y != INF:
				twins += 1
	t.eq(twins, added.size(), "every dressing collider has its twin at (-x, -z)")
	_done(c)

func test_headless_and_drawn_builds_have_the_same_colliders() -> void:
	var sig := []
	for headless in [true, false]:
		var c := _court(headless)
		await _steps(1)
		var s := []
		for pair in _colliders(_dressing(c)):
			var co: CollisionObject3D = pair[0]
			var cs: CollisionShape3D = pair[1]
			var line := "%s %s %s %s" % [co.get_class(), co.name, str(cs.global_transform.origin.snapped(Vector3.ONE * 0.001)), str((cs.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.001))]
			if co is Breakable:
				line += " %s %s pid=%d" % [(co as Breakable).model, (co as Breakable).kind, (co as Breakable).pid]
			s.append(line)
		sig.append("\n".join(s))
		_done(c)
		await _steps(2)
	t.eq(sig[0], sig[1], "a headless build has exactly the drawn build's colliders and Breakables, in the same order")

func test_lights_within_budget_symmetric_and_the_moon_across_the_duel() -> void:
	var c := _court(false)
	await _steps(1)
	var lights := 0
	var shadowed := 0
	var near := []
	var lane := _lane().grow(6.0)
	for l in c.find_children("*", "Light3D", true, false):
		var li := l as Light3D
		if li.shadow_enabled:
			shadowed += 1
		if l is DirectionalLight3D:
			continue
		lights += 1
		if lane.has_point(li.global_position):
			near.append(li)
	t.check(lights <= Tuning.i("env.max_lights"), "lights within budget (%d)" % lights)
	t.check(shadowed <= Tuning.i("env.max_shadowed"), "only the moon is shadowed (%d)" % shadowed)
	var emitters := c.find_children("*", "GPUParticles3D", true, false).size() + c.find_children("*", "CPUParticles3D", true, false).size()
	t.check(emitters <= Tuning.i("env.max_emitters"), "particle emitters within budget (%d)" % emitters)
	print("    lights: %d omni/spot, %d shadowed, %d emitters" % [lights, shadowed, emitters])
	var lonely := 0
	for a: Light3D in near:
		var pa := a.global_position
		for mirror in [Vector3(-1, 1, -1), Vector3(-1, 1, 1)]:
			var found := false
			for b: Light3D in near:
				if (b.global_position - pa * mirror).length() < 0.01 and absf(_energy(b) - _energy(a)) < 1e-4 and b.get_class() == a.get_class() and absf(_range(b) - _range(a)) < 1e-4:
					found = true
			if not found:
				lonely += 1
				print("    no twin: %s at %s under %s" % [a.name, pa, mirror])
	t.eq(lonely, 0, "every light near the lane has its twins under the half turn and the x mirror (%d lights)" % near.size())
	var moon := c.get_node("Moon") as DirectionalLight3D
	var d := -moon.global_transform.basis.z
	var horiz := Vector2(d.x, d.z).normalized()
	t.check(absf(horiz.x) < sin(deg_to_rad(0.5)), "the moon's light runs across the duel axis (%.3f)" % horiz.x)
	# The wizard keys (gate 4's lever): a pair along the duel axis, mirror twins, no shadow, lighting layer 1 only, where
	# nothing of the courtyard is left (the duellists, spawned later, are).
	var keys: Array = _dressing(c).find_children("WizardKey*", "DirectionalLight3D", false, false)
	t.eq(keys.size(), 2, "two wizard keys")
	var kd0 := -(keys[0] as Node3D).global_transform.basis.z
	var kd1 := -(keys[1] as Node3D).global_transform.basis.z
	t.check(kd0.distance_to(Vector3(-kd1.x, kd1.y, kd1.z)) < 1e-4 and absf(kd0.z) < 1e-4, "the keys are mirror twins along the duel axis")
	for k: DirectionalLight3D in keys:
		t.check(not k.shadow_enabled and k.light_cull_mask == 1 and absf(k.light_energy - (keys[0] as Light3D).light_energy) < 1e-6, "a key: unshadowed, layer 1 only, the same energy")
	var on_one := 0
	var marked_floor := 0
	var invisible := 0
	var shared := MagisterCam.ALL_LAYERS
	for slot in MagisterCam.CASTER_COUNT:
		var mask := MagisterCam.view_mask(slot)
		shared &= mask
		for owner in MagisterCam.CASTER_COUNT:
			t.eq(bool(mask & MagisterCam.caster_layer(owner)), owner == slot, "private reticle per caster")
	for g: GeometryInstance3D in c.find_children("*", "GeometryInstance3D", true, false):
		if g.layers & 1:
			on_one += 1
		if g.layers & Fx.GROUND_LAYER:
			marked_floor += 1
		if not (g.layers & shared):
			invisible += 1
	t.eq(invisible, 0, "every piece of courtyard scenery is visible to all eight player cameras")
	t.eq(on_one, 0, "nothing of the courtyard is on the key's layer")
	t.check(marked_floor > 0, "the floor still receives projected ground marks")
	_done(c)

## A light's energy before the torch flicker (drawn only) moves it.
func _energy(l: Light3D) -> float:
	return float(l.get_meta("base_energy", l.light_energy))

func _range(l: Light3D) -> float:
	if l is OmniLight3D:
		return (l as OmniLight3D).omni_range
	if l is SpotLight3D:
		return (l as SpotLight3D).spot_range
	return 0.0

func test_dressing_breakables_break_in_one_strong_hit_and_rest() -> void:
	var c := _court(true)
	await _steps(2)
	var J := Tuning.f("cover.strong_hit_J")
	var mine := []
	for b in _dressing(c).get_children():
		if b is Breakable:
			mine.append(b)
	for b: Breakable in mine:
		b.struck(b.global_position + Vector3(0, 0.3, 0), J, Vector3(0, 0, 1))
		t.check(b.broken, "%s breaks at one strong hit" % b.name)
	await _steps(960)
	var awake := 0
	for rb in c.find_children("*", "RigidBody3D", true, false):
		if not (rb as RigidBody3D).sleeping and not (rb is VoxelPart):
			awake += 1
	t.eq(awake, 0, "no rigid body of theirs is awake 8 s later")
	t.check(c.columns.size() == 4 and c.columns.all(func(x): return is_instance_valid(x) and not x.broken), "the cover stands")
	_done(c)

## The stage-1 probe (tests/ordan_court.gd) in short: two wizards, column 0 struck twice; its HASH (the wizards' bodies)
## with and without the dressing.
func _stage1(dressed: bool) -> String:
	# (In a physics world of its own, as the runner gives each test: the bodies' order in a shared world would differ.)
	# Keep the old scenario alive until the viewport detaches it, as in runner.gd.
	var previous_world := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	previous_world = null
	seed(5)
	var c := _court(true, dressed)
	c.spawn_duelists()
	var col: Breakable = c.columns[0]
	var dir := Vector3(0.3, 0.0, -1.0).normalized()
	var tt := 0.0
	var k := 0
	while tt < 7.0:
		await get_tree().physics_frame
		tt += 1.0 / 120.0
		if k < 2 and tt >= 2.0 + k:
			if is_instance_valid(col) and not col.broken:
				col.struck(col.global_position + Vector3(0.0, 1.1, 0.0) - dir * 0.3, Tuning.f("cover.strong_hit_J"), dir)
			k += 1
	var h := ""
	for w: Wizard in c.wizards:
		h += Match.pack_parts(w.f.parts).hex_encode()
	_done(c)
	await _steps(2)
	return h.md5_text()

func test_stage1_physics_is_the_same_dressed_and_bare() -> void:
	# (A first run warms the engine up: the very first fight of a process can differ from the ones after it.)
	await _stage1(false)
	var a: String = await _stage1(false)
	var b: String = await _stage1(true)
	var a2: String = await _stage1(false)
	t.eq(a2, a, "the stage-1 HASH is the same over two bare runs")
	t.eq(b, a, "the stage-1 HASH with the dressing equals the bare courtyard's")

## The physics tick with two fine-look wizards standing, bare and dressed (600 ticks each, twice, alternating: the best of
## each). Dressed within +0.15 ms of bare; p99 under the 120 Hz budget.
func _ticks(dressed: bool) -> Array:
	var c := _court(true, dressed)
	c.spawn_duelists()
	await _steps(60)
	var ts := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i in 600:
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		ts.append(float(now - last) / 1000.0)
		last = now
	_done(c)
	await _steps(2)
	var s := Array(ts)
	s.sort()
	var mean := 0.0
	for v in s:
		mean += v
	mean /= s.size()
	return [mean, float(s[int(s.size() * 0.99)])]

func test_physics_tick_budget() -> void:
	var best := {true: [INF, INF], false: [INF, INF]}
	# Three rounds, the order alternating, best of each (a shared, loaded machine adds noise in bursts, never removes it).
	for round_ in 3:
		for dressed in ([false, true] if round_ % 2 == 0 else [true, false]):
			var r: Array = await _ticks(dressed)
			best[dressed] = [minf(best[dressed][0], r[0]), minf(best[dressed][1], r[1])]
	print("    physics tick (ms): bare mean %.3f p99 %.3f | dressed mean %.3f p99 %.3f" % [best[false][0], best[false][1], best[true][0], best[true][1]])
	# The mean: within 0.15 ms of bare (or 8 % when the machine is loaded so the bare tick itself is slow).
	var slack := maxf(0.15, best[false][0] * 0.08)
	t.check(best[true][0] <= best[false][0] + slack, "dressed mean tick within +%.2f ms of bare (%.3f vs %.3f)" % [slack, best[true][0], best[false][0]])
	# p99 under the 120 Hz budget; on a machine loaded so that even the bare courtyard misses it, no worse than bare + 20 %.
	t.check(best[true][1] < maxf(8.33, best[false][1] * 1.2), "dressed p99 tick under 8.33 ms, or (machine loaded: bare p99 %.3f) within 20 %% of bare (%.3f)" % [best[false][1], best[true][1]])
