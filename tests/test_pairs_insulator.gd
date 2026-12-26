extends "res://tests/pair_robe_kit.gd"
const BATCH := ["insulator"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("insulator")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.insulator)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_live_ice_shard_melts_before_contact() -> void:
	var m := await lab_match(BOOK.insulator)
	await lane(m, 9.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.insulator, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.thrown.size() == 1 and c.ev.mana_before > c.ev.mana_after, "one paid physical shard"):
		var p: SolidPieces.Piece = c.thrown[0]
		var events: Dictionary = c.told
		t.check(p.in_flight() and p.school == "ice", "in flight")
		pairs_of(m).touch("fire", "burn", p.pos, 96.0)
		await Kit.steps(self, HZ)
		t.check(events.has("melted") and not events.has("paid_off"), "Fire vapourises it before it reaches the man")
	await Kit.close(self, m)


func test_the_drawing_arm_alone_droops_and_earth_drains_it() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 5.0)
	var ci := m.court.caster
	var w := m.wizard(0)
	var side := w.wand_side()
	var fore: VoxelPart = w.f.arm[side].fore
	var c := await rival_casts(m, BOOK.insulator, "bolt", String(fore.part_name))
	if t.check(is_instance_valid(c), "a paid shot aimed at the exposed wrist"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("sealed")), "the shot reached flesh"):
			t.check(w.f.has_meta("insulated_" + side) and not w.f.has_meta("insulated_" + CastBody.other(side)), "only one arm conducts")
			t.check(ci.held_from("draw") and not ci.held_from("turn"), "the wand cannot draw but he can still turn")
			pairs_of(m).touch("earth", "blunt", events.sealed.global_position, 64.0)
			t.check(events.has("drained") and not ci.held_from("draw") and c.pins.is_empty(), "the charge leaves early")
	await Kit.close(self, m)


func test_a_wet_beam_never_renews_its_seal() -> void:
	var m := await lab_match(BOOK.insulator)
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.insulator, "beam", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.spec.form == "beam", "drawn beam"):
		var events: Dictionary = c.told
		Matter.current.wet_part(f.torso, 0.98)
		Matter.current.wet_part(m.wizard(0).f.torso, 0.96)
		if t.check(await until(HZ, func(): return events.has("sealed")), "the first contact seals one joint"):
			var deadline: float = c.pins[0].end
			await Kit.steps(self, roundi((deadline + 0.12) * HZ))
			t.check(events.has("sleet"), "a later contact still did work")
			t.check(not is_instance_valid(c) or (c.pins.is_empty() and c.struck.size() == 1), "no reset or recoil to the wet caster")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)
