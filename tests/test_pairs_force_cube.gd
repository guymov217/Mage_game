extends "res://tests/force_order_kit.gd"
const ID := "force_cube"


func test_a_block_in_every_form() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "telekinesis then arcane")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_rival_and_ward() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await swallow_in_flight(ID, "space")
	await swallow_in_flight(ID, "arcane")


func test_bot_alternatives() -> void:
	await force_bot(true)


func _incoming(f: Fighter, start: Vector3, target: Vector3, id: int) -> SolidPieces.Piece:
	return SpellPhysics.bolt({"cast": id, "school": "earth", "from": start, "to": target, "caster": f,
		"size": 1, "charge": 1.0, "draw": false, "speed": 27.0, "J": 12.0})


func test_one_projectile_breaks_only_one_neutral_block() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(f) - Vector3.RIGHT * 3.42)
	if winter_paid(c, ID, "wall"):
		await Kit.steps(self, HZ)
		if t.check(c.blocks.size() >= 3, "the blocks became real cover"):
			var n: int = c.blocks.size()
			var q: Dictionary = c.blocks[n >> 1]
			var centre: Vector3 = q.at
			var d: Vector3 = c.flat_aim()
			t.check(not c.sees(centre - d, centre + d), "both sides see the same obstruction")
			var p := _incoming(f, centre + d * 1.83, centre, 385110)
			if t.check(p != null and await until(HZ / 2, func(): return c.told.has("blocked")), "the physical incoming bolt meets this bay"):
				await Kit.steps(self, 3)
				t.check(not p.in_flight() and c.blocks.size() == n - 1 and c.sees(centre - d, centre + d), "that exact bay opened after one shot")
				var neighbour: Dictionary = c.blocks.front()
				pairs_of(m).touch("space", "blunt", neighbour.at)
				t.check(not c.blocks.has(neighbour) and c.told.has("swallowed"), "Space eats the neighbour")
				var last: Dictionary = c.blocks.back()
				var body: Node = last.body
				await Kit.steps(self, ceili(Tuning.f("combo.tk_arcane.cube_s") * HZ) + 6)
				t.check(not is_instance_valid(body), "no invisible cover survives expiry")
	await Kit.close(self, m)


func test_five_treads_do_not_cost_five_body_hits() -> void:
	var m := await duel()
	await lane(m, 7.2, 5.0)
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "telekinesis+arcane":
			hits.append(h))
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if winter_paid(c, ID, "beam"):
		await Kit.steps(self, HZ * 3 / 4)
		m.court.caster.unpress(m.court.caster.wand_hand())
		t.check(hits.size() == 1 and hits[0].kind == "blunt" and hits[0].momentum() <= c.budget + 0.01, "one body impact under the cap")
		if t.check(c.blocks.size() >= 2 and c.blocks.size() <= int(c.cfg.stair_n), "a finite stair"):
			var last := -INF
			for q: Dictionary in c.blocks:
				var at: Vector3 = q.at
				t.check(at.y > last and not c.sees(at + UP, at - UP * 0.44), "each tread is higher and has a solid top")
				last = at.y
	await Kit.close(self, m)


func test_the_two_orbiters_each_stop_one_incoming_bolt() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 5.2, 5.0)
	var own := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue") and t.check(c.orbit.size() == 2 and c.lasting, "two real moving guards"):
		var events: Dictionary = c.told
		for i in 2:
			if not t.check(c.orbit.size() == 2 - i, "one guard per path"):
				break
			var at: Vector3 = c.orbit.front().at
			var axis := own.torso.global_position.direction_to(at)
			var p := _incoming(f, at + axis * 0.87, own.torso.global_position, 385117 + i)
			t.check(p != null and await until(HZ / 5, func(): return p.outcome == "blocked"), "a swept piece crosses the orbiting cube")
			t.check(events.has("shed") and c.orbit.size() == 1 - i and not p.in_flight(), "one spent guard")
		t.check(c.orbit.is_empty() and c.coat <= 0.0 and not events.has("paid_off"), "no third block or invented retaliation")
	await Kit.close(self, m)


func test_trap_raises_a_real_platform_and_lifts_the_stepper_once() -> void:
	var m := await duel()
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at - Vector3.BACK * 3.6, true)
	var c := await cast_pair(m, BOOK[ID], "rune", at)
	if winter_paid(c, ID, "rune"):
		await Kit.steps(self, HZ)
		if t.check(not c.trap.is_empty() and c.blocks.is_empty(), "the block waited"):
			var events: Dictionary = c.told
			f.teleport(at, true)
			var y := f.torso.global_position.y
			if t.check(await until(HZ, func(): return events.has("lift")), "an actual step starts the lift"):
				var q: Dictionary = c.blocks.front()
				await Kit.steps(self, HZ / 3 + 6)
				var gain := f.torso.global_position.y - y
				var drift := (foot_of(f) - at).slide(Vector3.UP).length()
				var label := "rise %.3f m, rider %.3f m, drift %.3f m" % [q.at.y - at.y, gain, drift]
				t.check(q.at.y > at.y and q.body.global_position.is_equal_approx(q.at), "the actual collider rose, " + label)
				t.check(f.torso.global_position.y > y + 0.1, "the rider gained height, " + label)
				t.check(not RuneTrap.claim_control(f, 0.1), "the first control lease still protects the rider")
	await Kit.close(self, m)
