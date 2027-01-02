extends "res://tests/party_furniture_kit.gd"
## The social courtyard's tea table and study cabinet (docs/handover/01_FURNITURE.md): real Telekinesis Bolts throw a real
## wizard at them. No test sets a contact, a break or a victim's speed.


func test_places_leave_the_starts_and_the_wall_lanes_open() -> void:
	var m := await _room()
	var all := Breakable.all.filter(func(b): return m.court.is_ancestor_of(b) and b.is_in_group(Furniture.GROUP))
	t.eq(all.map(func(b): return b.model), ["party_tea", "party_tea", "party_study", "party_study", "party_tea", "party_tea", "party_study", "party_study"], "one order on every peer: behind the two, then in the court (PartyHeave)")
	for i in [0, 2, 4, 6]:
		t.check((all[i].position + all[i + 1].position * Vector3(1, -1, 1)).length() < 0.001, "a half turn apart: neither side has the closer table")
		t.check(absf(angle_difference(all[i].rotation.y + PI, all[i + 1].rotation.y)) < 0.001, "and turned with it")
	var space := m.court.get_world_3d().direct_space_state
	for p: Marker3D in m.court.spawns:
		for b: Breakable in all:
			t.check(Vector2(p.position.x - b.position.x, p.position.z - b.position.z).length() > 2.2, "room round a start")
	var a: Vector3 = m.court.spawns[0].position
	var b: Vector3 = m.court.spawns[1].position
	var hits_line := false
	for y: float in [0.6, 1.2, 1.6]:
		for lane: float in [-1.2, 0.0, 1.2]:
			var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, y, lane), b + Vector3(0, y, lane), VoxelPart.LAYER_WORLD)
			for step in 6:
				var r := space.intersect_ray(q)
				if r.is_empty():
					break
				hits_line = hits_line or (r.collider as Node).is_in_group(Furniture.GROUP)
				q.exclude = q.exclude + [r.rid]
	t.check(not hits_line, "no furniture in the duel's own lane")
	for z: float in [0.0, -4.75, 4.75]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(7.0, 1.0, z), Vector3(10.4, 1.0, z), VoxelPart.LAYER_WORLD)
		var r := space.intersect_ray(q)
		t.check(not r.is_empty() and (r.position as Vector3).x > 9.5, "the wall itself can still be hit at z %.2f" % z)
	# Open between its legs, closed at its board.
	var tea: Breakable = all[0]
	var under := PhysicsRayQueryParameters3D.create(tea.to_global(Vector3(0, 0.45, 1.0)), tea.to_global(Vector3(0, 0.45, -1.0)), VoxelPart.LAYER_WORLD)
	t.check(space.intersect_ray(under).is_empty(), "a shot goes through between the legs")
	var board := PhysicsRayQueryParameters3D.create(tea.to_global(Vector3(0, 0.9, 1.0)), tea.to_global(Vector3(0, 0.9, -1.0)), VoxelPart.LAYER_WORLD)
	t.check(space.intersect_ray(board).get("collider") == tea, "the board does not let it through")
	await Kit.close(self, m)


func test_only_party_courts_are_furnished() -> void:
	for o: Dictionary in [{"party": false}, {"party": false, "ranked": true, "dedicated": true}, {"party": false, "mode": "bot", "foe": "dummy"}]:
		var m := Kit.start(self, o)
		await Kit.wait_phase(self, m, "bow", 240)
		t.check(not Breakable.all.any(func(b): return b.is_in_group(Furniture.GROUP)), "none in " + str(o))
		await Kit.close(self, m)
	t.eq(Arenas.RANKED, ["courtyard", "library"], "ranked roster untouched")


## The speed he came with, before the first limb that touched it had slowed him.
static func _came(row: Dictionary) -> float:
	return row.flight_hits[0].speed if not row.flight_hits.is_empty() else 0.0


func test_aimed_throw_goes_through_the_tea_table() -> void:
	var m := await _bare()
	var tea := _find(m, "party_tea")
	var face := tea.global_position.x - 0.44
	var row := await _throw(m, tea, Vector3(5.5, 0, Z), PI / 2.0)
	t.check(row.gripped, "gripped")
	t.eq(row.blows.size(), 1, "one blow a flight")
	if row.blows.size() == 1:
		var p: Vector3 = row.blows[0][0]
		t.check(String(row.paired[0]) != "", "at the solver's own point, on a real limb: " + str(row.paired))
		t.check(p.x > face - 0.03 and absf(p.z - Z) < 0.8 and p.y < 1.4, "on the table itself " + str(p))
	t.check(not is_instance_valid(tea) or tea.broken, "it breaks")
	t.check(row.way > 7.75 - 5.5, "he goes on through where it stood: %.2f" % row.way)
	t.check(row.speed_after > 1.0 and row.speed_after < _came(row) * 0.95, "with a share of his speed: %.2f of %.2f" % [row.speed_after, _came(row)])
	t.eq(row.loose, 14, "every joint is a body of its own")
	t.check(_cue(row, "land pot") > 0.3 and _cue(row, "land cup") > _cue(row, "land pot") + 0.05, "the pot is down first, the cup after it: " + str(row.cues))
	t.check(row.alive and row.stood > 0, "and he gets up")
	await Kit.close(self, m)


## The highest lob comes down on its edge or its top: he never ends up standing on a whole table. From close by a strong one clears it
## altogether (how close, the way he hangs decides): then it is not touched, and he is well past it. Some of these come down on it.
func test_a_lob_comes_down_through_the_table() -> void:
	var through := 0
	for x: float in [5.5, 5.8, 6.1, 5.1]:
		var m := await _room()
		var tea := _find(m, "party_tea")
		var row := await _throw(m, tea, Vector3(x, 0, Z - 0.3), PI / 2.0, Vector3.BACK, 620, 0.6)
		var over: bool = row.flight_hits.is_empty() and not tea.broken and row.way > 3.0
		t.check(over or row.flight_hits.size() == 1 and row.flight_hits[0].broken, "from %.1f: down through it: %s" % [x, row.flight_hits.map(func(h): return [h.normal, h.speed, h.J, h.broken])])
		t.check(row.alive and row.stood > 0, "and he gets up")
		through += int(not over)
		await Kit.close(self, m)
	t.check(through > 0, "one of them comes down on it")


func test_aimed_throw_goes_through_the_cabinet() -> void:
	var m := await _room()
	var study := _find(m, "party_study")
	var row := await _throw(m, study, Vector3(5.5, 0, -Z), PI / 2.0)
	t.check(row.gripped and row.blows.size() == 1 and String(row.paired[0]) != "", "one true contact")
	t.check(not is_instance_valid(study) or study.broken, "it breaks")
	t.check(row.way > 7.49 - 5.5 and row.speed_after > 0.8 and row.speed_after < _came(row) * 0.95, "through it, slower")
	t.eq(row.loose, 24, "books, boards and all")
	var bookcase: Array = row.mess.bodies if is_instance_valid(row.get("mess")) else []
	t.check(_cue(row, "late rail") > 0.03 and _cue(row, "late crown") > _cue(row, "late rail") + 0.04, "the shelf first, then the upper books, the crown last: " + str(row.cues))
	t.check(row.alive and row.stood > 0, "and he gets up")
	t.check(bookcase.size() == 0 or bookcase.any(func(b): return b.joint == "folio"), "the great book among them")
	await Kit.close(self, m)


func test_a_miss_with_the_same_force_and_a_brush_break_nothing() -> void:
	var m := await _room()
	var tea := _find(m, "party_tea")
	var row := await _throw(m, tea, Vector3(5.5, 0, Z - 2.45), PI / 2.0)
	t.check(row.gripped and row.way > 1.9 and row.blows.is_empty() and tea.hp == tea.hp_max and not tea._assembled, "past it, not a scratch")
	await Kit.close(self, m)
	# The same throw sliding along its front: a limb of his may knock on it, he does not go into it.
	m = await _room()
	tea = _find(m, "party_tea")
	row = await _throw(m, tea, Vector3(7.33 - 0.3, 0, Z - 2.0), 0.0, Vector3.FORWARD)
	t.check(row.gripped and row.way > 1.5 and not tea.broken and tea.hp > tea.hp_max * 0.6, "a brush leaves it standing")
	await Kit.close(self, m)


## The further to the side of him the limb that meets it, the less of him is behind it: his flank still breaks the table,
## a trailing heel costs it a cup, and past that he misses. Every contact is the solver's. How far to the side a heel trails
## hangs on how he hung: the edge between a hit and a miss is looked for.
func test_a_clipped_corner_is_not_the_whole_man() -> void:
	var near := await _aside(1.1)
	t.check(near.broken, "straight on, or nearly: it breaks, %.1f N s" % near.J)
	var hit := 1.1
	var miss := 2.1
	for aside: float in [1.35, 1.6, 1.85]:
		if (await _aside(aside)).J <= 0.0:
			miss = aside
			break
		hit = aside
	var last := await _aside(miss + 0.15)
	t.check(last.J == 0.0 and not last.broken, "past it: not touched")
	var clip := {}
	for i in 7:
		var aside := (hit + miss) * 0.5
		var row := await _aside(aside)
		if row.J > 0.0 and not row.broken:
			clip = row
			break
		if row.J > 0.0:
			hit = aside
		else:
			miss = aside
	if t.check(not clip.is_empty(), "between the two a mere clip (looked for down to %.3f m)" % (miss - hit)):
		t.check(clip.J < near.J * 0.6 and clip.cups == 13, "a little of him behind it, and one cup: %.1f N s, %d left" % [clip.J, clip.cups])


func _aside(aside: float) -> Dictionary:
	var m := await _bare()
	var tea := _find(m, "party_tea")
	var row := await _throw(m, tea, Vector3(5.5, 0, Z - aside), PI / 2.0)
	t.check(row.gripped and row.way > 1.0 and row.blows.size() <= 1, "thrown from %.2f m aside, one blow at most" % aside)
	var gone: bool = not is_instance_valid(tea) or tea.broken
	var out := {"J": float(row.blows[0][1]) if row.blows.size() == 1 else 0.0, "broken": gone, "cups": 0 if gone else tea._alive_count()}
	await Kit.close(self, m)
	return out


func test_a_foot_in_the_awning_does_not_save_the_stall() -> void:
	var m := await _room({"arena": "bell_market"})
	var stall := _find(m, "party_stall")
	var f := m.wizard(1).f
	var way := Vector3.RIGHT
	f.teleport(stall.global_position - way * 2.0)
	await Kit.steps(self, 32)
	var touch := {"wall": stall, "J": 6.0, "at": stall.global_position, "incoming": way * 5.0, "normal": -way, "t": 0.0}
	var fly := func(v: Vector3) -> void:
		for p: VoxelPart in f.parts:
			p.linear_velocity = v
	fly.call(way * 5.0)
	var known := {stall.get_instance_id(): touch.duplicate()}
	t.check(Toss.meet_furniture(f, way * 5.0, known, 1.0 / 120.0).is_empty() and Toss.open_touch(known), "he himself is still to come: the piece waits, and is no wall")
	known[stall.get_instance_id()].t = -Tuning.f("party.furniture_wait_s")
	t.check(not Toss.meet_furniture(f, way * 5.0, known, 1.0 / 120.0).is_empty() and not Toss.open_touch(known), "but not for ever")
	for v: Vector3 in [Vector3.ZERO, -way * 5.0]:
		fly.call(v)
		known = {stall.get_instance_id(): touch.duplicate()}
		t.check(not Toss.meet_furniture(f, way * 5.0, known, 1.0 / 120.0).is_empty() and not stall.broken, "a man stopped, or on his way back, has only touched it: %s" % v)
	await Kit.close(self, m)


func test_a_weak_blow_costs_the_table_a_cup() -> void:
	var m := await _room()
	var tea := _find(m, "party_tea")
	tea.struck(tea.to_global(Vector3(0, 0.9, 0.42)), 24.0, Vector3.RIGHT)
	await Kit.steps(self, 4)
	print("   weak: ", tea.hp, " of ", tea.hp_max, " alive ", tea._alive_count(), " off ", range(14).filter(func(i): return not tea._chunks[i].alive).map(func(i): return tea.joint(i)))
	t.check(not tea.broken and tea._alive_count() == 13 and not tea._chunks[tea.joint_index("cup")].alive, "the cup goes, the table stands")
	for c: Dictionary in tea._chunks:
		if is_instance_valid(c.node):
			t.check(c.node.layers == 1 << (Tuning.i("env.scene_layer") - 1), "in the scenery's light as before, no jump in brightness")
	await Kit.steps(self, 120)
	t.check(is_instance_valid(tea) and tea.is_inside_tree(), "still there")
	var study := _find(m, "party_study")
	study.struck(study.to_global(Vector3(0, 0.9, 0.3)), 26.0, Vector3.RIGHT)
	await Kit.steps(self, 4)
	t.check(not study.broken and not study._chunks[study.joint_index("shelf")].alive and not study._chunks[study.joint_index("folio")].alive \
			and study._chunks[study.joint_index("crown")].alive, "the cabinet's shelf lets go, with the book on it")
	await Kit.close(self, m)


func test_ward_immunity_and_a_table_already_gone() -> void:
	var m := await _room()
	var tea := _find(m, "party_tea")
	# His own empty hand's button, his face to where the bolt comes from.
	var guard: CasterInput = m.inputs[1]
	guard.human = false
	m.cams[1].yaw = 0.0
	guard.press(1 - guard.wand_hand())
	await Kit.steps(self, 6)
	var ward := DuelWard.of(m.wizard(1))
	t.check(ward.up, "his Ward is up")
	var row := await _throw(m, tea, Vector3(5.5, 0, Z), PI / 2.0)
	t.check(ward.hp < Tuning.f("defense.ward_durability"), "the Ward took the bolt")
	guard.unpress(1 - guard.wand_hand())
	t.check(not row.gripped and row.blows.is_empty() and tea.hp == tea.hp_max, "a Ward keeps him and the table")
	# In the air already, then nobody may touch him: he meets the board as he would a wall, and it is no blow.
	var f := m.wizard(1).f
	f.untouchable = true
	t.check(Toss.contact(f, Vector3.RIGHT * 6.0, null, 0.1, true).is_empty(), "no blow by an untouchable man")
	f.untouchable = false
	await Kit.steps(self, 200)
	tea.struck(tea.to_global(Vector3(0, 0.9, 0.42)), 80.0, Vector3.RIGHT)
	t.check(tea.broken, "gone")
	await Kit.steps(self, 900)
	var lying := 0
	for n: Node3D in get_tree().get_nodes_in_group(Mess.DEBRIS):
		if n is RigidBody3D and not n.is_queued_for_deletion():
			lying += 1
			t.check(n.global_position.y < 0.9, "nothing of it hangs in the air: %s at %.2f" % [n.name, n.global_position.y])
	for h: Node in Debris.current.heaps:
		lying += int(h.get_meta("heap_n"))
	t.check(lying >= 14 and _mess(m) == null, "the wreck stays where it fell: %d" % lying)
	var study := _find(m, "party_study")
	row = await _throw(m, study, Vector3(5.5, 0, Z), PI / 2.0)
	t.check(row.gripped and row.way > 2.0 and row.flight_hits.is_empty(), "nothing left there to hit: %.2f" % row.way)
	await Kit.close(self, m)


func test_ordinary_spells_break_it_and_its_shots_go_under() -> void:
	var m := await _room()
	for model: String in ["party_tea", "party_study"]:
		var b := _find(m, model)
		var n := 0
		while is_instance_valid(b) and not b.broken and n < 8:
			n += 1
			var to := b.to_global(Vector3(0.0, 0.89 if model == "party_tea" else [0.95, 1.55, 0.4][n % 3], 0.42))
			var shot := SpellPhysics.bolt({"school": "earth", "caster": m.wizard(0).f, "from": to + Vector3(-1.8, 0.0, 0), "to": to, "size": 1, "charge": 1.0, "J": 30.0, "speed": 22.0, "cast": 800100 + n})
			t.check(shot != null, "a stone")
			await Kit.steps(self, 45)
			print("     stone ", n, " hp ", b.hp if is_instance_valid(b) else 0.0)
		print("   ", model, " went in ", n, " stones of 30 N s")
		t.check((not is_instance_valid(b) or b.broken) and n >= 2 and n <= 6, model + " takes a few plain bolts: %d" % n)
	await Kit.close(self, m)


func test_one_true_chain_and_no_loop() -> void:
	var m := await _room()
	var tea := _find(m, "party_tea")
	# A second cabinet close behind it, square across the way its boards fly.
	Furniture.build(m.court, "study", tea.global_position + Vector3(1.15, 0, 0), -PI / 2.0, false)
	var third := Furniture.build(m.court, "tea", tea.global_position + Vector3(0.4, 0, 2.2), -PI / 2.0, false)
	await Kit.steps(self, 3)
	var blows := []
	for b: Breakable in Breakable.all:
		if m.court.is_ancestor_of(b) and b != tea and b.structure == null:
			b.hit.connect(func(p, _at, J, _d): blows.append([p.model, J]))
	tea.struck(tea.to_global(Vector3(0, 0.9, 0.42)), 62.0, Vector3.RIGHT)
	t.check(tea.broken, "table broken by a blow")
	var mess := _mess(m)
	await Kit.steps(self, 240)
	print("   chain ", blows, " by ", mess.cues)
	t.check(blows.size() == 1 and blows[0][0] == "party_study" and blows[0][1] <= Tuning.f("party.furniture_chain_max_J"), "one piece strikes one other thing once")
	t.check(mess.chained != null and not mess.chain, "and that was all it had")
	t.check(third.hp == third.hp_max, "nothing further off")
	await Kit.close(self, m)


func test_the_next_round_is_laid_again() -> void:
	var m := await _room({"between_s": 0.1})
	for model: String in ["party_tea", "party_study"]:
		_find(m, model).struck(_find(m, model).to_global(Vector3(0, 0.9, 0.42)), 62.0, Vector3.RIGHT)
	await Kit.steps(self, 30)
	t.check(get_tree().get_nodes_in_group(Mess.DEBRIS).size() >= 38, "both in pieces")
	Kit.both_hands_off(m.wizard(1).f)
	t.check(await Kit.wait_phase(self, m, "over", 30), "round over with the pieces still flying")
	t.check(await Kit.wait_round(self, m, 2), "next round")
	var all := Breakable.all.filter(func(b): return is_instance_valid(b) and m.court.is_ancestor_of(b) and b.is_in_group(Furniture.GROUP))
	t.check(all.size() == 8 and all.all(func(b): return not b.broken and b.hp == b.hp_max and not b._assembled), "all eight stand whole")
	t.eq(get_tree().get_nodes_in_group(Mess.DEBRIS).filter(func(n): return not n.is_queued_for_deletion()).size(), 0, "and nothing of the last round's lies about")
	await Kit.close(self, m)


func test_a_guest_sees_the_same_scene_and_strikes_nothing() -> void:
	var wire := World.new()
	var m := await _room()
	wire.bind(m, true)
	var print_ := Arenas.layout(m.court)
	var tea := _find(m, "party_tea")
	tea.struck(tea.to_global(Vector3(0, 0.9, 0.42)), 62.0, Vector3.RIGHT)
	var sent := wire.drain()
	t.check(sent.size() == 1 and sent[0][0] == "hit" and sent[0][5] == 0.0, "one ordinary blow on the wire: " + str(sent))
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "party": true, "replica": true, "local_slot": 1, "round_s": 60.0, "final_test_at_s": 58.0})
	await Kit.steps(self, 4)   # (the dressing joins the court at the end of its first frame)
	Pose.new().freeze(m, 1)
	wire.bind(m, false)
	t.eq(Arenas.layout(m.court), print_, "the guest built the same room")
	var twin := _find(m, "party_tea")
	var study := Furniture.build(m.court, "study", twin.global_position + Vector3(1.15, 0, 0), -PI / 2.0, false)
	await Kit.steps(self, 3)
	t.check(wire.apply(bytes_to_var(var_to_bytes(sent))), "accepted")
	t.check(twin.broken and _mess(m) != null and _mess(m).bodies.size() == 14, "it goes on the guest too")
	await Kit.steps(self, 200)
	t.check(study.hp == study.hp_max and not _mess(m).chain, "a guest's pieces strike nothing")
	for b: Dictionary in _mess(m).bodies:
		if is_instance_valid(b.p):
			t.check(b.p.collision_layer == 0 and not (b.p.collision_mask & VoxelPart.LAYER_BODY), "nor any wizard")
			break
	await Kit.close(self, m)


## Drawn with the hand, paid for, let fly at a standing rival, turned in the grip: the whole way to the broken table.
func test_from_the_drawn_and_paid_bolt_to_the_broken_table() -> void:
	var m := await _room()
	var tea := _find(m, "party_tea")
	var c := m.court
	var ci: CasterInput = m.inputs[0]
	var caster: Caster = m.casters[0]
	ci.human = false
	ci.frame_clock = true
	ci.cam.frame_clock = true
	var f := m.wizard(1).f
	m.wizard(0).f.teleport(Vector3(1.9, 0, -2.2))
	f.teleport(Vector3(5.5, 0, Z))
	await Kit.steps(self, 60)
	var aim := func(to: Vector3) -> void:
		for i in 7:
			var d := to - ci.cam.global_position
			ci.cam.yaw = atan2(d.x, d.z)
			ci.cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())
			ci.cam.place(0.0)
	aim.call(f.torso.global_position)
	var before := caster.pool.mana
	var casts := []
	caster.cast.connect(func(ev: CastEvent): casts.append(ev))
	var st := stroke("C", "bolt", 0.42, 0.3)
	var h := ci.wand_hand()
	ci.press(h)
	var i := 1
	for fr in range(1, 600):
		var tt := fr / 120.0
		while i < st.size() and st.times[i] <= tt:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await Kit.steps(self, 1)
		if i >= st.size() and tt >= maxf(st.released_at, st.times[st.size() - 1]):
			break
	ci.unpress(h)
	await Kit.steps(self, 2)
	if not t.check(ci.charged(), "the drawn C is a charged spell"):
		await Kit.close(self, m)
		return
	var ev: CastEvent = caster.charge.ev
	t.check(ev.spec.subject == "telekinesis" and ev.spec.form == "bolt" and ev.spec.payload == "", "Telekinesis Bolt")
	t.check(ev.spec.mana_cost > 0.0 and absf((ev.mana_before - ev.mana_after) - ev.spec.mana_cost) < 0.001 and caster.pool.mana < before, "its full price is paid")
	aim.call(f.torso.global_position)
	ci.press(h)
	ci.unpress(h)
	var knock: Knockback = c.knock
	for k in 90:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	t.eq(casts.size(), 1, "one cast")
	if not t.check(not knock.grips.is_empty() and knock.grips[0].get("thrower") == 0, "his own bolt lifts the rival: " + str(knock.record.slice(-1))):
		await Kit.close(self, m)
		return
	aim.call(tea.global_position + Vector3.UP * 1.2)
	for k in 240:
		await Kit.steps(self, 1)
		if not is_instance_valid(tea) or tea.broken:
			break
	var row := knock.hits.filter(func(x): return x.get("furniture", false))
	print("   paid ", snappedf(ev.mana_before - ev.mana_after, 0.01), " mana, size ", ev.spec.size_class, " J ", Grammar.extras(ev.spec).get("momentum"), " -> ", row)
	t.check(row.size() == 1 and row[0].broken and row[0].f == f, "and it ends in the tea")
	for k in 420:
		await Kit.steps(self, 1)
		if f.state == "stand" and k > 60:
			break
	t.check(f.alive and f.state == "stand", "he gets up")
	await Kit.close(self, m)
