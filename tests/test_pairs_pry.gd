extends "res://tests/force_order_kit.gd"
const ID := "pry"


func test_pry_has_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "arcane before telekinesis")
	await forms_on_a_man([ID])


func test_director_cast_and_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var me := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[ID])
	if winter_paid(c, ID, "imbue"):
		me.teleport(Vector3(a.pos().x, 0, a.pos().z) + a.brain.gaze_axis().slide(UP).normalized() * 1.37, true)
		await Kit.steps(self, 3)
		var events: Dictionary = c.told
		me.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		t.check(events.has("shed") and not events.has("paid_off"), "no nested hit in the director queue")
		if t.check(await until(HZ / 2, func(): return events.has("rebutted")), "the bite identifies its own creature"):
			t.check(events.rebutted == a and events.paid_off == a and not events.has("dropped"), "no imaginary wand on the creature")
	await shut(d)


func test_other_seat_ward_and_space() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await swallow_in_flight(ID, "space")


func test_bot_reads_the_wand() -> void:
	await force_bot(false)


func test_pry_drops_the_same_wand_straight_down_then_the_owner_can_cast() -> void:
	var m := await duel()
	await lane(m, 6.8, 5.0)
	var wizard := m.wizard(1)
	var f := wizard.f
	var w := wizard.held_wand()
	var layer := w.collision_layer
	var mask := w.collision_mask
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("dropped")), "the physical wand came loose"):
			t.check(w.holder == null and wizard.held_wand() == null and w.freeze and m.inputs[1].wand_hand() == -1, "both the weapon and the caster know it fell")
			var q: Dictionary = c.drops[f.get_instance_id()]
			t.check(is_equal_approx(q.end - q.born, Tuning.f("combo.pry.pickup_s")) and not RuneTrap.claim_control(f, 0.1), "the pickup owns one shared lease")
			if t.check(await until(HZ / 2, func(): return events.has("clack")), "a real fall"):
				var start: Transform3D = q.start
				t.check(w.global_position.y < start.origin.y and w.global_position.slide(UP).distance_to(start.origin.slide(UP)) < 0.008, "no horizontal throw")
			if t.check(await until(HZ, func(): return events.has("recovered")), "the original came back"):
				t.check(wizard.held_wand() == w and w.holder == f and not w.freeze and w.collision_layer == layer and w.collision_mask == mask, "same weapon and collision state")
				var reply := await rival_casts(m, BOOK[ID])
				winter_paid(reply, ID, "bolt")
	await Kit.close(self, m)


func test_off_hand_and_immunity_are_real_answers() -> void:
	for off in [false, true]:
		var m := await duel()
		await lane(m, 6.3, 5.0)
		var wizard := m.wizard(1)
		var f := wizard.f
		var w := wizard.held_wand()
		if off:
			t.check(f.swap_hands() and wizard.wand_side() != CastBody.side_of(m.inputs[1].dominant_hand), "the owner really swapped")
		else:
			t.check(RuneTrap.claim_control(f, 4.1), "a prior control")
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			await Kit.steps(self, HZ)
			t.check(events.has("paid_off") and events.has("safe_hand" if off else "immune") and not events.has("dropped"), "body contact still lands, no disarm")
			t.check(wizard.held_wand() == w and w.holder == f and not w.freeze, "no forced swap or synthetic weapon")
		await Kit.close(self, m)


func test_beam_holds_only_one_capped_window() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var wizard := m.wizard(1)
	var f := wizard.f
	var w := wizard.held_wand()
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if winter_paid(c, ID, "beam"):
		var events: Dictionary = c.told
		if t.check(await until(HZ / 2, func(): return events.has("held_open")), "the beam still meets its target"):
			var q: Dictionary = c.drops[f.get_instance_id()]
			t.check(q.end > q.born + Tuning.f("combo.pry.pickup_s") and q.end <= q.cap, "sustaining contact extends one bounded pickup")
			await Kit.steps(self, ceili(float(c.cfg.hold_s) * HZ) + 3)
			t.check(events.has("recovered") and wizard.held_wand() == w, "a held line cannot disarm forever")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_space_and_retirement_restore_the_actual_wand() -> void:
	for stop in ["retire", "space"]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var wizard := m.wizard(1)
		var w := wizard.held_wand()
		var c := await cast_pair(m, BOOK[ID], "bolt", wizard.f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			if t.check(await until(HZ, func(): return events.has("dropped")), "a dropped wand"):
				if stop == "retire":
					c.retire()
				else:
					pairs_of(m).touch("space", "blunt", w.global_position)
				t.check(events.has("recovered") and w.holder == wizard.f and not w.freeze and c.drops.is_empty(), "clean early pickup")
		await Kit.close(self, m)


func test_ally_rescue_releases_a_real_pull_but_never_an_ice_root() -> void:
	for release in [true, false]:
		var m := await duel()
		await lane(m, 6.6, 5.0)
		var f := m.wizard(1).f
		winter_friend(f)
		var w := m.wizard(1).held_wand()
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			var struck_: Dictionary = c.struck
			var rune := RuneTrap.carve(m.court, "telekinesis" if release else "ice", foot_of(f) + Vector3.BACK * 3.4)
			rune._hold(f, 9.4, 1.67)
			var h: Dictionary = rune._holds[0]
			await Kit.steps(self, HZ / 2)
			t.check(struck_.is_empty() and w.holder == f and not events.has("paid_off"), "no friendly disarm, damage or shove")
			if release:
				t.check(events.has("rescued") and h.ended and rune.record.releases[0].why == "rescued" and rune.record.releases[0].plan.is_empty(), "the ankle was freed before its throw")
			else:
				t.check(not h.ended and not events.has("rescued"), "a root is no grip")
		await Kit.close(self, m)


func test_the_shell_releases_the_physical_joint_and_both_people() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 5.2, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue"):
		var events: Dictionary = c.told
		f.teleport(foot_of(me) + Vector3.RIGHT * 0.9, true)
		var social := Social.new(m.court)
		var joint := social.hand_joint(f, "L", me.torso)
		f.holding = {"target":{"f":me}, "side":"L", "part":me.torso, "limb":null, "joint":joint, "extra":null}
		me.grabbed_by = f
		t.check(await until(HZ / 3, func(): return events.has("rescued")), "a real grab opens the shell")
		await Kit.steps(self, 4)
		t.check(f.holding == null and me.grabbed_by == null and not is_instance_valid(joint), "actual joint removed")
		t.check(w.holder == f and not events.has("dropped") and not events.has("paid_off"), "the grab cost no additional disarm")
	await Kit.close(self, m)
