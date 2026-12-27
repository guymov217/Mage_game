extends "res://tests/pair_robe_kit.gd"
const BATCH := ["shutter"]


func _ordered_light(c: Node, form: String) -> bool:
	return is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before \
		and c.spec.subject == "telekinesis" and c.spec.payload == "light" and c.spec.form == form


func test_every_form_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("shutter")


func test_ordinary_enemy_drawings_reach_the_player() -> void:
	await from_the_other_seat(BATCH)


func test_ward_stops_the_shutter() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.shutter)
	if t.check(_ordered_light(c, "bolt"), "an actual paid drawing"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("closed"), "Ward catches the shot before it closes a light")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_rune_needs_a_gesture_even_under_a_boot() -> void:
	var m := await duel()
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.shutter, "rune", foot_of(f))
	if t.check(_ordered_light(c, "rune"), "paid rune"):
		var events: Dictionary = c.told
		await Kit.steps(self, roundi(0.68 * HZ))
		if t.check(is_instance_valid(c) and events.has("closed") and not events.has("opened") and c.struck.is_empty(), "boots do not fire the shutter"):
			var ci: CasterInput = m.court.caster
			var out := []
			c.paint(out)
			t.check(out.size() > 30 and c.glows().size() == 1, "palm, finger tips and a real light")
			ci.cam.turn(Vector2(19.0 / Tuning.f("camera.sensitivity_deg_per_px"), 0))
			t.check(await until(10, func(): return events.has("flick") and events.has("impact")), "a quick turn without a drawing opens it")
			t.check(events.get("opened", 0) == 1 and not ci.drawing and not ci.charged(), "one opening and still free to draw")
	await Kit.close(self, m)


func test_arcane_opens_the_whole_row_early() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var c := await cast_pair(m, BOOK.shutter, "wall", foot_of(m.wizard(1).f))
	if t.check(_ordered_light(c, "wall"), "paid row"):
		var events: Dictionary = c.told
		if t.check(await until(18, func(): return events.has("closed")), "the row has formed"):
			var count: int = c.palms.size()
			pairs_of(m).touch("arcane", "arcane", events.closed)
			t.check(await until(12, func(): return int(events.get("opened", 0)) == count), "all palms open together")
			t.check(count >= 3 and events.has("arcane_open") and not events.has("timeout"), "Arcane beats the clock")
	await Kit.close(self, m)


func test_burst_opens_one_by_one_without_another_glyph() -> void:
	var m := await duel()
	await lane(m, 3.4)
	var c := await cast_pair(m, BOOK.shutter, "burst", m.wizard(1).f.torso.global_position)
	if t.check(_ordered_light(c, "burst"), "paid trio"):
		var events: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return int(events.get("opened", 0)) == 1), "first")
		t.check(await until(HZ, func(): return int(events.get("opened", 0)) == 2), "second")
		t.check(await until(HZ, func(): return int(events.get("opened", 0)) == 3), "third")
		t.check(events.has("timeout") and events.has("paid_off"), "the hand lands its own touch")
	await Kit.close(self, m)


func test_release_opens_the_held_flash() -> void:
	var m := await duel()
	await lane(m, 5.3)
	var c := await cast_pair(m, BOOK.shutter, "beam", m.wizard(1).f.torso.global_position)
	if t.check(_ordered_light(c, "beam"), "paid beam"):
		var events: Dictionary = c.told
		t.check(await until(22, func(): return events.has("closed")), "held closed")
		t.check(not events.has("opened"), "not yet fired")
		m.court.caster.unpress(m.court.caster.wand_hand())
		t.check(await until(22, func(): return events.has("release") and events.has("opened")), "a release opens the fixed point")
	await Kit.close(self, m)


func test_shadow_smothers_the_flash_but_leaves_the_hand_strike() -> void:
	var m := await duel()
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.shutter, "rune", foot_of(f))
	if t.check(_ordered_light(c, "rune"), "paid shutter rune"):
		var events: Dictionary = c.told
		if t.check(await until(18, func(): return events.has("closed")), "closed palm"):
			var at: Vector3 = events.closed
			var marks: Dictionary = c.marked
			pairs_of(m).touch("shadow", "shade", at + Vector3.UP * 8.0)
			t.check(not events.has("shaded") and c.glows().size() == 1, "distant shadow leaves the palm lit")
			pairs_of(m).touch("shadow", "shade", at)
			t.check(events.has("shaded") and c.glows().is_empty() and not events.has("opened"), "the glow dies before it opens")
			pairs_of(m).touch("arcane", "arcane", at)
			t.check(await until(12, func(): return events.has("dimmed") and events.has("paid_off")), "the physical rune still lands")
			t.check(events.get("opened", 0) == 1 and marks.is_empty() and (not is_instance_valid(c) or c.stars.is_empty()), "no lingering mark or flash")
	await Kit.close(self, m)
