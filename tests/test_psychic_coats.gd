extends "res://tests/pair_robe_kit.gd"
## Exercise the second half of a real Imbue in a moving creature room.
## The hostile event carries no wizard seat and its reply is deferred.
const Forms := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_s_coats_answer_their_own_creature() -> void:
	for id: String in ["smolder", "lightless", "ink", "soot_wand", "dusk_stone", "murk"]:
		await _return_in_story(id)


func test_psychic_coats_return_only_to_the_actual_attacker() -> void:
	for id: String in ["concussion", "hat_wick", "tear_blur", "panic", "looking_glass", "starfall"]:
		await _return_in_story(id)


func test_r_coats_answer_their_own_creature() -> void:
	for id: String in ["vertigo", "winded", "mirror_rink", "stiff_neck", "gaze_lock", "phantom_pain", "sight_edge"]:
		await _return_in_story(id)


func _return_in_story(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[id])
	if not t.check(is_instance_valid(c) and c.coat > 0.0 and c.ev.mana_before > c.ev.mana_after, id + " paid Imbue"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var front := a.brain.gaze_axis().slide(UP).normalized()
	var floor_y := 0.0
	f.teleport(Vector3(a.pos().x, floor_y, a.pos().z) + front * 1.53, true)
	await Kit.steps(self, 3)
	var delivered := []
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
		if body == f and h.school == "earth":
			delivered.append(Forms.coat_hit(h, h.point)))
	f.untouchable = false
	d.strike(a, "earth", 0.4)
	d.yard.hits.drain()
	if t.check(delivered.size() == 1, id + " received the creature's own blow"):
		var q: Dictionary = delivered[0]
		t.eq(q.slot, -1, "no invented player seat")
		t.check(Forms.coat_from(a, q) and not Forms.coat_from(f, q), "only the living attacker can receive the reply")
		t.check(not Forms.coat_from(a, {"slot": a.slot}), "a wizard seat cannot select an unnumbered creature")
		t.check(not Forms.coat_from(a, {"slot": -1}), "an unowned effect must not select a bystander")
		t.check(not Forms.coat_from(a, {"slot": -1, "beast": f.get_instance_id()}), "no fallback to another nearby body")
		t.check(c.coat <= 0.0 and c.struck.is_empty() and not notes.has("above"), id + " no nested strike")
		var mark := "above" if id == "starfall" else "paid_off"
		if t.check(await until(HZ, func(): return notes.has(mark)), id + " returns after the queue drains"):
			if id == "starfall":
				t.check(c._aimed.has(a), "the marked location belongs to the creature, which can still move away")
			else:
				t.check(notes.paid_off == a, "the response reaches the triggering creature")
	await shut(d)


func test_blind_spot_can_answer_the_same_creature() -> void:
	await _return_in_story("blind_spot")


func test_a_rock_from_the_room_does_not_accuse_a_nearby_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, a, BOOK.panic)
	if t.check(is_instance_valid(c) and c.coat > 0.0, "Panic armed before the fall"):
		var notes: Dictionary = c.told
		f.teleport(Vector3(a.pos().x, 0, a.pos().z) + a.brain.gaze_axis().slide(UP).normalized() * 1.53, true)
		await Kit.steps(self, 3)
		f.untouchable = false
		t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "a falling rock hits the wearer")
		d.yard.hits.drain()
		t.check(c.coat <= 0 and notes.has("shed"), "the coat absorbed the trigger")
		await Kit.steps(self, 16)
		t.check(not notes.has("paid_off") and not notes.has("panic"), "no return to a bystander")
	await shut(d)


func test_a_moving_shot_remembers_who_fired_it() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var target := d.wizard.f
	var c := await coat_in_room(d, a, BOOK.concussion)
	if t.check(is_instance_valid(c) and c.coat > 0.0, "Concussion armed before flight"):
		var notes: Dictionary = c.told
		target.teleport(Vector3(a.pos().x, 0, a.pos().z) + a.brain.gaze_axis().slide(UP).normalized() * 1.85, true)
		await Kit.steps(self, 3)
		target.untouchable = false
		var shot: Dictionary = d.projectiles.hostile_from(a, a.pos(), "earth", d.player(), 0.36)
		t.check(not shot.is_empty() and c.coat > 0.0, "nothing happens before contact")
		t.check(await until(HZ, func(): return notes.has("paid_off")), "the moving shot actually triggers the return")
		t.check(shot.get("landed", false) and notes.get("paid_off") == a, "the shooter receives the return")
	await shut(d)
