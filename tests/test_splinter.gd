extends "res://tests/pair_kit.gd"
## Sound then Ice, drawn: the front pushes and crusts, one beat later the crust bursts; fire in between saves the second half.
const SI := ["three_arcs", "triangle"]


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			n += p.alive_count
	return n


func _crusted(m: DuelMatch) -> Node:
	var c := await cast_pair(m, SI, "bolt", m.wizard(1).f.torso.global_position)
	if not t.check(c != null, "drawn arcs then triangle is Splinter"):
		return null
	t.check(await until(2 * HZ, func(): return c.told.has("crusted") or c.told.has("ward")), "the front reaches him: %s" % [c.told.keys()])
	return c


func test_the_crust_bursts_a_beat_after_the_front() -> void:
	var m := await lab_match(SI)
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await _crusted(m)
	if c != null and c.told.has("crusted"):
		await Kit.steps(self, 8)
		var between := _voxels(f)
		t.check(not c.told.has("splintered"), "there is a beat between")
		t.check(c.crust.size() > 10, "the lane is frosted: %d plates" % c.crust.size())
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("splintered")), "then it bursts")
		await Kit.steps(self, 12)
		t.check(_voxels(f) < between, "and the splinters take voxels: %d to %d" % [between, _voxels(f)])
		t.check(float(c._spent.get(f.get_instance_id(), 0.0)) <= c.budget + 0.01, "inside one budget")
	await Kit.close(self, m)


func test_fire_between_the_beats_saves_him() -> void:
	var m := await lab_match(SI)
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await _crusted(m)
	if c != null and c.told.has("crusted"):
		var told: Dictionary = c.told
		var actor_id := int(c.cast_id)
		pairs_of(m).touch("fire", "", f.torso.global_position)
		await Kit.steps(self, HZ)
		t.check(not m.court.solid.lodged_on(f).any(func(p): return p.cast == actor_id), "no buried ice after the melt")
		t.check(told.has("melted") and not told.has("splintered"), "a melted crust does not burst: %s" % [told.keys()])
	await Kit.close(self, m)


func test_a_ward_stops_the_front_and_air_scatters_it() -> void:
	var m := await lab_match(SI)
	await lane(m, 7.0)
	m.inputs[1].press(1 - m.inputs[1].wand_hand())
	await Kit.steps(self, 20)
	var c := await _crusted(m)
	t.check(c != null and c.told.has("ward") and not c.told.has("crusted"), "a facing Ward keeps the crust off him")
	await Kit.steps(self, HZ)
	t.check(m.court.solid.lodged_on(m.wizard(1).f).is_empty(), "the blocked front cannot leave any pins")
	await Kit.close(self, m)
	m = await lab_match(SI)
	await lane(m, 9.0)
	var d := await cast_pair(m, SI, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(d != null and d.fronts.size() == 1, "a front is rolling"):
		await Kit.steps(self, 10)
		var w: Dictionary = d.fronts[0]
		pairs_of(m).touch("air", "", (w.at as Vector3) + (w.dir as Vector3) * float(w.r))
		t.check(d.told.has("scattered") and d.fronts.is_empty(), "air breaks it up")
	await Kit.close(self, m)


func test_every_designed_form_is_drawn_and_crusts() -> void:
	for form: String in Pairs.forms_of(SI):
		var m := await lab_match(SI)
		await lane(m, 3.0 if form in ["burst", "nova"] else 6.0)
		var f := m.wizard(1).f
		var foot := f.torso.global_position
		foot.y = 0.0
		var c := await cast_pair(m, SI, form, f.torso.global_position if form in ["bolt", "beam", "burst"] else foot, 0.16 if form == "imbue" else 0.23)
		if t.check(c != null and c.spec.form == form, "%s is a live cast" % form):
			var told: Dictionary = c.told
			if form == "imbue":
				m.wizard(1).f.teleport(m.wizard(0).f.torso.global_position * Vector3(1, 0, 1) + Vector3(1.5, 0, 0), true)
				var h := HitEvent.new()
				h.school = "earth"
				h.kind = "blunt"
				h.caster_id = 1
				h.point = m.wizard(0).f.torso.global_position
				h.velocity = Vector3.LEFT * 8.0
				h.mass_kg = 1.0
				m.court.hits.push(h, m.wizard(0).f, m.wizard(0).f.torso, 8.0)
			t.check(await until(4 * HZ, func(): return told.has("crusted")), "%s crusts him: %s" % [form, told.keys()])
		await Kit.close(self, m)


func test_a_shard_never_fills_the_players_eye() -> void:
	var eye := Camera3D.new()
	add_child(eye)
	var ice := preload("res://scripts/duel/pairs/crystal.gd")
	var out := ice.clear_eye([VoxelShape.cube(Vector3(0, 0, 0.4), 0.2, Color.WHITE, 0.0), VoxelShape.cube(Vector3(0, 0, 1.0), 0.2, Color.WHITE, 0.0), VoxelShape.cube(Vector3(0, 0, 3.0), 0.2, Color.WHITE, 0.0)], eye)
	t.check(out[0][1] <= 0.0 and out[1][1] > 0.0 and out[1][1] < 0.2 and is_equal_approx(out[2][1], 0.2), "gone at arm's length, smaller near, whole beyond: %s" % [out.map(func(c): return c[1])])
	eye.queue_free()


func _pins_from(m: DuelMatch, c: Node, f: Fighter) -> Array:
	return m.court.solid.lodged_on(f).filter(func(p: SolidPieces.Piece):
		return p.cast == c.cast_id and p.caster == c.source and p.mat == "ice_shard")


func test_paid_burst_leaves_spent_teeth_on_the_actual_rival() -> void:
	var m := await lab_match(SI)
	await lane(m, 3.0)
	var f := m.wizard(1).f
	var source := m.wizard(0).f
	var accepted := {}
	var logged := []
	var watch := func(h: HitEvent, target: Fighter, p: VoxelPart, res: Dictionary):
		if h.get_meta(&"pair", "") != "sound+ice" or h.school != "ice" or h.caster_id != source.slot:
			return
		logged.append(target)
		if res.get("injured_part", 0) == p.get_instance_id() and not res.get("blocked", false) and not res.get("clot", false) and not res.get("cloth_only", false) and target == f:
			accepted[p.get_instance_id()] = p
	m.court.hits.landed.connect(watch)
	var c := await cast_pair(m, SI, "burst", f.torso.global_position)
	if t.check(c != null and c.spec.subject == "sound" and c.spec.payload == "ice" and c.spec.form == "burst" and c.ev.mana_before > c.ev.mana_after, "drawn and paid Sound then Ice Burst"):
		var notes: Dictionary = c.told
		t.check(await until(HZ, func(): return notes.has("crusted")), "the sound front arrived")
		t.check(_pins_from(m, c, f).is_empty() and logged.is_empty(), "the warning beat carries no ice stab")
		if t.check(await until(HZ, func(): return not _pins_from(m, c, f).is_empty()), "a real ice stab left matter on the opponent"):
			await Kit.steps(self, 6)
			var lodged := _pins_from(m, c, f)
			t.check(lodged.size() > 0 and lodged.size() <= accepted.size() and accepted.size() <= 3, "one payment per actual limb")
			t.check(_pins_from(m, c, source).is_empty() and logged.all(func(who): return who == f), "no echo onto the caster")
			var count := logged.size()
			var unique := {}
			for piece: SolidPieces.Piece in lodged:
				var id := piece.part.get_instance_id()
				t.check(accepted.get(id) == piece.part and not unique.has(id), "the receipt and attached part agree")
				unique[id] = true
				t.check(piece.hits > 0 and piece.depth > 0.0 and not piece.cubes.is_empty(), "spent matter with a visible sunk tip")
			if not lodged.is_empty():
				var spike: SolidPieces.Piece = lodged[0]
				var before := m.court.solid.world_xform(spike)
				f.teleport(f.torso.global_position.slide(UP) + Vector3.BACK * 0.53, true)
				await Kit.steps(self, 3)
				var after := m.court.solid.world_xform(spike)
				t.check(spike.state == SolidPieces.LODGED and after.origin.distance_to(before.origin) > 0.2, "ice follows the moving recipient")
				t.check(after.is_equal_approx(spike.part.global_transform * spike.local), "the same attachment in limb space")
			t.check(count == logged.size() and count <= 3 and float(c._spent.get(f.get_instance_id(), 0.0)) <= c.budget + 0.01, "no new blow and no extra budget")
	m.court.hits.landed.disconnect(watch)
	await Kit.close(self, m)


## Let the second wizard finish a real rescue between enqueue and settlement.
## Only HitQueue is held. Both casts still run through the two live pens.
func test_frost_cocoon_catches_a_queued_splinter_before_it_lodges() -> void:
	var wrap := ["triangle", "heart"]
	var m := await lab_match(wrap, {"foe": "still", "pairs_both_seats": true})
	await lane(m, 7.0)
	var f := m.wizard(0).f
	var rival := m.wizard(1).f
	var queue := m.court.hits
	var c := await rival_casts(m, SI)
	if not t.check(is_instance_valid(c) and c.source == rival and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
			and c.spec.subject == "sound" and c.spec.payload == "ice" and c.spec.form == "bolt", "the rival paid for Splinter"):
		await Kit.close(self, m)
		return
	var marks: Dictionary = c.told
	var cast_id := int(c.cast_id)
	if not t.check(await until(2 * HZ, func(): return marks.get("crusted") == f and queue.size() == 0),
			"the sound front settled before the teeth"):
		await Kit.close(self, m)
		return
	queue.set_physics_process(false)
	if t.check(await until(HZ, func(): return marks.get("splintered") == f and queue.size() > 0),
			"the ice stabs are waiting on the unprotected wizard"):
		var row: Dictionary = queue._q.front()
		var hit: HitEvent = row.ev
		var limb: VoxelPart = row.part
		t.check(row.f == f and row.cast == cast_id and hit.school == "ice" and hit.caster_id == rival.slot
				and hit.has_meta(&"shard_claimed") and row.has("on_strike") and not f.has_meta(&"frost_cocoon"), "this tooth carries a pending receipt")
		if f.state != "stand":
			await until(2 * HZ, func(): return f.state == "stand")
		var coat := await cast_pair(m, wrap, "imbue", f.torso.global_position, 0.16)
		if t.check(is_instance_valid(coat) and coat.source == f and coat.ev.stroke != null and coat.ev.mana_before > coat.ev.mana_after
				and coat.spec.subject == "ice" and coat.spec.payload == "life" and coat.spec.form == "imbue"
				and f.has_meta(&"frost_cocoon"), "the wearer paid for a shell before the hit landed"):
			var before := limb.alive_count
			var lodged := int(m.court.solid.stats.lodge)
			var count := queue.landed_n
			queue.drain()
			t.eq(queue.landed_n, count + 1, "one tooth processed before the next step")
			t.check(f.get_instance_id() in hit.get_meta(&"frost_caught", []) and coat.told.get("caught") == 1
					and coat.told.has("cracked") and not f.has_meta(&"frost_cocoon"), "the queued tooth consumed the shell")
			t.check(not queue._q.has(row) and limb.alive_count == before and m.court.solid.stats.lodge == lodged
					and m.court.solid.lodged_on(f).is_empty(), "the intercepted tooth leaves neither damage nor a pin")
	queue.set_physics_process(true)
	await Kit.close(self, m)
