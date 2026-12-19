extends Node
## The DESTRUCTION TEST ROOM in the physics (docs/tech/destruction.md section 16, the gate tests): the room built
## headless (scripts/ordan/destruction_room.gd), struck through the real path a spell's blow takes (StructureHits.area
## -> the HitQueue's Breakable lane -> Breakable.hit -> the structure), never by deleting nodes. Each test checks what
## the support graph says must come down does, what it says stands stays, and the budgets: wakes and bursts per step,
## moving debris, the pieces' CAP. Then the floor (a crater stops on the bedrock; the gallery's boards break through),
## the academy ward (pieces, blows and wizards stay in), a sleeping room's cost, and the same blows giving the same falls.

var t   # the runner

const STEP_S := 1.0 / 120.0


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _steps(int(ceil(s / STEP_S)))


func _room() -> DestructionRoom:
	# (A suite run before this one in the same process (test_court_breaks, test_lib_breaks) leaves its freed rubble heaps in
	# Breakable.pieces: Debris's heaps are StaticBody3D, not Breakable pieces, and nothing takes them out when their map is
	# freed. Only the live ones are this room's.)
	Breakable.pieces = Breakable.pieces.filter(func(x): return is_instance_valid(x))
	var r := DestructionRoom.open(self, true)
	await _steps(2)
	return r


func _blast(r: DestructionRoom, at: Vector3, P: float, rad: float, dir: Vector3) -> Array:
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.school = "earth"
	ev.spell_name = "test_blow"
	ev.point = at
	ev.velocity = dir
	ev.mass_kg = P
	ev.radius_m = rad
	return StructureHits.area(ev, r.get_viewport().world_3d)


func _pick(r: DestructionRoom, tag: String, box: AABB) -> Array:
	var out := []
	for n in r.ids(tag):
		var b := r.block(n)
		if b != null and box.has_point((b.global_transform * b.local_box).get_center()):
			out.append(n)
	return out


func _face(r: DestructionRoom, n: int, side: Vector3) -> Vector3:
	var b := r.block(n)
	var bx := b.global_transform * b.local_box
	return bx.get_center() + Vector3(side.x * bx.size.x * 0.5, side.y * bx.size.y * 0.5, side.z * bx.size.z * 0.5)


func _down(r: DestructionRoom, tag: String) -> int:
	var k := 0
	for n in r.ids(tag):
		if r.structure.state[n] != Structure.SLEEP:
			k += 1
	return k


## The budgets hold and nothing the graph says is held up hangs in the air with nothing under it.
func _budgets(r: DestructionRoom, what: String) -> void:
	var s := r.structure
	t.check(s.wakes_max <= Tuning.i("structure.wake_per_tick"), "%s: at most structure.wake_per_tick wakes a step (%d)" % [what, s.wakes_max])
	t.check(s.bursts_max <= Tuning.i("structure.burst_per_tick"), "%s: at most structure.burst_per_tick bursts a step (%d)" % [what, s.bursts_max])
	t.check(s.debris.live_peak <= Tuning.i("debris.live_max"), "%s: moving debris within debris.live_max (%d)" % [what, s.debris.live_peak])
	t.check(Breakable.pieces.size() <= Breakable.CAP, "%s: the pieces within Breakable.CAP (%d)" % [what, Breakable.pieces.size()])
	var bad := 0
	for n in s.size():
		if s.state[n] == Structure.SLEEP and s.graph.alive[n] == 1 and s.graph.held[n] == 0:
			bad += 1
	t.eq(bad, 0, "%s: no sleeping block left that the graph says nothing holds" % what)


## The pier under the arch's west springer: its four lowest blocks blown out.
func _breach(r: DestructionRoom) -> void:
	var src := Vector3(1.0, 1.3, 2.6)
	var pier := _pick(r, "wall_L", AABB(Vector3(-3.8, -0.1, -2.3), Vector3(0.6, 1.2, 1.1)))
	t.check(pier.size() >= 2, "the pier's blocks are found (%d)" % pier.size())
	for n in pier:
		if r.block(n) == null:
			continue
		var at := _face(r, n, Vector3(1, 0, 0)) + Vector3(0.12, 0, 0)
		_blast(r, at, 230.0, 0.75, (at - src).normalized())
		await _secs(0.9)


# ------------------------------------------------------------------------------------------------------------- tests

func test_kinds() -> void:
	# (The data checks that need Breakable and ChunkSound: the logic suites run without the game's autoloads.)
	var cfg := ChunkSound.cfg()
	var lb: Dictionary = Tuning.value("masonry.land_break_J")
	for kind in Breakable.KINDS:
		var k: Dictionary = Breakable.KINDS[kind]
		for f in ["hp", "density", "dust", "chip", "snd", "chunk"]:
			t.check(k.has(f), "%s has %s" % [kind, f])
		t.check((k.get("snd", []) as Array).size() == 2, "%s has two sounds" % kind)
		t.check((cfg.get("materials", {}) as Dictionary).has(String(k.get("chunk", ""))), "%s's grain set is in the bank" % kind)
		t.check(ResourceLoader.exists("res://art/audio/sfx/chunk_burst_%s_40_1.wav" % k.get("chunk", "")), "%s's bursts are baked" % kind)
		t.check(lb.has(kind), "masonry.land_break_J has %s" % kind)
	var fam: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/masonry.json")).families
	for name_ in fam:
		for kd in fam[name_].kinds:
			t.check(Breakable.KINDS.has(kd), "%s's kind %s is a Breakable kind" % [name_, kd])


func test_a_sleeping_room_costs_nothing() -> void:
	var r := await _room()
	var s := r.structure
	print("     built %d blocks in %.0f ms" % [s.size(), r.build_ms])
	t.eq(Array(s.graph.floating()), [], "every block held at build")
	var moving := 0
	for b in s.blocks:
		if b is RigidBody3D:
			moving += 1
	t.eq(moving, 0, "every block a static body until it falls")
	var sum := 0
	var peak := 0
	var n := 240
	for i in n:
		await get_tree().physics_frame
		sum += s.last_us
		peak = maxi(peak, s.last_us)
	print("     structure step, intact: mean %.1f us, max %d us" % [float(sum) / n, peak])
	t.check(s.settled(), "nothing creaks, nothing waits")
	t.eq(s.counts().sleep, s.size(), "every block asleep")
	t.eq(Breakable.pieces.size(), 0, "no pieces")
	t.check(float(sum) / n < 300.0, "the structure's own step stays under 0.3 ms a tick asleep (%.1f us)" % (float(sum) / n))


func test_a_breached_pier_brings_down_the_arch() -> void:
	var r := await _room()
	var s := r.structure
	await _breach(r)
	await _secs(7.0)
	var arch := r.ids("wall_L_arch")
	var down := _down(r, "wall_L_arch")
	print("     wall_L down %d of %d; arch %d of %d; falls %d, wakes max %d, bursts max %d, live peak %d, pieces %d" % [_down(r, "wall_L"), r.ids("wall_L").size(), down, arch.size(), s.falls_total, s.wakes_max, s.bursts_max, s.debris.live_peak, Breakable.pieces.size()])
	t.eq(down, arch.size(), "the arch's ring comes down whole when its springer's pier goes")
	t.check(_down(r, "wall_L") >= 6, "the pier above the breach comes down with it (%d)" % _down(r, "wall_L"))
	t.eq(_down(r, "north_wall") + _down(r, "south_wall") + _down(r, "C1") + _down(r, "C2"), 0, "what does not rest on it stands")
	_budgets(r, "breach")
	var ord := []
	for e: Array in s.events:
		if String(e[1]) == "creak" and arch.has(int(e[2])):
			ord.append(int(e[0]))
	t.check(not ord.is_empty() and ord.max() - ord.min() <= 1, "the ring goes as one (it creaks within a step)")


func test_a_knocked_column_drops_its_lintel() -> void:
	var r := await _room()
	var c1: Array = r.ids("C1")
	var drum2: int = c1[2]
	var strong := Tuning.f("cover.strong_hit_J")
	var src := Vector3(1.2, 1.4, 4.2)
	for k in 2:
		if r.block(drum2) == null:
			break
		var at := _face(r, drum2, Vector3(0, 0, 1)) + Vector3(0.05 - 0.1 * k, 0.05 * k, 0.02)
		_blast(r, at, strong, 0.3, (at - src).normalized())
		await _secs(0.45)
	await _secs(6.0)
	print("     C1 %d of %d down; lintel %d; frieze %d of %d; C2 %d" % [_down(r, "C1"), c1.size(), _down(r, "lintel"), _down(r, "frieze"), r.ids("frieze").size(), _down(r, "C2")])
	t.check(_down(r, "C1") >= 2, "the column goes over from the struck drum up")
	t.eq(_down(r, "lintel"), 1, "the lintel loses an end and falls")
	t.check(_down(r, "frieze") >= 1, "the frieze on it follows")
	_budgets(r, "column")


func test_the_balustrade_the_statue_and_the_fountain() -> void:
	var r := await _room()
	var src := Vector3(1.2, 1.4, 4.2)
	var bal: Array = r.ids("balusters")
	for j in 3:
		var at := _face(r, int(bal[j]), Vector3(-1, 0, 0)) + Vector3(-0.04, 0, 0)
		_blast(r, at, 60.0, 0.22, (at - src).normalized())
		await _secs(0.22)
	var die: Array = r.ids("plinth_die")
	var at2 := _face(r, int(die[0]), Vector3(1, 0, 0)) + Vector3(0.05, 0, 0)
	_blast(r, at2, 130.0, 0.5, (at2 - Vector3(-2.0, 1.2, 4.6)).normalized())
	await _secs(1.0)
	_blast(r, Vector3(1.25, 0.35, 3.35), 110.0, 0.45, (Vector3(1.25, 0.35, 3.35) - Vector3(1.0, 1.0, 5.0)).normalized())
	await _secs(6.0)
	print("     balusters %d, rails %d, statue %d, plinth cap %d, basin %d; spilled %s" % [_down(r, "balusters"), _down(r, "rails"), _down(r, "statue"), _down(r, "plinth_cap"), _down(r, "fountain_basin"), r.spilled])
	t.check(_down(r, "balusters") >= 3, "the struck balusters snap")
	t.check(_down(r, "rails") >= 1, "the rail they held falls")
	t.check(_down(r, "statue") >= 1 and _down(r, "plinth_cap") == 1, "the statue goes over with its plinth's cap")
	t.check(_down(r, "fountain_basin") >= 1, "the basin cracks")
	t.check(r.spilled, "the water spills")
	t.eq(_down(r, "stair_steps") + _down(r, "stair_fill"), 0, "the stair itself stands")
	_budgets(r, "props")


func test_a_crater_stops_on_the_bedrock_and_the_gallery_breaks_through() -> void:
	var r := await _room()
	var strong := Tuning.f("cover.strong_hit_J")
	var crater := Vector3(-2.2, 0.05, 2.0)
	_blast(r, crater, strong * 4.0, 1.6, Vector3(-0.3, -1.0, -0.4).normalized())
	await _secs(1.4)
	var gal := Vector3(-5.0, 3.05, -3.3)
	_blast(r, gal, 140.0, 1.2, (gal - Vector3(-1.5, 3.6, 0.8)).normalized())
	await _secs(5.0)
	var tiles := _down(r, "floor")
	var boards := _down(r, "gallery_boards")
	print("     floor tiles down %d; gallery boards %d, joists %d; bench %d" % [tiles, boards, _down(r, "gallery_joists"), _down(r, "bench")])
	t.check(tiles >= 3, "the blast takes a crater of tiles")
	# Down through the crater's middle: the bedrock (or rubble lying on it), never a hole.
	var space := r.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(crater + Vector3(0, 3.0, 0), crater + Vector3(0, -4.0, 0), VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	var hit := space.intersect_ray(q)
	t.check(not hit.is_empty(), "something under the crater")
	if not hit.is_empty():
		t.check(float(hit.position.y) >= r.bedrock.top_y - 0.02, "the crater stops at the bedrock (%.2f, bedrock top %.2f)" % [float(hit.position.y), r.bedrock.top_y])
	var under := 0
	for p in Breakable.pieces:
		if is_instance_valid(p) and (p as Node3D).global_position.y < r.bedrock.top_y - 0.3:
			under += 1
	t.eq(under, 0, "no piece below the bedrock")
	t.check(boards >= 2, "the gallery's boards break through (%d)" % boards)
	# The boards are a through-layer: where they were, a ray goes down past the gallery's floor.
	var hole := false
	for n in r.ids("gallery_boards"):
		if r.structure.state[n] == Structure.SLEEP:
			continue
		var p0: Vector3 = (r.structure._base.get(n, Transform3D()) as Transform3D).origin
		if p0 == Vector3.ZERO:
			continue
		var q2 := PhysicsRayQueryParameters3D.create(p0 + Vector3(0, 1.0, 0), p0 + Vector3(0, -0.6, 0), VoxelPart.LAYER_WORLD)
		if space.intersect_ray(q2).is_empty():
			hole = true
			break
	t.check(hole, "the gallery's floor is open where its boards were")
	_budgets(r, "floor")


func test_the_ward_holds_pieces_blows_and_wizards() -> void:
	var r := await _room()
	var w := r.ward
	var space := r.get_viewport().world_3d.direct_space_state
	# A heavy stone thrown hard at the east ward.
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	p.mass = 40.0
	p.continuous_cd = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.35, 0.3, 0.3)
	cs.shape = bs
	p.add_child(cs)
	r.add_child(p)
	p.global_position = Vector3(w.x1 - 3.0, 4.6, -1.2)
	p.linear_velocity = Vector3(16.0, 1.2, 0.4)
	Debris.count(p)
	var touches0 := w.touches
	await _secs(2.5)
	t.check(is_instance_valid(p) and w.inside(p.global_position), "the thrown stone stays inside the ward (%s)" % [p.global_position if is_instance_valid(p) else "gone"])
	t.check(w.touches > touches0, "the stone's touch shows on the ward (%d)" % (w.touches - touches0))
	# A blow from outside the ward reaches nothing inside it.
	var out := Vector3(w.x1 + 0.6, 1.3, 0.0)
	var got := _blast(r, out, 300.0, 2.5, Vector3(-1, 0, 0))
	t.eq(got.size(), 0, "a blow outside the ward reaches no block inside it")
	# A blow inside it, near the ward, shows on it.
	var t1 := w.touches
	_blast(r, Vector3(w.x1 - 0.5, 4.9, 0.4), 160.0, 0.9, Vector3(1, 0, 0))
	await _secs(0.2)
	t.check(w.touches > t1, "a blow against the ward shows on it")
	# A spell's flight: a ray on the spell's world layer from in to out stops on the ward.
	var rq := PhysicsRayQueryParameters3D.create(Vector3(w.x1 - 1.0, 5.0, 0.0), Vector3(w.x1 + 2.0, 5.0, 0.0), VoxelPart.LAYER_WORLD)
	var hit := space.intersect_ray(rq)
	t.check(not hit.is_empty() and hit.collider == w, "a missile flying out meets the ward")
	# A wizard thrown at it: he stays in.
	# (Wizard C on the east wall's top, between the room and the ward, as in the probe's ward scene.)
	var wz := Wizard.spawn(r, Vector3(8.55, 2.8, -0.4), Vector3(9.3, 2.8, -0.4), Color(0.29, 0.31, 0.39), 2, "earth", "Wizard C", "scholar")
	await _steps(30)
	for b in wz.find_children("*", "RigidBody3D", true, false):
		(b as RigidBody3D).linear_velocity = Vector3(14.0, 2.0, 0.0)
	await _secs(2.5)
	var torso: Node3D = wz.f.torso if wz.f != null else wz
	t.check(w.inside(torso.global_position), "a wizard thrown at the ward stays inside (%s)" % [torso.global_position])


func test_the_same_blows_give_the_same_falls() -> void:
	var runs := []
	for k in 2:
		get_tree().root.world_3d = World3D.new()
		seed(77)
		var r := await _room()
		await _breach(r)
		await _secs(3.0)
		var ev := []
		for e: Array in r.structure.events:
			ev.append("%d:%s:%d:%d" % [e[0], e[1], e[2], e[3]])
		var where := []
		for n in r.ids("wall_L_arch"):
			var b := r.block(n)
			where.append("gone" if b == null else "%.3f,%.3f,%.3f" % [b.global_position.x, b.global_position.y, b.global_position.z])
		runs.append({"events": ev, "n": r.structure.falls_total})
		r.queue_free()
		await _steps(3)
		Breakable.pieces.clear()
	print("     run 1: %d events, %d falls; run 2: %d events, %d falls" % [runs[0].events.size(), runs[0].n, runs[1].events.size(), runs[1].n])
	t.check(runs[0].events.size() > 20, "the breach did something")
	t.eq(runs[0].events, runs[1].events, "the same events in the same steps, in the same order")


func test_everything_at_once_stays_in_budget() -> void:
	# Every blow of the room within two seconds: the chain is spread over steps, the debris kept within its budgets.
	var r := await _room()
	var s := r.structure
	var strong := Tuning.f("cover.strong_hit_J")
	var pier := _pick(r, "wall_L", AABB(Vector3(-3.8, -0.1, -2.3), Vector3(0.6, 1.2, 1.1)))
	var blows := []
	for n in pier:
		blows.append([_face(r, n, Vector3(1, 0, 0)) + Vector3(0.12, 0, 0), 230.0, 0.75])
	var c1: Array = r.ids("C1")
	blows.append([_face(r, int(c1[2]), Vector3(0, 0, 1)), strong, 0.3])
	blows.append([_face(r, int(c1[2]), Vector3(0, 0, 1)), strong, 0.3])
	blows.append([_face(r, int(r.ids("plinth_die")[0]), Vector3(1, 0, 0)), 130.0, 0.5])
	blows.append([Vector3(1.25, 0.35, 3.35), 110.0, 0.45])
	blows.append([Vector3(-2.2, 0.05, 2.0), strong * 4.0, 1.6])
	blows.append([Vector3(-5.0, 3.05, -3.3), 140.0, 1.2])
	blows.append([Vector3(1.4, 1.3, -4.9), 320.0, 1.5])
	var peak_us := 0
	for bl: Array in blows:
		_blast(r, bl[0], float(bl[1]), float(bl[2]), (Vector3(bl[0]) - Vector3(0.5, 1.5, 3.0)).normalized())
		for i in 18:
			await get_tree().physics_frame
			peak_us = maxi(peak_us, s.last_us)
	var live_seen := 0
	for i in int(10.0 / STEP_S):
		await get_tree().physics_frame
		peak_us = maxi(peak_us, s.last_us)
		live_seen = maxi(live_seen, s.debris.live.size())
	var c := s.counts()
	print("     down %d of %d, falls %d; wakes max %d, bursts max %d; live peak %d; pieces %d (CAP %d); heaps %d, merged %d; structure step max %.2f ms" % [c.gone + c.falling, s.size(), s.falls_total, s.wakes_max, s.bursts_max, s.debris.live_peak, Breakable.pieces.size(), Breakable.CAP, s.debris.heaps.size(), s.debris.merged_n, peak_us / 1000.0])
	t.check(s.falls_total >= 40, "a great deal comes down (%d)" % s.falls_total)
	t.check(live_seen <= Tuning.i("debris.live_max"), "moving debris within its budget after the blows (%d)" % live_seen)
	_budgets(r, "everything")
	t.check(s.settled(), "and it all settles within ten seconds")
