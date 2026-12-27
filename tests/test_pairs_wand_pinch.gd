extends "res://tests/pair_robe_kit.gd"
const BATCH := ["wand_pinch"]


func _ordered_light(c: Node, form: String) -> bool:
	return is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before \
		and c.spec.subject == "light" and c.spec.payload == "telekinesis" and c.spec.form == form


func test_every_form_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("wand_pinch")


func test_ordinary_enemy_drawings_reach_the_player() -> void:
	await from_the_other_seat(BATCH)


func test_ward_stops_the_needle() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.wand_pinch)
	if t.check(_ordered_light(c, "bolt"), "an actual paid drawing"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("pinch"), "Ward catches the shot before it pinches a wand")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_only_an_exposed_body_carries_light_to_the_sooty_crystal() -> void:
	for guarded: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.2)
		var ci := m.court.caster
		var wearer := m.wizard(0)
		var stain := await rival_casts(m, BOOK.soot_wand)
		if t.check(is_instance_valid(stain) and stain.ev.stroke != null and stain.ev.mana_after < stain.ev.mana_before, "the rival pays for the dust"):
			var dust: Dictionary = stain.told
			var masked := func(): return wearer.has_meta(&"soot_ink") and m.casters[0].pool.has_meta(&"soot_ink")
			if t.check(await until(HZ, masked), "the crystal and mana readout are both covered"):
				if guarded:
					ci.press(1 - ci.wand_hand())
				await Kit.steps(self, 20)
				t.check(await until(HZ, func(): return m.inputs[1].state() == "idle"), "the rival can start another stroke")
				var beam := await rival_casts(m, BOOK.wand_pinch)
				if t.check(_ordered_light(beam, "bolt") and beam != stain, "a second paid drawing sends the needle"):
					var ray: Dictionary = beam.told
					if guarded:
						t.check(await until(18, func(): return ray.has("ward")), "Ward intercepted the light")
						t.check(masked.call() and not dust.has("lit") and not ray.has("impact"), "a stopped ray never reached the wearer")
					else:
						t.check(await until(18, func(): return ray.has("impact")), "an exposed body catches the needle")
						t.check(dust.has("lit") and not wearer.has_meta(&"soot_ink") and not m.casters[0].pool.has_meta(&"soot_ink"), "the body contact washes off the powder")
				if guarded:
					ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_needle_and_fixed_anchor_leave_the_other_hand_free() -> void:
	var m := await duel()
	await lane(m, 5.6)
	var w := m.wizard(1)
	var side := w.wand_side()
	var original := w.held_wand()
	var c := await cast_pair(m, BOOK.wand_pinch, "bolt", w.f.torso.global_position)
	if t.check(_ordered_light(c, "bolt"), "paid needle"):
		var events: Dictionary = c.told
		if t.check(await until(18, func(): return events.has("pinch")), "instant pinch"):
			t.check(events.pinch == original and c.thrown.is_empty(), "the original wand, with no flying proxy")
			t.check(not RuneTrap.claim_control(w.f, 0.1), "one shared immunity")
			if t.check(w.hauled.has(side), "an actual arm mark"):
				var mark: Vector3 = w.hauled[side]
				var out := []
				c.paint(out)
				t.check(out.size() > 20, "lit index and thumb")
				await Kit.steps(self, 6)
				t.check(w.hauled.get(side, Vector3.INF) == mark, "the mark does not follow the wrist")
				t.check(m.inputs[1].swap_hand(), "a voluntary transfer is still possible")
				t.check(await until(HZ, func(): return w.wand_side() != side and w.hauled.is_empty()), "a transfer breaks the pinch")
				t.check(w.held_wand() == original and original.holder == w.f and not original.freeze, "no duplicate or forced disarm")
	await Kit.close(self, m)


func test_held_beam_loses_the_wand_at_intervening_cover() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var w := m.wizard(1)
	var side := w.wand_side()
	var wand := w.held_wand()
	var ci := m.court.caster
	var c := await cast_pair(m, BOOK.wand_pinch, "beam", w.f.torso.global_position)
	if t.check(_ordered_light(c, "beam")
			and c.spec.form == "beam" and c.spec.subject == "light" and c.spec.payload == "telekinesis", "a paid beam"):
		var marks: Dictionary = c.told
		if t.check(await until(18, func(): return marks.has("pinch") and w.hauled.has(side)), "beam holds a real wand"):
			var deadline: float = c.pins.front().until
			var paid: float = c._given[w.f.get_instance_id()]
			var block := StaticBody3D.new()
			block.collision_layer = VoxelPart.LAYER_WORLD
			block.collision_mask = 0
			var box := BoxShape3D.new()
			box.size = Vector3(0.23, 4.0, 6.0)
			var shape := CollisionShape3D.new()
			shape.shape = box
			block.add_child(shape)
			m.court.add_child(block)
			block.global_position = Vector3(0.0, 1.9, 5.0)
			var pulse := ceili(float(c.cfg.beam_step_s) * HZ) + 3
			t.check(await until(pulse, func(): return marks.has("cover") and marks.has("freed")), "the next pulse stops at real cover")
			t.check(ci.fire_held and c.held >= 0.0 and c.age < deadline, "the obstruction broke a live grip before expiry")
			t.check(w.hauled.is_empty() and c.pins.is_empty() and w.held_wand() == wand and wand.holder == w.f, "the same wand is free")
			block.queue_free()
			await Kit.steps(self, pulse * 2)
			t.check(c.held >= 0.0 and w.hauled.is_empty() and c.pins.is_empty()
					and is_equal_approx(float(c._given[w.f.get_instance_id()]), paid), "a reopened line cannot buy another grip or wound")
	ci.unpress(ci.wand_hand())
	await Kit.close(self, m)


func test_shadow_releases_the_actual_pinch() -> void:
	var m := await duel()
	await lane(m, 6.1)
	var w := m.wizard(1)
	var c := await cast_pair(m, BOOK.wand_pinch, "bolt", w.f.torso.global_position)
	if t.check(_ordered_light(c, "bolt"), "paid white needle"):
		var events: Dictionary = c.told
		if t.check(await until(18, func(): return events.has("pinch")), "the pin is set"):
			pairs_of(m).touch("shadow", "shade", c.pins[0].at)
			t.check(events.has("unlit") and w.hauled.is_empty() and c.pins.is_empty(), "Shadow releases the grip")
			t.check(c.struck.size() == 1 and float(c._given[w.f.get_instance_id()]) <= c.budget, "single contact within budget")
	await Kit.close(self, m)


func test_a_released_wand_hangs_then_falls_and_is_recoverable() -> void:
	var m := await duel()
	await lane(m, 5.7)
	var w := m.wizard(1)
	var wand := w.held_wand()
	var layer := wand.collision_layer
	var mask := wand.collision_mask
	var c := await cast_pair(m, BOOK.wand_pinch, "bolt", w.f.torso.global_position)
	if t.check(_ordered_light(c, "bolt"), "paid pinch"):
		var events: Dictionary = c.told
		if t.check(await until(18, func(): return events.has("pinch")), "a live anchor"):
			t.check(w.f.release(w.wand_side()) == wand, "a genuine drop")
			if t.check(await until(14, func(): return events.has("floating")), "the grip holds the loose wand"):
				var at := wand.global_position
				t.check(wand.freeze and wand.holder == null and w.hauled.is_empty(), "the hand is free")
				t.check(await until(2 * HZ, func(): return events.has("fell")), "the grip opens")
				await Kit.steps(self, 9)
				t.check(not wand.freeze and wand.global_position.y < at.y, "it actually falls")
				t.check(await until(HZ, func(): return w.held_wand() == wand), "the same wand is recovered")
				t.check(wand.collision_layer == layer and wand.collision_mask == mask and not wand.has_meta(&"pinch_transit"), "all transit state restored")
	await Kit.close(self, m)


func test_imbue_holds_only_the_wand_and_restores_the_hand() -> void:
	# The ordinary duel admits six endings. Draw a real coat in the
	# same practice room as the paid all-forms sweep.
	var m := await lab_match(BOOK.wand_pinch, {"foe": "still"})
	await lane(m, 6.2)
	var w := m.wizard(0)
	var side := w.wand_side()
	var wand := w.held_wand()
	var c := await cast_pair(m, BOOK.wand_pinch, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if t.check(_ordered_light(c, "imbue") and is_instance_valid(wand) and c.told.has("lacquer") and c.told.lacquer == wand and c.coat > 0.0, "paid protection"):
		t.check(w.f.fixed_hand[side] and w.f.release(side) == null and w.held_wand() == wand, "protected real weapon")
		c.retire()
		t.check(not w.f.fixed_hand[side] and not w.f.has_meta(&"pinch_lacquer"), "protection did not become permanent")
		t.check(w.held_wand() == wand and wand.holder == w.f, "retirement preserves the item")
	await Kit.close(self, m)


func test_burst_brim_and_sleeve_share_one_hold() -> void:
	var m := await duel()
	await lane(m, 2.6)
	var w := m.wizard(1)
	var c := await cast_pair(m, BOOK.wand_pinch, "burst", w.f.torso.global_position)
	if t.check(_ordered_light(c, "burst"), "paid burst"):
		var events: Dictionary = c.told
		if t.check(await until(18, func(): return events.has("pinch")), "one pinch"):
			t.check(events.has("brim") and events.has("sleeve"), "two supporting threads")
			t.check(c.pins.size() == 1 and c.pins[0].trims.size() == 2 and c.struck.size() == 1, "one hold and one wound")
			c.retire()
			t.check(w.hauled.is_empty(), "retirement releases the mark")
	await Kit.close(self, m)


func test_arcane_pries_only_a_nearby_pinch() -> void:
	var m := await duel()
	await lane(m, 6.1)
	var w := m.wizard(1)
	var wand := w.held_wand()
	var c := await cast_pair(m, BOOK.wand_pinch, "bolt", w.f.torso.global_position)
	if t.check(_ordered_light(c, "bolt"), "paid needle"):
		var events: Dictionary = c.told
		if t.check(await until(18, func(): return events.has("pinch")), "the grip took hold"):
			var at: Vector3 = c.pins[0].at
			pairs_of(m).touch("arcane", "arcane", at + Vector3.UP * 8.0)
			t.check(not events.has("pried") and not w.hauled.is_empty(), "out of reach")
			pairs_of(m).touch("arcane", "arcane", at)
			t.check(events.has("pried") and w.hauled.is_empty() and c.pins.is_empty(), "arcane frees the wrist")
			t.check(w.held_wand() == wand and c.struck.size() == 1 and not events.has("unlit"), "same wand and one contact")
	await Kit.close(self, m)


func test_lit_sheet_warns_before_it_takes_a_wrist() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var w := m.wizard(1)
	var c := await cast_pair(m, BOOK.wand_pinch, "wall", foot_of(w.f))
	if t.check(_ordered_light(c, "wall"), "paid sheet"):
		var marks: Dictionary = c.told
		if t.check(await until(12, func(): return not c.anchors.is_empty()), "the sheet has a centre"):
			var cells := []
			c.paint(cells)
			t.check(not cells.is_empty() and c.age < float(c.cfg.arm_s), "visible warning")
			await Kit.steps(self, floori(HZ * float(c.cfg.arm_s) * 0.47))
			t.check(c.struck.is_empty() and not marks.has("paid_off") and w.hauled.is_empty(), "no grip during the warning")
			t.check(await until(HZ, func(): return marks.has("pinch") and marks.has("paid_off")), "one real contact after unfolding")
			t.check(c.age >= float(c.cfg.arm_s) and c.struck.size() == 1 and marks.get("paid_off") == w.f, "only the exposed rival was hit")
	await Kit.close(self, m)
