extends Node
## (Phase 3, task P3-1) Cover that topples: a column struck hard goes over WHOLE on its stump (FallingShaft), lands, breaks
## into 2-4 long pieces that stay where they fell as solid cover, headless (Breakable.solid_rubble), the same every run; a
## wizard behind it is shielded from a ray and from the camera's ball; a wizard it falls on takes one capped blow through
## HitQueue; a low wall comes apart into pieces that stay, headless. (docs/DESIGN.md "החלטות על פיזיקה והרס",
## "כל מחסה נשבר בשתי פגיעות חזקות".)

var t

const FALL := Vector3(1, 0, 0)      # columns[0] stands at (-3, 0, -3.5): it falls toward +x, clear of the fountain


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _done(c: Courtyard) -> void:
	c.queue_free()
	Physique.forced = ""


## Two strong hits (cover.strong_hit_J) at 1.5 m on columns[0]; then the falling shaft, followed until it breaks, and its
## pieces until they are still. Returns {shaft facts, bands}.
func _fell(c: Courtyard, wait_after := 360) -> Dictionary:
	var col: Breakable = c.columns[0]
	var at := col.global_position + Vector3(0, 1.5, 0) - FALL * 0.3
	var J := Tuning.f("cover.strong_hit_J")
	col.struck(at, J, FALL)
	var chipped := Breakable.pieces.duplicate()   # (the first blow knocks a few pieces off, as it always did)
	var t0 := Time.get_ticks_usec()
	col.struck(at, J, FALL)
	var strike_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var shaft: FallingShaft = null
	for ch in c.get_children():
		if ch is FallingShaft:
			shaft = ch
	var out := {"strike_ms": strike_ms, "broken": col.broken, "shaft": shaft != null, "max_tilt": 0.0, "bands": [], "land_t": -1.0, "crushed": {}, "stump": false, "kg": 0.0}
	if shaft == null:
		return out
	out.kg = shaft.mass
	out.stump = shaft.stump != null and is_instance_valid(shaft.stump)
	out.stump_node = shaft.stump
	var one_body := true
	var steps := 0
	while is_instance_valid(shaft) and not shaft.split and steps < 900:
		await _steps(1)
		steps += 1
		if is_instance_valid(shaft):
			out.max_tilt = maxf(float(out.max_tilt), shaft.tilt_deg)
			# (One body while it falls: no piece of the column is loose until it lands.)
			for p in Breakable.pieces:
				if is_instance_valid(p) and p != shaft.stump and not chipped.has(p) and p.get_parent() == c:
					one_body = false
	out.one_body = one_body
	if is_instance_valid(shaft):
		out.land_t = shaft.land_t
		out.land_J = shaft.land_J
		out.crushed = shaft.crushed.duplicate()
	await _steps(2)
	out.bands = shaft.bands.duplicate() if is_instance_valid(shaft) else []
	if out.bands.is_empty():
		# (The shaft is gone at the end of the step it split in: its pieces were handed over by `landed`.)
		for p in Breakable.pieces:
			if is_instance_valid(p) and p.get_parent() == c and p != out.stump_node and not chipped.has(p):
				out.bands.append(p)
	await _steps(wait_after)
	return out


## Where the fallen pieces lie: their combined extent from their shapes' AABBs in world space.
func _extent(bands: Array) -> AABB:
	var box := AABB()
	var first := true
	for p: RigidBody3D in bands:
		if not is_instance_valid(p):
			continue
		for ch in p.get_children():
			if ch is MeshInstance3D:
				var ab: AABB = (ch as MeshInstance3D).global_transform * (ch as MeshInstance3D).mesh.get_aabb()
				box = ab if first else box.merge(ab)
				first = false
	return box


func test_a_strong_hit_topples_a_column_whole_and_it_lies_as_cover() -> void:
	var c := Courtyard.open(self, true)
	await _steps(2)
	t.check(Breakable.quiet, "headless (nothing drawn)")
	t.check(Breakable._shapes.has("ac_column:0") and Breakable._shapes.has("ac_low_wall:0"), "the pieces' shapes were made at build, headless (Breakable.warm)")
	t.check(c.columns.all(func(b): return b.topples and b.solid_rubble) and c.low_walls.all(func(b): return not b.topples and b.solid_rubble), "columns topple; low walls do not; all leave solid rubble")
	var r := await _fell(c, 960)
	print("     strike (assemble + topple) %.1f ms; shaft %.0f kg; max tilt %.1f deg; landed at %.2f s (knock %.0f N s); %d pieces" % [r.strike_ms, r.kg, r.max_tilt, r.land_t, float(r.get("land_J", 0.0)), r.bands.size()])
	t.check(r.broken and r.shaft, "the second strong hit brings it down as a falling shaft")
	t.check(r.strike_ms < 60.0, "warm: the fall costs no shape making in the step (%.1f ms)" % r.strike_ms)
	t.check(r.stump, "a stump stays standing")
	t.check(r.one_body, "it falls as one body (no piece loose before it lands)")
	t.check(r.max_tilt > 70.0, "it tips over past 70 deg (%.1f)" % r.max_tilt)
	t.check(r.land_t > 0.4 and r.land_t < Tuning.f("cover.topple_max_s"), "it lands (%.2f s after the blow)" % r.land_t)
	var n: int = r.bands.size()
	var lim: Array = Tuning.arr("cover.topple_bands")
	t.check(n >= int(lim[0]) and n <= int(lim[1]), "it breaks into 2-4 long pieces (%d)" % n)
	var alive: Array = r.bands.filter(func(p): return is_instance_valid(p))
	t.eq(alive.size(), n, "they stay")
	var moving := alive.filter(func(p): return not (p as RigidBody3D).freeze)
	t.check(moving.is_empty(), "still, and fixed where they lie (%d still moving)" % moving.size())
	var box := _extent(alive)
	var horiz := Vector2(box.size.x, box.size.z).length()
	print("     fallen extent %.2f x %.2f x %.2f m (top %.2f m)" % [box.size.x, box.size.y, box.size.z, box.end.y])
	t.check(maxf(box.size.x, box.size.z) >= 2.5 and box.size.y < 1.3, "they lie along the floor, a long fallen column (%.2f m long, %.2f m high)" % [maxf(box.size.x, box.size.z), box.size.y])
	t.check(box.end.y > 0.35, "high enough to hide behind (%.2f m)" % box.end.y)
	# A wizard behind it, low: a ray from the far side at his shins stops on the stone, not on him.
	var mid := box.get_center()
	var behind := Vector3(mid.x, 0.0, mid.z - 1.0)
	var w := Wizard.spawn(c, behind, behind + Vector3(0, 0, -5), Color(0.3, 0.3, 0.4), 2, "earth", "Wizard C", "adept")
	await _steps(90)
	var shin: VoxelPart = w.f.by_name.get("shinL")
	var aim := shin.global_position
	var from := Vector3(aim.x, aim.y, mid.z + 2.2)
	var q := PhysicsRayQueryParameters3D.create(from, aim + (aim - from).normalized() * 0.5, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE)
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	t.check(not hit.is_empty() and hit.collider is RigidBody3D and alive.has(hit.collider), "a ray at the shins of a wizard behind it stops on the fallen column (%s)" % [hit.get("collider")])
	# And the camera's ball (MagisterCam.clear_k) stops short of it.
	var k := c.magister.clear_k(Vector3(mid.x, 0.4, mid.z + 3.0), Vector3(mid.x, 0.4, mid.z - 3.0))
	t.check(k < 0.6, "the camera's ball stops on it (k %.2f)" % k)
	# Control: the same ray with the fallen pieces taken out of it reaches the wizard (it was aimed at him).
	var q2 := PhysicsRayQueryParameters3D.create(from, aim + (aim - from).normalized() * 0.5, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE, alive.map(func(p): return (p as CollisionObject3D).get_rid()))
	var hit2: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q2)
	t.check(not hit2.is_empty() and hit2.collider is VoxelPart and (hit2.collider as VoxelPart).fighter == w.f, "control: without the fallen pieces the same ray reaches him (%s)" % [hit2.get("collider")])
	w.queue_free()
	_done(c)


func test_a_wizard_it_falls_on_takes_one_capped_blow() -> void:
	var c := Courtyard.open(self, true)
	await _steps(2)
	var col: Breakable = c.columns[0]
	var at := col.global_position + FALL * 2.4
	var w := Wizard.spawn(c, at, at + Vector3(0, 0, 5), Color(0.3, 0.3, 0.4), 2, "earth", "Wizard C", "adept")
	await _steps(90)
	var landed := []
	c.hits.landed.connect(func(ev: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void:
		if f == w.f:
			landed.append([part.part_name, ev.momentum(), res.get("dmg", 0.0)])
			t.eq(ev.part, String(part.part_name), "the shaft keeps the host limb")
			t.check(ev.point.is_finite() and ev.point.distance_to(part.global_position) < part.half_ext.length() + 0.35, "shaft contact remains beside the struck limb"))
	var r := await _fell(c, 120)
	print("     crushed %s, blows landed %s" % [r.crushed, landed])
	t.check(r.crushed.has(w.f.get_instance_id()), "the falling shaft struck the wizard under it")
	var J := float(r.crushed.get(w.f.get_instance_id(), 0.0))
	t.check(J > 0.0 and J <= Tuning.f("cover.topple_hit_J_max") + 0.001, "one blow, held to cover.topple_hit_J_max (%.1f N s)" % J)
	t.eq(landed.size(), 1, "it landed once, through HitQueue")
	_done(c)


## (Verifier P3-1: the cap was never reached, the shaft met the wizard as a post of infinite mass and its speed was read
## after the solver had stopped it.) The top of the shaft on a wizard 3.3 m out strikes harder than the cap: the blow is
## held to it, lands once, he is put on the ground and pushed, and he lives.
func test_the_top_of_a_column_strikes_hard_held_to_the_cap() -> void:
	var c := Courtyard.open(self, true)
	await _steps(2)
	var col: Breakable = c.columns[0]
	var at := col.global_position + FALL * 3.3
	var w := Wizard.spawn(c, at, at + Vector3(0, 0, 5), Color(0.3, 0.3, 0.4), 2, "earth", "Wizard C", "adept")
	await _steps(90)
	var head0: Vector3 = w.f.head.global_position
	var low := head0.y
	var went_down := false
	var landed := []
	c.hits.landed.connect(func(ev: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void: if f == w.f: landed.append(part.part_name))
	var hit_at := col.global_position + Vector3(0, 1.5, 0) - FALL * 0.3
	col.struck(hit_at, Tuning.f("cover.strong_hit_J"), FALL)
	col.struck(hit_at, Tuning.f("cover.strong_hit_J"), FALL)
	var shaft: FallingShaft = null
	for ch in c.get_children():
		if ch is FallingShaft:
			shaft = ch
	t.check(shaft != null, "it goes over")
	var raw := 0.0
	var J := 0.0
	for s in 480:
		await _steps(1)
		low = minf(low, w.f.head.global_position.y)
		went_down = went_down or w.f.state == "down"
		if is_instance_valid(shaft):
			raw = float(shaft.crush_raw.get(w.f.get_instance_id(), raw))
			J = float(shaft.crushed.get(w.f.get_instance_id(), J))
	var cap := Tuning.f("cover.topple_hit_J_max")
	print("     top of the shaft at 3.3 m: %.1f N s before the cap, %.1f landed on %s; head down to %.2f m (from %.2f); put down %s; blood %.0f" % [raw, J, landed, low, head0.y, went_down, w.f.blood])
	t.check(raw > cap, "the top strikes harder than the cap (%.1f > %.1f N s)" % [raw, cap])
	t.check(absf(J - cap) < 0.001, "the blow is held to the cap (%.1f)" % J)
	t.eq(landed.size(), 1, "one blow, through HitQueue")
	t.check(went_down, "it puts him on the ground")
	t.check(low < head0.y - 0.4, "it bends him down under it (head %.2f -> %.2f m)" % [head0.y, low])
	t.check(w.f.alive, "he lives")
	_done(c)


func test_the_fall_is_the_same_every_run() -> void:
	var runs := []
	for k in 2:
		seed(77)
		# As in runner.gd, keep the old scenario until the viewport detaches.
		var previous_world := get_tree().root.world_3d
		get_tree().root.world_3d = World3D.new()
		previous_world = null
		var c := Courtyard.open(self, true)
		await _steps(2)
		var r := await _fell(c, 240)
		var pts := []
		for p in r.bands:
			if is_instance_valid(p):
				var g: Vector3 = (p as Node3D).global_position
				pts.append("%.3f,%.3f,%.3f" % [g.x, g.y, g.z])
		runs.append({"n": r.bands.size(), "land": snappedf(float(r.land_t), 0.0001), "pts": pts})
		_done(c)
		await _steps(2)
	print("     run 1 %s\n     run 2 %s" % [runs[0], runs[1]])
	t.check(runs[0].n > 0 and runs[0] == runs[1], "the same pieces, landing time and resting places twice")


func test_a_low_wall_leaves_solid_pieces_headless() -> void:
	var c := Courtyard.open(self, true)
	await _steps(2)
	var wall: Breakable = c.low_walls[0]
	var wall_model := wall.model
	var wall_kind := wall.kind
	var before := Breakable.pieces.size()
	var J := Tuning.f("cover.strong_hit_J")
	var at := wall.global_position + Vector3(0, 0.6, 0)
	wall.struck(at, J, Vector3(1, 0, 0))
	wall.struck(at, J, Vector3(1, 0, 0))
	t.check(wall.broken, "two strong hits break it")
	await _steps(600)
	var mine: Array = Breakable.pieces.slice(before).filter(func(p): return is_instance_valid(p))
	var low := mine.filter(func(p): return (p as Node3D).global_position.y < 1.2 and (p as Node3D).global_position.distance_to(at) < 4.0)
	print("     low wall: %d pieces, %d lying near where it stood" % [mine.size(), low.size()])
	# (A few big pieces, and the heart of the breach gone to rubble that is only drawn: Smash._rain. What stays solid, and so
	# still stops a spell, is most of the wall.)
	var whole := 0.0
	for l: float in Breakable.template(wall_model).litres:
		whole += l * float(Breakable.KINDS[wall_kind].density)
	var solid := 0.0
	for p: RigidBody3D in mine:
		solid += p.mass
	print("     low wall: %.0f of %.0f kg still solid" % [solid, whole])
	t.check(mine.size() >= 5 and mine.size() <= Tuning.i("smash.bodies_max") + 3, "it comes apart into a few big pieces, headless (%d)" % mine.size())
	t.check(solid >= whole * 0.6, "and most of it is still solid stone (%.0f of %.0f kg)" % [solid, whole])
	t.check(low.size() >= mine.size() * 0.75 and mine.all(func(p): return (p as RigidBody3D).freeze), "they lie where it stood, still and fixed (%d of %d)" % [low.size(), mine.size()])
	_done(c)


func test_its_capital_rolls_off_and_lies_still_the_last() -> void:
	var c := Courtyard.open(self, true)
	await _steps(2)
	var r: Dictionary = await _fell(c, 0)
	var bands: Array = r.bands
	t.check(bands.size() >= 3 and bands.size() <= int(Tuning.arr("cover.topple_bands")[1]), "pieces, the capital one of them (%d)" % bands.size())
	var still := bands.map(func(_p): return 0)
	var from := bands.map(func(p): return (p as Node3D).global_position)
	for s in 720:
		await _steps(1)
		for i in bands.size():
			var p: RigidBody3D = bands[i]
			if is_instance_valid(p) and not p.freeze and p.linear_velocity.length() > 0.25:
				still[i] = s
	var head: RigidBody3D = bands[-1]
	var gone: Vector3 = (head.global_position - from[-1]).slide(Vector3.UP)
	t.check(gone.length() > 0.8, "it rolled %.2f m (%s)" % [gone.length(), gone])
	t.check(absf(gone.dot(FALL)) < gone.length() * 0.9, "off to a side, not only on along the fall")
	t.check(still.slice(0, -1).all(func(s): return s <= still[-1]), "the last of it to lie still (steps %s)" % [still])
	t.check(head.freeze and head.global_position.y < 0.6 and head.global_position.y > 0.0, "and it lies on the floor (%.2f m)" % head.global_position.y)
	_done(c)
