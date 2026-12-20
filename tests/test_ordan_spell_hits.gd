extends Node
## (Phase 3, task P3-1) The hit path from a spell to a wizard (scripts/spells/spell_hits.gd, hit_queue.gd, matter.gd):
## a HitEvent becomes Wrecksmith's blow (kind map, per-school hardness and keenness, area blast keys, "nosever"); each
## element's side lands on the body through the real systems (Fire spots eaten in by Fire.tick that Matter now runs,
## VoxelPart.frozen_until + frost + Fighter.slow, Matter's wet/heat/charge and its douse); "nosever" turns what would sever
## into a broken bone; HitQueue lands at most one blow per wizard per physics step, merges blows on one part, nearest first,
## the same order every run (the harm each does differs by hundredths between two scenes built one after another in one
## process: the standing bodies' poses are not bit-equal across scenes; the order is). (Hits here are HitEvents built by hand: the spells that make them come in task P3-2, and those
## tests cast by drawing.)

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _done(c: Node) -> void:
	c.queue_free()
	Physique.forced = ""


func _ev(kind: String, school: String, at: Vector3, v: Vector3, kg: float) -> HitEvent:
	var ev := HitEvent.new()
	ev.kind = kind
	ev.school = school
	ev.point = at
	ev.velocity = v
	ev.mass_kg = kg
	var el: Dictionary = Grammar.element(school)
	ev.heat = float(el.heat)
	ev.wet = float(el.wet)
	ev.charge_e = float(el.charge)
	return ev


## A point on the outside of `p`, on the side toward `from`.
func _face(p: VoxelPart, from: Vector3) -> Vector3:
	var d := from - p.global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)
	return p.global_position + d * (maxf(p.half_ext.x, p.half_ext.z) + 0.01)


func test_a_hit_event_is_a_wrecksmith_blow() -> void:
	var want := {"stab": "point", "cut": "edge", "blunt": "blunt", "push": "blunt", "burn": "blunt"}
	for k in want:
		var h := SpellHits.hit_dict(_ev(k, "earth", Vector3.ZERO, Vector3(10, 0, 0), 1.0), null)
		t.eq(h.type, want[k], "%s is a %s blow" % [k, want[k]])
	var ice := SpellHits.hit_dict(_ev("stab", "ice", Vector3.ZERO, Vector3(20, 0, 0), 0.8), null)
	t.check(is_equal_approx(float(ice.impulse), 16.0) and is_equal_approx(float(ice.hardness), 0.9) and is_equal_approx(float(ice.sharpness), 0.9), "an ice shard: 0.8 kg x 20 m/s = 16 N s, hard 0.9, keen 0.9 (%s)" % [ice])
	var fire := SpellHits.hit_dict(_ev("burn", "fire", Vector3.ZERO, Vector3(22, 0, 0), 0.5), null)
	t.check(is_equal_approx(float(fire.hardness), 0.3) and float(fire.sharpness) == 0.0 and not fire.has("nosever"), "fire is soft and blunt (%s)" % [fire])
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	for s: Dictionary in d.schools:
		if s.mvp:
			t.check((s.element as Dictionary).has("hardness") and is_equal_approx(SpellHits.hardness_of(s.id), float(s.element.hardness)), "%s's hardness is its element's in schools.json" % s.id)
	var trap := _ev("blunt", "earth", Vector3.ZERO, Vector3(0, 9, 0), 2.0)
	trap.can_sever = false
	t.check(SpellHits.hit_dict(trap, null).get("nosever", false), "a HitEvent that may not sever carries nosever")
	var area := _ev("blunt", "fire", Vector3(1, 1, 1), Vector3.ZERO, 2.0)
	area.velocity = Vector3(0, 0, 12)
	area.radius_m = 1.6
	var ah := SpellHits.hit_dict(area, null, 10.0, Vector3(1, 1, 1.5))
	t.check(ah.has("blast") and is_equal_approx(float(ah.blast_power), 24.0) and is_equal_approx(float(ah.blast_radius), 1.6) and float(ah.impulse) == 10.0, "an area hit carries Wrecksmith's blast keys (%s)" % [ah])
	t.eq(SpellLayers.LAYER_SPELL, 64, "spell fields on layer 64")


func test_each_element_lands_on_the_body_through_the_real_systems() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var b: Wizard = c.wizards[1]
	var f := b.f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var m := c.matter
	t.check(m != null and Matter.current == m and c.hits != null and HitQueue.current == c.hits, "the courtyard has its Matter and HitQueue")
	# Fire: a burning hit on the trunk sets a fire spot there, and Matter's Fire.tick eats the robe and the flesh under it.
	var tor := f.torso
	var alive0 := tor.alive_count
	var fire := _ev("burn", "fire", _face(tor, src), Vector3(1, 0, 0), 0.0)   # (no blow: the element alone)
	var r := SpellHits.apply(fire, f, tor)
	# (Clothes, docs/tech/clothes.md 2.7: the robe catches first; the flesh under it burns once the cloth there is gone.)
	t.check((r.side as Array).has("burn") and (tor.spots.any(func(s): return s.kind == "fire" and s.t > 0.0) or ClothLayer.burning(f)), "fire: the robe or the trunk burns (%s)" % [r.side])
	t.check(m.read(tor).heat > 0.0, "and the trunk is hot in Matter (%.2f)" % m.read(tor).heat)
	var wait := 0
	while not tor.spots.any(func(s): return s.kind == "fire" and s.t > 0.0) and wait < 480:
		await _steps(10)
		wait += 10
	var ft0 := m.fire_ticks
	await _steps(240)
	t.check(m.fire_ticks - ft0 >= 200, "Matter runs Fire.tick every step while it burns (%d)" % (m.fire_ticks - ft0))
	t.check(tor.alive_count < alive0, "Fire.tick ate into him (%d voxels gone)" % (alive0 - tor.alive_count))
	# Water: a soaking hit on the burning trunk puts it out (Matter's douse) and leaves it wet.
	var water := _ev("blunt", "water", _face(tor, src), Vector3(1, 0, 0), 0.0)
	r = SpellHits.apply(water, f, tor)
	t.check((r.side as Array).has("wet") and m.read(tor).wet >= Tuning.f("matter.douse_wet"), "water: the trunk is wet (%.2f)" % m.read(tor).wet)
	t.check(not tor.spots.any(func(s): return s.kind == "fire"), "and its fire is out")
	# Ice: a cold hit on the forearm stiffens it, bites it with frost and slows him.
	var fo: VoxelPart = f.arm.L.fore
	var ice := _ev("stab", "ice", _face(fo, src), Vector3(1, 0, 0), 0.0)
	r = SpellHits.apply(ice, f, fo)
	t.check((r.side as Array).has("cold") and fo.frozen_until > VoxelPart.clock() + 1.0, "ice: the forearm is stiff (%.2f s)" % (fo.frozen_until - VoxelPart.clock()))
	t.check(fo.spots.any(func(s): return s.kind == "frost"), "with frostbite at the contact")
	t.check(f.slow_timer > 0.0 and is_equal_approx(f.slow_factor, Tuning.f("matter.chill_slow")), "and he is slowed (%.2f x for %.1f s)" % [f.slow_factor, f.slow_timer])
	t.check(m.read(fo).cold > 0.0, "cold in Matter")
	# Heat and charge are carried in Matter (lightning is not MVP: charge only stays).
	var zap := _ev("blunt", "lightning", _face(f.head, src), Vector3(1, 0, 0), 0.0)
	r = SpellHits.apply(zap, f, f.head)
	t.check((r.side as Array).has("charge") and m.read(f.head).charge > 0.0 and (r.side as Array).has("heat"), "lightning: charge (%.2f) and heat on the head (%s)" % [m.read(f.head).charge, r.side])
	# Matter relaxes at 30 Hz: heat and wet go down.
	var w0: float = m.read(tor).wet
	await _steps(120)
	t.check(m.read(tor).wet < w0, "wet dries (%.3f -> %.3f)" % [w0, m.read(tor).wet])
	_done(c)


func test_nosever_turns_a_sever_into_a_broken_bone() -> void:
	var counts := []
	for k in 2:
		# (The same wizard in a fresh courtyard each time: A, the spell that may sever; B, the trap that may not.)
		seed(41)
		# As in runner.gd, keep the old scenario until the viewport detaches.
		var previous_world := get_tree().root.world_3d
		get_tree().root.world_3d = World3D.new()
		previous_world = null
		var c := Courtyard.open(self, true)
		await _steps(60)
		var w: Wizard = c.wizards[0]
		var f := w.f
		var fo: VoxelPart = f.arm.L.fore
		var n := 0
		var held := 0
		var most: int = 16 if k == 0 else int(counts[0].blows)
		while not fo.severed and n < most:
			fo.hp = 1000.0
			var side := (fo.global_position - f.torso.global_position)
			side.y = 0.0
			side = side.normalized().rotated(Vector3.UP, float(n) * 2.4)
			var p := fo.global_position + side * (maxf(fo.half_ext.x, fo.half_ext.z) + 0.02)
			var ev := HitEvent.new()
			ev.kind = "blunt"
			ev.school = "earth"
			ev.point = p
			ev.velocity = -side * 30.0
			ev.mass_kg = 1.0
			ev.radius_m = 1.0
			ev.can_sever = k == 0
			var res := SpellHits.apply(ev, f, fo, 30.0, p)
			if res.has("sever_held"):
				held += 1
			n += 1
			await _steps(3)
		await _steps(60)
		counts.append({"severed": fo.severed, "blows": n, "held": held, "fracture": fo.fracture, "alive": fo.alive_count})
		_done(c)
		await _steps(2)
	print("     may sever: %s\n     nosever:   %s" % [counts[0], counts[1]])
	t.check(counts[0].severed, "a few blasts take a forearm off (%d)" % counts[0].blows)
	t.check(not counts[1].severed and counts[1].alive > 0, "the same blows, marked nosever, do not take it off (%d blows)" % counts[1].blows)
	# (Held either in the blow (break_loose: "sever_held") or after it: a nosever blast leaves no "torn_ok", so the torn-off
	# rule of Fighter._check_joints does not take the limb off a moment later.)
	t.check(counts[1].fracture >= 1, "what would have come off stays on, its bone broken (fracture %d, held in the blow %d)" % [counts[1].fracture, counts[1].held])


func test_the_hit_queue_lands_one_blow_per_wizard_per_step_nearest_first() -> void:
	var orders := []
	for run in 2:
		seed(31)
		# As in runner.gd, keep the old scenario until the viewport detaches.
		var previous_world := get_tree().root.world_3d
		get_tree().root.world_3d = World3D.new()
		previous_world = null
		var c := Courtyard.open(self, true)
		await _steps(60)
		var q := c.hits
		var a: Wizard = c.wizards[0]
		var b: Wizard = c.wizards[1]
		var per_step := {}
		var order := []
		q.landed.connect(func(ev: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void:
			var key := Engine.get_physics_frames()
			per_step[key] = int(per_step.get(key, 0)) + 1
			order.append("%s:%s" % ["A" if f == a.f else "B", part.part_name]))
		# A burst at each wizard's chest: every part in reach is queued.
		var n := 0
		for w: Wizard in [b, a]:
			var ev := _ev("blunt", "air", w.f.torso.global_position + Vector3(0.6, 0.2, 0), Vector3(-8, 0, 0), 1.5)
			ev.radius_m = 1.6
			n += q.push_area(ev, w.f)
		# Two blows on one part are one.
		var size0 := q.size()
		var one := _ev("blunt", "earth", _face(b.f.head, a.f.torso.global_position), Vector3(-5, 0, 0), 1.0)
		q.push(one, b.f, b.f.head, 3.0)
		q.push(one, b.f, b.f.head, 4.0)
		var merged := q.size() - size0
		print("     queued %d area blows on two wizards, then %d entry for two blows on one head" % [n, merged])
		await _steps(30)
		t.check(n >= 8, "a burst reaches many parts of each (%d)" % n)
		t.check(merged <= 1, "blows on one part wait as one")
		var most := 0
		for k in per_step:
			most = maxi(most, int(per_step[k]))
		t.check(most <= 2, "no step lands more than one blow on each of the two (most %d in a step)" % most)
		t.check(order.size() == q.landed_n and q.size() == 0 and order.size() >= n, "every blow landed in the end (%d)" % order.size())
		t.check(order.size() > 0 and order[0].begins_with("B"), "the wizard struck first is served first")
		orders.append(order)
		_done(c)
		await _steps(2)
	if orders[0] != orders[1]:
		print("     run 1 %s\n     run 2 %s" % orders)
	t.check(orders[0] == orders[1], "the same order, run after run")


## (Integration fix round 1, runes x knockback) A rune's blow carries its own push (Knockback.own_push): it never merges with
## another spell's blow on the same part, or the other spell's push was lost under the rune's event (on_hit skips an own-push
## event), or the rune's push rode on the other's merged J and the rune pushed twice. Two ordinary blows on one part still wait
## as one.
func test_a_runes_own_push_blow_never_merges_with_another_spells() -> void:
	var previous_world := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	previous_world = null
	var c := Courtyard.open(self, true)
	await _steps(60)
	var q := c.hits
	var a: Wizard = c.wizards[0]
	var b: Wizard = c.wizards[1]
	var at := _face(b.f.torso, a.f.torso.global_position)
	var bolt := _ev("blunt", "earth", at, Vector3(-6, 0, 0), 1.0)
	var bolt2 := _ev("blunt", "fire", at, Vector3(-6, 0, 0), 0.5)
	var rune := _ev("blunt", "earth", at, Vector3(0, 6, 0), 1.0)
	rune.can_sever = false
	Knockback.own_push[rune.get_instance_id()] = true
	var n0 := q.size()
	q.push(bolt, b.f, b.f.torso, 3.0)
	q.push(bolt2, b.f, b.f.torso, 2.0)
	var spells := q.size() - n0
	q.push(rune, b.f, b.f.torso, 4.0)
	var with_rune := q.size() - n0
	t.check(spells == 1, "two spells' blows on one part wait as one (%d)" % spells)
	t.check(with_rune == 2, "a rune's own-push blow on the same part waits apart from them (%d entries)" % with_rune)
	await _steps(10)
	t.check(q.size() == 0, "both landed")
	Knockback.own_push.erase(rune.get_instance_id())
	_done(c)
	await _steps(2)
