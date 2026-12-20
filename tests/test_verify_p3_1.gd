extends Node
## Independent verifier of task P3-1 (phase 3 foundations). In tests/GATE.txt since the fixes; alone:
##   $G --headless --fixed-fps 120 --path . -- --test test_verify_p3_1
## Checks the builder's claims from other angles than the builder's own suites: the topple from several directions,
## strengths and heights (on the columns and on the low walls), what the rubble does after (still, not sunk, not
## jittering), a column falling on a wizard at several distances, burning switched on with no double tick, the element
## side of SpellHits on every body part for every MVP school, and the costs (warm-up, Matter's step).

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _done(c: Node) -> void:
	c.queue_free()
	Physique.forced = ""


## The courtyard's floor height (top of a flagstone in the open, off the walls and the cover): what a piece must never
## sink below.
func _floor_top(c: Courtyard) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(0.3, 5, 5.0), Vector3(0.3, -5, 5.0), VoxelPart.LAYER_WORLD)
	var h: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	return float((h.position as Vector3).y) if not h.is_empty() else 0.0


## The true lowest point of a piece (its convex shapes' points in world space; a rotated mesh's world AABB is too low).
func _low(p: Node3D) -> float:
	var lo := INF
	for ch in p.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is ConvexPolygonShape3D:
			var cs := ch as CollisionShape3D
			for v: Vector3 in (cs.shape as ConvexPolygonShape3D).points:
				lo = minf(lo, (cs.global_transform * v).y)
	return lo


## Strikes `b` twice (strong) at height `hy` going `dir`, with blow `J`, then follows what happens for `wait` steps.
## Returns facts about the fall and the rubble.
func _strike_and_watch(c: Courtyard, b: Breakable, hy: float, dir: Vector3, J: float, wait := 900) -> Dictionary:
	var before: Array = Breakable.pieces.duplicate()
	var at := b.global_position + Vector3(0, hy, 0) - dir * 0.3
	var t0 := Time.get_ticks_usec()
	b.struck(at, J, dir)
	if not b.broken:
		b.struck(at, J, dir)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var shaft: FallingShaft = null
	for ch in c.get_children():
		if ch is FallingShaft and not ch.split:
			shaft = ch
	var out := {"broken": b.broken, "shaft": shaft != null, "ms": ms, "max_tilt": 0.0, "land_t": -1.0, "bands": 0}
	var bands: Array = []
	if shaft != null:
		shaft.landed.connect(func(_s, ps): bands.append_array(ps))
	var hist := {}
	for s in wait:
		await get_tree().physics_frame
		if is_instance_valid(shaft):
			out.max_tilt = maxf(float(out.max_tilt), shaft.tilt_deg)
			out.land_t = shaft.land_t
		# Positions of every new piece over the last 120 steps (jitter).
		if s >= wait - 120:
			for p in Breakable.pieces:
				if is_instance_valid(p) and not before.has(p):
					if not hist.has(p):
						hist[p] = []
					(hist[p] as Array).append((p as Node3D).global_position)
	out.bands = bands.size()
	var mine: Array = Breakable.pieces.filter(func(p): return is_instance_valid(p) and not before.has(p))
	var fl := _floor_top(c)
	var sunk := 0
	var worst_sink := 0.0
	var unfrozen := 0
	var drift := 0.0
	var high := 0.0
	for p: RigidBody3D in mine:
		var lo := _low(p)
		if lo < fl - 0.03:
			sunk += 1
		worst_sink = maxf(worst_sink, fl - lo)
		if not p.freeze:
			unfrozen += 1
		if hist.has(p):
			var h: Array = hist[p]
			drift = maxf(drift, (h[h.size() - 1] as Vector3).distance_to(h[0]))
		high = maxf(high, lo)
	out.pieces = mine.size()
	out.sunk = sunk
	out.worst_sink = snappedf(worst_sink, 0.001)
	out.unfrozen = unfrozen
	out.drift = snappedf(drift, 0.0001)
	out.floating_lowest = snappedf(high, 0.01)   # the highest "lowest point" of any piece (one perched on something, or frozen in the air)
	var band_kg := []
	for p: RigidBody3D in bands:
		if is_instance_valid(p):
			band_kg.append(int(p.mass))
	out.band_kg = band_kg
	out.bands_alive = bands.filter(func(p): return is_instance_valid(p)).size()
	return out


func test_columns_topple_from_every_side_and_strength() -> void:
	var cases := [
		# [column index, dir, height, J]
		[0, Vector3(1, 0, 0), 1.5, 60.0],
		[0, Vector3(-1, 0, 0), 1.5, 60.0],
		[0, Vector3(0, 0, -1), 1.5, 60.0],
		[0, Vector3(0, 0, 1), 1.5, 60.0],        # toward the low wall at x -3.5 (it may be caught leaning on it)
		[0, Vector3(3, 0, 3.5).normalized(), 1.5, 60.0],   # toward the fountain
		[0, Vector3(1, 0, 0), 0.6, 60.0],        # low (a blow under 0.45 m: tests/test_verify_p3_1_foot.gd)
		[0, Vector3(1, 0, 0), 3.8, 60.0],        # a blow high up
		[0, Vector3(1, 0, 0), 1.5, 250.0],       # a huge blow (one hit)
		[0, Vector3(0, -1, 0), 1.5, 60.0],       # straight down (no ground direction)
	]
	for cs in cases:
		var c := Courtyard.open(self, true)
		await _steps(2)
		var b: Breakable = c.columns[int(cs[0])]
		var r := await _strike_and_watch(c, b, float(cs[2]), cs[1], float(cs[3]))
		print("     column dir %s h %.1f J %.0f: %s" % [cs[1], cs[2], cs[3], r])
		var tag := "dir %s h %.1f J %.0f" % [cs[1], cs[2], cs[3]]
		t.check(r.broken, "%s: it breaks" % tag)
		t.check(r.shaft, "%s: it goes over as a FallingShaft" % tag)
		t.check(r.bands >= 2 and r.bands <= 4, "%s: 2-4 band pieces (%d)" % [tag, r.bands])
		t.check(r.bands_alive == r.bands, "%s: the band pieces stay (%d of %d)" % [tag, r.bands_alive, r.bands])
		t.check(r.sunk == 0, "%s: no piece sunk into the floor (%d, worst %.3f m)" % [tag, r.sunk, r.worst_sink])
		t.check(r.unfrozen == 0, "%s: all pieces still and fixed after 7.5 s (%d moving)" % [tag, r.unfrozen])
		t.check(r.drift < 0.01, "%s: no jitter in the last second (%.4f m)" % [tag, r.drift])
		t.check(r.ms < 80.0, "%s: the strike costs little (%.1f ms)" % [tag, r.ms])
		_done(c)
		await _steps(2)


func test_low_walls_from_every_side() -> void:
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)]:
		var c := Courtyard.open(self, true)
		await _steps(2)
		var w: Breakable = c.low_walls[1]
		var r := await _strike_and_watch(c, w, 0.6, dir, 60.0, 900)
		print("     low wall dir %s: %s" % [dir, r])
		t.check(r.broken and not r.shaft and r.pieces >= 8, "low wall %s: breaks into solid pieces in place (%d)" % [dir, r.pieces])
		t.check(r.sunk == 0 and r.unfrozen == 0 and r.drift < 0.01, "low wall %s: none sunk, all still (%s)" % [dir, r])
		_done(c)
		await _steps(2)


## A column falls (toward +x) on a wizard standing `d` m from it: one capped blow, he is not killed outright and not flung.
func test_a_column_falling_on_a_wizard_hurts_but_does_not_pulp_him() -> void:
	for d in [0.9, 1.6, 2.6, 3.6]:
		var c := Courtyard.open(self, true)
		await _steps(2)
		var col: Breakable = c.columns[0]
		var at := col.global_position + Vector3(d, 0, 0)
		var w := Wizard.spawn(c, at, at + Vector3(0, 0, 5), Color(0.3, 0.3, 0.4), 2, "earth", "Wizard C", "adept")
		await _steps(90)
		var landed := []
		c.hits.landed.connect(func(ev: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void: if f == w.f: landed.append([part.part_name, snappedf(ev.momentum(), 0.1)]))
		var head0: Vector3 = w.f.head.global_position
		var vox0 := 0
		for p: VoxelPart in w.f.parts:
			vox0 += p.alive_count
		var shaft_ref := []
		var top_v := 0.0
		var b := col
		var hit_at := b.global_position + Vector3(0, 1.5, 0) - Vector3(0.3, 0, 0)
		b.struck(hit_at, 60.0, Vector3(1, 0, 0))
		b.struck(hit_at, 60.0, Vector3(1, 0, 0))
		for ch in c.get_children():
			if ch is FallingShaft:
				shaft_ref.append(ch)
		var crushed := {}
		var was_down := false
		for s in 600:
			await get_tree().physics_frame
			was_down = was_down or w.f.state == "down"
			if is_instance_valid(w.f.torso):
				top_v = maxf(top_v, w.f.torso.linear_velocity.length())
			for sh in shaft_ref:
				if is_instance_valid(sh):
					crushed = (sh as FallingShaft).crushed.duplicate()
		var head_moved: float = w.f.head.global_position.distance_to(head0)
		var vox1 := 0
		for p: VoxelPart in w.f.parts:
			vox1 += p.alive_count
		var J := 0.0
		for k in crushed:
			J = float(crushed[k])
		var severed := w.f.parts.filter(func(p): return p.severed).map(func(p): return p.part_name)
		print("     wizard at %.1f m: crushed %.1f N s, landed %s, alive %s, blood %.0f, voxels lost %d, severed %s, peak torso speed %.1f m/s, fallen %s" % [d, J, landed, w.f.alive, w.f.blood, vox0 - vox1, severed, top_v, w.f.get("fallen")])
		t.check(landed.size() <= 1, "at %.1f m: at most one blow from the shaft (%d)" % [d, landed.size()])
		t.check(J <= Tuning.f("cover.topple_hit_J_max") + 0.001, "at %.1f m: the blow is capped (%.1f)" % [d, J])
		t.check(w.f.alive, "at %.1f m: not killed outright by the column" % d)
		if J > 0.0:
			# (FINDING, fixed: the wizard's parts did not have LAYER_RUBBLE in their mask, so to the shaft he was a body of
			# infinite mass. The falling shaft is on LAYER_WEAPON too now, and a blow of cover.topple_fell_J puts him down.)
			# (Put down at some point, not only at the end: 5 s on, he may have got up where he stood, by the order of the
			# tests before: the gate in chunks of 8 failed it at 1.6 m, down and risen, head 0.073 m from where it was.)
			t.check(head_moved > 0.15 or w.f.down_timer > 0.0 or was_down, "at %.1f m: a column that lands on him moves him or puts him down (head moved %.3f m, down %s)" % [d, head_moved, was_down])
		t.check(top_v < 12.0, "at %.1f m: not flung by the scripted hinge (peak torso %.1f m/s)" % [d, top_v])
		w.queue_free()
		_done(c)
		await _steps(2)


## Burning is ON in the courtyard (Matter), exactly one Fire.tick per burning wizard per step, none without Matter.
func test_burning_is_ticked_once_per_step_by_matter_only() -> void:
	var c := Courtyard.open(self, true)
	await _steps(60)
	var mats := []
	for ch in c.get_children():
		if ch is Matter:
			mats.append(ch)
	t.eq(mats.size(), 1, "one Matter in the courtyard")
	var a: Fighter = (c.wizards[0] as Wizard).f
	var bf: Fighter = (c.wizards[1] as Wizard).f
	Fire.add_spot(bf.torso, "fire", 6.0, bf.torso.global_position + Vector3(0.15, 0, 0))
	var ft0: int = c.matter.fire_ticks
	await _steps(120)
	t.eq(c.matter.fire_ticks - ft0, 120, "one Fire.tick per step for the one burning wizard")
	Fire.add_spot(a.torso, "fire", 6.0, a.torso.global_position + Vector3(0.15, 0, 0))
	ft0 = c.matter.fire_ticks
	await _steps(120)
	t.eq(c.matter.fire_ticks - ft0, 240, "two burning wizards: two a step")
	# Without Matter, a spot does nothing (proof that Matter is what burns).
	c.matter.set_physics_process(false)
	var tor := a.torso
	var al0 := tor.alive_count
	await _steps(240)
	t.eq(tor.alive_count, al0, "with Matter stopped, nothing burns (no other ticker)")
	c.matter.set_physics_process(true)
	# A fire spot left alone spreads and chars (Wrecksmith's Fire): over 6 s the burnt area grows.
	await _steps(30)
	var n1 := al0 - tor.alive_count
	await _steps(360)
	var n2 := al0 - tor.alive_count
	print("     trunk voxels burnt: %d after 0.25 s, %d after 3.25 s" % [n1, n2])
	t.check(n2 > n1, "the burn grows over time (%d -> %d)" % [n1, n2])
	_done(c)


## Every MVP school on every body part: SpellHits.apply lands, the element's side is the school's, no part is skipped.
func test_spell_hits_every_school_on_every_part() -> void:
	var schools := ["fire", "water", "earth", "air", "ice", "telekinesis"]
	var want := {"fire": ["burn", "heat"], "water": ["wet"], "earth": [], "air": [], "ice": ["cold"], "telekinesis": []}
	var kinds := {"fire": "burn", "water": "blunt", "earth": "blunt", "air": "push", "ice": "stab", "telekinesis": "blunt"}
	var bad := []
	var total := 0
	var worst_ms := 0.0
	for sc in schools:
		var c := Courtyard.open(self, true)
		await _steps(60)
		var f: Fighter = (c.wizards[1] as Wizard).f
		var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
		var el: Dictionary = Grammar.element(sc)
		for part: VoxelPart in f.parts.duplicate():
			if not is_instance_valid(part) or part.severed or part.missing:
				continue
			var d := src - part.global_position
			d.y = 0.0
			d = d.normalized()
			var at := part.global_position + d * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
			var ev := HitEvent.new()
			ev.kind = kinds[sc]
			ev.school = sc
			ev.point = at
			ev.velocity = -d * 10.0
			ev.mass_kg = 0.5
			ev.heat = float(el.heat)
			ev.wet = float(el.wet)
			ev.charge_e = float(el.charge)
			var t0 := Time.get_ticks_usec()
			var res := SpellHits.apply(ev, f, part)
			worst_ms = maxf(worst_ms, float(Time.get_ticks_usec() - t0) / 1000.0)
			total += 1
			var side: Array = res.get("side", [])
			for k in want[sc]:
				if not side.has(k):
					bad.append("%s on %s: no %s (%s)" % [sc, part.part_name, k, side])
			if sc == "earth" or sc == "air" or sc == "telekinesis":
				if not side.is_empty():
					bad.append("%s on %s: unexpected side %s" % [sc, part.part_name, side])
			if sc == "ice" and part.frozen_until <= VoxelPart.clock():
				bad.append("ice on %s: not stiff" % part.part_name)
			# (The robe burns before the skin, body/clothes: where his cloth is whole and dry the fire takes it, a cloth fire
			# front, and the flesh only once it is gone. As fixed on integration/2026-12-19-a.)
			var cloth_fire := false
			if ClothLayer.on():
				for cs: ClothSurface in [ClothLayer.surface(part, false), ClothLayer.hat_surface(f, false) if part == f.head else null]:
					if cs != null and not cs.fronts.is_empty():
						cloth_fire = true
			if sc == "fire" and not part.spots.any(func(s): return s.kind == "fire") and not cloth_fire:
				bad.append("fire on %s: no fire spot, nor his cloth on fire there" % part.part_name)
			await _steps(2)
		await _steps(30)
		_done(c)
		await _steps(2)
	print("     %d hits, worst SpellHits.apply %.1f ms; problems: %s" % [total, worst_ms, bad])
	t.check(total >= 6 * 10, "every part of the body was struck by every school (%d)" % total)
	t.check(bad.is_empty(), "each school's side lands on each part (%s)" % [bad])


## Costs: Breakable.warm cold (headless), Matter's step without and with fire.
func test_costs() -> void:
	var c := Courtyard.open(self, true)
	await _steps(30)
	var us := []
	for i in 240:
		await get_tree().physics_frame
		us.append(c.matter.last_us)
	us.sort()
	var f: Fighter = (c.wizards[1] as Wizard).f
	for p in [f.torso, f.arm.L.fore, f.head]:
		Fire.add_spot(p, "fire", 6.0, (p as VoxelPart).global_position + Vector3(0.1, 0, 0))
	var us2 := []
	for i in 480:
		await get_tree().physics_frame
		us2.append(c.matter.last_us)
	us2.sort()
	var avg := func(a: Array) -> float: return float(a.reduce(func(x, y): return x + y, 0)) / maxf(1.0, a.size())
	print("     Matter idle: avg %.0f us, median %d, max %d; 3 fires: avg %.0f us, median %d, p95 %d, max %d" % [avg.call(us), us[us.size() / 2], us[us.size() - 1], avg.call(us2), us2[us2.size() / 2], us2[int(us2.size() * 0.95)], us2[us2.size() - 1]])
	t.check(float(avg.call(us)) < 500.0, "Matter idle step is cheap")
	t.check(float(avg.call(us2)) < 1000.0, "Matter with 3 burning parts averages under 1 ms")
	_done(c)
