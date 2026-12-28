extends "res://tests/sail_kit.gd"
const ID := "flank_draught"
const ORDER := "space+air"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await _turn_to_the_chime(false)
	await _turn_to_the_chime(true)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await sail_bot(false)
	await friendly_flue(ID, ORDER)


func _turn_to_the_chime(turn: bool) -> void:
	var m := await duel()
	await lane(m, 5.9, 5.0)
	var me := m.wizard(0).f
	var hits := gravity_hits(m, me, ORDER)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK[ID])
	if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "the defender can read the actual exit"):
		var notes: Dictionary = c.told
		var g: Dictionary = c.gates[0]
		if turn:
			aim_at(m, g.exit)
		await Kit.steps(self, HZ)
		t.check(g.passes == 1 and notes.has("ward") == turn, "a Ward turned to the flank stops the jet")
		t.check(hits.size() == (0 if turn else 1) and notes.has("paid_off") != turn, "one wound or a real Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_chime_then_a_real_side_blow_and_one_existing_cloud() -> void:
	var m := await duel()
	await lane(m, 5.82, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "one visible flank"):
		var g: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		var start := f.torso.global_position
		var point: Vector3 = c.ev.tip + UP * 0.097
		var matter: Matter = m.court.matter
		matter.surface._cloud(matter, 28712, point)
		var cloud: Dictionary = matter.clouds.back()
		var life: float = cloud.life
		var art := []
		c.paint(art)
		t.check(art.size() > 50 and g.passes == 0 and not g.open, "the windsock precedes the pressure")
		t.check(absf((g.dir as Vector3).dot(c.flat_aim())) < 0.24 and absf(g.exit.distance_to(g.at + UP * c.cfg.rim_y) - c.cfg.exit_m) < 0.01, "side placement at the real exit")
		await Kit.steps(self, floori(HZ * Tuning.f("combo.space_exit_telegraph_s") * 0.53))
		t.check(hits.is_empty() and cloud.origin == point and not notes.has("cloud"), "no damage or transfer during the chime")
		if t.check(await until(HZ, func(): return notes.has("cloud")), "the air carried an actual steam cloud"):
			await Kit.steps(self, 8)
			t.check(cloud.id == 28712 and cloud.life == life and cloud.t > 0.0 and matter.clouds.has(cloud), "original id, age and remaining lifetime")
			t.check(g.passes == 2 and notes.cloud.kind == "cloud" and cloud.centre.distance_to(g.at + UP) < 1.31, "one pressure pass and one cloud pass")
			t.check(Matter.clouds_obscure([cloud], g.at + UP, g.at + UP + g.dir) and not Matter.clouds_obscure([cloud], point, point + UP), "the real sight test moved with the cloud")
			if t.check(hits.size() == 1, "one actual impact"):
				var h: HitEvent = hits[0].h
				t.check(h.velocity.normalized().dot(g.dir) > 0.98 and h.velocity.normalized().dot(c.flat_aim()) > -0.01, "the impulse never pulls toward the caster")
			t.check(not RuneTrap.claim_control(f, 0.1) and notes.get("control") == f, "one brief stagger")
			t.check((f.torso.global_position - start).dot(g.dir) > 0.016, "body moves across the lane")
			await Kit.steps(self, 27)
			t.check(g.passes == 2 and hits.size() == 1 and not f.has_meta(&"floor_door_cast"), "air and cloud only, no warp")
	await Kit.close(self, m)


func test_real_wall_at_the_flank_arcane_or_leaving_closes_the_shot() -> void:
	for mode: String in ["cover", "seal", "leave"]:
		var m := await duel()
		await lane(m, 5.91, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "one outlet"):
			var g: Dictionary = c.gates[0]
			var notes: Dictionary = c.told
			var fixed: Vector3 = g.exit
			match mode:
				"cover":
					flue_cover(m.court, (g.at as Vector3).lerp(g.exit, 0.5) + UP * 0.59, Vector3(2.74, 2.43, 0.21))
				"seal":
					pairs_of(m).touch("arcane", "bolt", g.exit)
				"leave":
					f.teleport(g.at - Vector3.RIGHT * 3.4, true)
			await Kit.steps(self, HZ)
			t.check(hits.is_empty() and not notes.has("pressure") and fixed == g.exit, "no sideways homing after " + mode)
			t.check(notes.has("flank") if mode == "leave" else (notes.has("closed") and g.passes == 0), "the warning is binding")
		await Kit.close(self, m)


func test_first_flank_and_reply_never_repeat_damage_or_stagger() -> void:
	var m := await duel()
	await lane(m, 2.31, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "burst", f.torso.global_position)
	if windy_paid(c, ID, "burst") and t.check(c.gates.size() == 2, "both flanks visible on open ground"):
		var a: Dictionary = c.gates[0]
		var b: Dictionary = c.gates[1]
		var notes: Dictionary = c.told
		var moved := []
		c.body_affected.connect(func(body: Fighter): moved.append(body.get_instance_id()))
		t.check(b.due > a.due and (a.dir as Vector3).dot(b.dir) < -0.94, "opposing, staggered chimes")
		t.check(await until(HZ, func(): return notes.has("control")), "the first flank paid the stagger")
		var deadline := float(RuneTrap._cc_until.get(f.get_instance_id(), -1.0))
		await Kit.steps(self, HZ)
		t.check(a.passes == 1 and b.passes == 1 and notes.get("rocked") == f, "real opposing return gust")
		t.check(hits.size() == 1 and moved == [f.get_instance_id()] and f.alive, "one contact receipt")
		t.check(deadline > 0.0 and RuneTrap._cc_until.get(f.get_instance_id()) == deadline, "the reply did not renew stagger")
	await Kit.close(self, m)


func test_draught_never_makes_smoke_when_the_entry_is_clear() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "one fixed aperture"):
		var g: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(notes.has("pressure") and not notes.has("cloud") and g.passes == 1, "nothing invented at the clear entry")
	await Kit.close(self, m)


func test_the_original_column_lane_keeps_both_wizards_sheltered() -> void:
	for seat in 2:
		var m := await plain({"book": wide()})
		await lane(m, 5.0 if seat == 0 else 6.0, 2.6)
		var target := m.wizard(1 - seat).f
		var hits := gravity_hits(m, target, ORDER)
		var c: Node
		if seat == 0:
			c = await cast_pair(m, BOOK[ID], "bolt", target.torso.global_position)
		else:
			c = await rival_casts(m, BOOK[ID])
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self, HZ)
			t.check(notes.has("sheltered") and not notes.has("exit") and not notes.has("paid_off")
				and hits.is_empty(), "no exit on either side of the actual column and low wall")
		await Kit.close(self, m)
