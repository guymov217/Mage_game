extends "res://tests/mouth_kit.gd"
const ID := "kneecap"
const ORDER := "space+ice"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await mouth_ward(ID, ORDER)
	await mouth_warning(ID, ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_biting_toad_can_still_hide_the_low_exit_behind_real_cover() -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var target := beast.get_instance_id()
	var me := d.wizard.f
	var c := await coat_in_room(d, beast, BOOK[ID])
	if not windy_paid(c, ID, "imbue"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var victims := []
	c.body_affected.connect(func(body: Fighter): victims.append(body.get_instance_id()))
	me.teleport(beast.pos().slide(UP) + beast.brain.gaze_axis().slide(UP).normalized() * 1.41, true)
	await Kit.steps(self, 3)
	me.untouchable = false
	d.strike(beast, "earth", 0.4)
	d.yard.hits.drain()
	t.check(notes.has("shed") and victims.is_empty(), "the bite spends the coat before the warning")
	var warned := await until(HZ, func(): return notes.has("marker") or notes.has("blocked_exit"))
	if t.check(warned and is_instance_valid(c) and c.marks.size() == 1, "the low exit fits the live flagstones"):
		var q: Dictionary = c.marks[0]
		var at: Vector3 = q.at
		var door: Vector3 = q.exit
		t.check(q.single == target and door.y - at.y < 0.54 and notes.get("exit") == door, "one low opening for the real attacker")
		var stop := door.lerp(at, 0.43)
		flue_cover(d.yard, Vector3(stop.x, door.y, stop.z), Vector3(0.31, 0.72, 1.91))
		await Kit.steps(self, HZ)
		t.check(notes.get("blocked_exit") == door and not notes.has("shard"), "low stone still closes this warned aperture")
		t.check(victims.is_empty() and not notes.has("pressure") and not notes.has("returned"), "the spent coat cannot pick a new exit or body")
	await shut(d)


func test_bot_opportunities() -> void:
	await mouth_bot(ORDER)
	await friendly_flue(ID, ORDER)



func test_a_real_get_up_is_not_a_kneel_for_the_rescue_shell() -> void:
	const Shell := preload("res://scripts/duel/pairs/winter_shell.gd")
	var m := await lab_match(BOOK.frost_cocoon, {"foe":"still", "pairs_both_seats":true})
	await lane(m, 6.0, 5.0)
	var f := m.wizard(0).f
	var ci: CasterInput = m.inputs[0]
	var paid := await cast_pair(m, BOOK.frost_cocoon, "rune", foot_of(f) + Vector3.RIGHT * 3.35)
	if not windy_paid(paid, "frost_cocoon", "rune") or not t.check(not paid.trap.is_empty(), "paid rescue source remains ready"):
		await Kit.close(self, m)
		return
	var standing := Shell.new()
	if not t.check(standing.put_on(paid, f, false) and standing.live(), "same owner and recipient work while standing"):
		await Kit.close(self, m)
		return
	standing.open_shell("retired")
	f.fall(0.30)
	var down := Shell.new()
	t.check(f.state == "down" and not f.kneeling and not down.put_on(paid, f, false), "no rescue on the floor")
	var rising := await until(HZ, func(): return f.state == "rising" and not f.kneeling and f.rise_t > 0.0)
	if t.check(rising and is_instance_valid(paid) and not paid.retired and not paid.trap.is_empty(), "the real recovery advances under a live owner"):
		var recovery := Shell.new()
		t.check(f.alive and not DuelDodge.passing(f) and not f.has_meta(&"frost_cocoon") and not ci.holds.has(&"frost_cocoon"), "no dodge or old wrapper vetoes this attempt")
		t.check(not recovery.put_on(paid, f, false), "getting back up is not kneeling")
		t.check(not f.has_meta(&"frost_cocoon") and not f.torso.has_meta(&"cocoon_dry") and not ci.holds.has(&"frost_cocoon"), "no protection or cast hold leaks into recovery")
	await Kit.close(self, m)


func test_bent_joint_locks_one_side_and_can_be_thawed() -> void:
	var m := await duel()
	await lane(m, 5.9, 5.0)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "rear floor gate"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		t.check(q.exit.y - q.at.y < 0.54 and (q.exit - q.at).dot(c.flat_aim()) > 1.99, "low and behind")
		if t.check(await until(HZ, func(): return notes.has("bent")), "a knee catches"):
			await Kit.steps(self, 4)
			var p: VoxelPart = notes.bent
			t.check(hits.size() == 1 and hits[0].part == p and p in RuneTrap.shins_of(f), "only the chosen shin")
			t.check(p.frozen_until > VoxelPart.clock() and "kneel" in RuneTrap.reaction(f), "the joint and posture agree")
			t.check(not ci.held_from("draw") and f.alive and not p.severed, "still able to draw")
			t.check(c.ice != null and not c.ice.cells.is_empty(), "a real patch below")
			pairs_of(m).touch("fire", "bolt", p.global_position)
			t.check(notes.has("thawed") and p.frozen_until <= VoxelPart.clock() and not "kneel" in RuneTrap.reaction(f), "heat ends this claim")
	await Kit.close(self, m)


func test_blocking_only_the_low_path_saves_the_knee() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "one signal"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		var stop: Vector3 = q.at.lerp(q.exit, 0.54)
		flue_cover(m.court, stop + UP * 0.13, Vector3(0.31, 0.72, 1.91))
		await Kit.steps(self, HZ)
		t.check(not notes.has("pressure") and not notes.has("bent"), "cover at shin height blocks the spike")
	await Kit.close(self, m)


func _second(f: Fighter, p: VoxelPart, j: float, form: String, number: int) -> HitEvent:
	const ClothKit := preload("res://tests/cloth_kit.gd")
	var at := ClothKit.face(p, p.global_position - Vector3.RIGHT)
	var h := ClothKit.ev("blunt", "earth", at, Vector3.RIGHT * 12.0, j / 12.0)
	h.caster_id = 0
	h.normal = -Vector3.RIGHT
	h.spell_name = form
	SpellHits.set_cast(h, {})
	HitQueue.current.push(h, f, p, h.momentum(), at, number, Vector3.RIGHT)
	await Kit.steps(self, 4)
	return h


func test_only_a_separate_active_blow_can_shatter_one_visible_knee() -> void:
	for active: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("bent")), "first stage visible"):
				var p: VoxelPart = notes.bent
				await Kit.steps(self, 21)
				await _second(f, p, 4.0, "bolt", 971)
				t.check(not p.severed and not notes.has("snapped"), "a light follow-up cannot shatter")
				var h := await _second(f, p, float(Tuning.value("lab.frostbite").medium_J), "bolt" if active else "rain", 972)
				t.check(p.severed == active and notes.has("snapped") == active and SpellHits.severed_once(h) == active, "only a fresh active blunt impact owns the break")
				t.check(not f.by_name.shinL.severed or not f.by_name.shinR.severed, "never both legs")
		await Kit.close(self, m)


func test_cocoon_catching_a_queued_followup_protects_the_bent_joint() -> void:
	const ClothKit := preload("res://tests/cloth_kit.gd")
	const Shell := preload("res://scripts/duel/pairs/winter_shell.gd")
	var m := await lab_match(BOOK.frost_cocoon, {"foe":"still", "pairs_both_seats":true})
	await lane(m, 6.0, 5.0)
	var f := m.wizard(0).f
	# Keep an actual paid frost owner for the shell fixture. The quiet
	# rune is away from both fighters and must not spring in this test.
	var paid_shell := await cast_pair(m, BOOK.frost_cocoon, "rune", foot_of(f) + Vector3.RIGHT * 3.35)
	if not windy_paid(paid_shell, "frost_cocoon", "rune") or not t.check(not paid_shell.trap.is_empty(), "the dormant rune rests on the clear centre aisle"):
		await Kit.close(self, m)
		return
	var c := await rival_casts(m, BOOK[ID])
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("bent")), "a real frozen joint"):
			await Kit.steps(self, 21)
			var p: VoxelPart = notes.bent
			var at := ClothKit.face(p, p.global_position - Vector3.RIGHT)
			var j := float(Tuning.value("lab.frostbite").medium_J)
			var h := ClothKit.ev("blunt", "earth", at, Vector3.RIGHT * 12.0, j / 12.0)
			h.caster_id = 1
			h.normal = -Vector3.RIGHT
			h.spell_name = "bolt"
			SpellHits.set_cast(h, {})
			var reports := []
			m.court.hits.landed.connect(func(hit: HitEvent, _who: Fighter, _part: VoxelPart, result: Dictionary) -> void:
				if hit == h:
					reports.append(result))
			HitQueue.current.push(h, f, p, h.momentum(), at, 974, Vector3.RIGHT)
			# Time the same WinterShell as a friendly catch between enqueue
			# and drain. Nothing here sets a HitEvent protection flag.
			t.check(f.kneeling and f.state == "rising" and p.frozen_until > VoxelPart.clock(), "a live kneel with the original knee still frozen")
			var shell := Shell.new()
			if t.check(is_instance_valid(paid_shell) and not paid_shell.retired and not paid_shell.trap.is_empty() and shell.put_on(paid_shell, f, false), "shell arrived before resolution"):
				t.check(shell.live() and f.kneeling, "the shell guards the bent knee without forcing the wizard upright")
				m.court.hits.drain()
				t.check(reports.size() == 1 and reports[0].get("cocoon", false) and shell.stopped == 1, "the shell took the whole blow")
				t.check(not p.severed and not notes.has("snapped") and not SpellHits.severed_once(h), "the caught hit cannot break the frozen shin")
				shell.open_shell("retired")
	await Kit.close(self, m)
