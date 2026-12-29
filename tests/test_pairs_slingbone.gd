extends "res://tests/hurl_hand_kit.gd"
const BATCH := ["slingbone"]


func test_every_form_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("slingbone")


func test_ordinary_enemy_drawings_reach_the_player() -> void:
	await from_the_other_seat(BATCH)


func test_ward_stops_the_summoning_bolt() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.slingbone)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "an actual paid drawing"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("rose"), "Ward catches the shot before it raises anything")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _anchor(yard: Courtyard, at: Vector3) -> SolidPieces.Piece:
	var p := yard.solid.spawn({"mat": "bone_chunk", "school": "necromancy", "cls": "bone", "form": "bolt",
		"size_m": 0.19, "mass_kg": 0.45, "pos": at + UP * 0.11, "vel": Vector3.ZERO, "clash": false})
	p.state = SolidPieces.REST
	p.ground = true
	return p


func test_no_material_means_only_one_empty_hand() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.slingbone, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "paid empty palm"):
		var events: Dictionary = c.told
		t.check(await until(HZ, func(): return events.has("palm")), "the empty hand still reaches a body")
		t.check(events.has("empty") and events.has("paid_off") and not events.has("gathered") and not events.has("pin"), "no illicit skeleton")
	await Kit.close(self, m)


func test_the_real_skeleton_flies_pins_then_gets_up_once() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var f := m.wizard(1).f
	var piece := _anchor(m.court, foot_of(m.wizard(0).f) + Vector3.BACK * 1.63)
	var pins := []
	pairs_of(m).said.connect(func(cast: Node, event: String) -> void:
		if event == "pin":
			pins.append(cast.get_instance_id()))
	var c := await cast_pair(m, BOOK.slingbone, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid stock"):
		var events: Dictionary = c.told
		t.check(piece.state == SolidPieces.GONE and events.has("gathered"), "one spent bone")
		if t.check(await until(HZ, func(): return events.has("pin")), "a body lands arms first"):
			t.check(f.state == "down" and not RuneTrap.claim_control(f, 0.1), "the one shared claim")
			t.check(f.down_timer <= Tuning.f("combo.tk_necro.pin_s") + 0.01, "the press has an upper bound")
			t.check(await until(2 * HZ, func(): return events.has("stood")), "a free space receives the ordinary skeleton")
			await Kit.steps(self, HZ)
			t.check(pins.size() == 1 and f.alive and f.state != "down", "later claws never repin")
	await Kit.close(self, m)


func test_arcane_drops_the_actual_airborne_body() -> void:
	var m := await duel()
	await lane(m, 7.2)
	var f := m.wizard(1).f
	_anchor(m.court, foot_of(m.wizard(0).f) + Vector3.BACK * 1.64)
	var c := await cast_pair(m, BOOK.slingbone, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and not c.thrown.is_empty() and not c.frames.is_empty(), "one moving skeleton"):
		var events: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("arcane", "blunt", p.pos)
		t.check(events.has("dropped") and not p.in_flight(), "arcane severs the hand")
		await Kit.steps(self, HZ)
		t.check(not events.has("paid_off") and not events.has("pin"), "no ghost hit")
	await Kit.close(self, m)


func test_a_three_lane_cast_obeys_the_room_cap() -> void:
	var m := await duel()
	await lane(m, 6.9)
	var start := foot_of(m.wizard(0).f)
	for i in 3:
		_anchor(m.court, start + Vector3.BACK * (1.03 + i * 0.53))
	var c := await cast_pair(m, BOOK.slingbone, "burst", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c), "three paid lanes"):
		t.check(c.frames.size() == Tuning.i("duel.max_summons") and c.thrown.size() == 3, "no third slot, last lane is bare")
	await Kit.close(self, m)


func _sling_pass(form: String, mode: String) -> void:
	var m := await lab_match(BOOK.slingbone, {"foe":"still"})
	await lane(m, 6.5, 5.0)
	var f := m.wizard(1).f
	var bone := _anchor(m.court, foot_of(m.wizard(0).f) + Vector3.BACK * 1.63)
	var aim := f.torso.global_position if form == "bolt" else foot_of(f) - Vector3.RIGHT * 2.6
	var c := await cast_pair(m, BOOK.slingbone, form, aim)
	if not t.check(_story_receipt(c, "slingbone", form), "paid skeleton "+form) \
			or not t.check(await until(HZ, func(): return is_instance_valid(c) and c.frames.size() == 1), "one frame"):
		await Kit.close(self, m)
		return
	t.check(bone.state == SolidPieces.GONE, "one spent bone")
	var e: Dictionary = c.frames[0]
	var w: Node3D = e.w
	if form == "bolt":
		var notes: Dictionary = c.told
		if not t.check(await until(2 * HZ, func(): return notes.has("pin") and notes.has("stood")),
				"the first physical projectile pinned and released"):
			await Kit.close(self, m)
			return
		# Give the opponent room to stand up before the released walker approaches.
		f.help_up()
		f.teleport(w.global_position.slide(UP) + Vector3.LEFT * 3.4)
		var ready := await until(3 * HZ,func(): return f.state == "stand" or not is_instance_valid(w))
		if not t.check(ready,"the pinned body stands up"):
			await Kit.close(self,m)
			return
		if not t.check(is_instance_valid(w), "skeleton survives the first release"):
			await Kit.close(self,m)
			return
		if e.wind == 0.0:
			_hand_stance(f,w.global_position.slide(UP) + Vector3.LEFT * 1.22)
		await _watch_hand(m, c, e, mode, "claw")
	else:
		if not t.check(await until(HZ, func(): return is_instance_valid(w) and w.growth >= 0.95), "the frame is assembled"):
			await Kit.close(self, m)
			return
		var facing: Vector3 = w.face
		_hand_stance(f,w.global_position.slide(UP) + facing * (1.0 if form == "wall" else 1.22))
		await _watch_hand(m, c, e, mode, "pin")
	await Kit.close(self, m)


func test_released_claw_makes_one_physical_contact() -> void:
	await _sling_pass("bolt", "strike")


func test_released_claw_cannot_turn_after_a_sidestep() -> void:
	await _sling_pass("bolt", "dodge")


func test_released_claw_stops_at_late_cover() -> void:
	await _sling_pass("bolt", "cover")


func test_raised_guard_pins_only_after_contact() -> void:
	await _sling_pass("raise", "strike")


func test_raised_guard_loses_a_sidestepping_enemy() -> void:
	await _sling_pass("raise", "dodge")


func test_raised_guard_cannot_pin_through_cover() -> void:
	await _sling_pass("raise", "cover")


func test_stationed_wall_body_has_a_physical_hand() -> void:
	await _sling_pass("wall", "strike")


func test_stationed_wall_body_can_miss() -> void:
	await _sling_pass("wall", "dodge")


func test_stationed_wall_body_stops_at_cover() -> void:
	await _sling_pass("wall", "cover")
