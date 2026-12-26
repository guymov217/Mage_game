extends "res://tests/pair_wave_kit.gd"
## The runner clears a disposable profile before every case. Keep the real
## pen, payment, physical contact, cast lifetime and (where present) recorder.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Records := preload("res://scripts/ordan/book/cast_record.gd")


func _page(key: String) -> Dictionary:
	for row: Dictionary in Book.entries():
		if row.key == key:
			return row
	return {}


func _one_hit(key: String, notes: Array) -> void:
	var row := _page(key)
	if not t.check(row.get("state") == "known", "%s has a learned page" % key):
		return
	t.check(row.attempts == 1 and row.hits == 1 and row.surface == "body", "one personal attempt and contact")
	t.check(not row.trace.is_empty() and Book.title(row) != "?", "the real line and a name")
	t.eq(Book.observations(row), notes, "only the witnessed reaction")


func _player(hand: CasterInput) -> void:
	hand.capture_mouse = false
	hand.set_process_input(false)
	hand.human = true


func test_notes_survive_reload_alias_and_loss_but_never_cross_pages() -> void:
	var cast := {"subject": "size", "payload": "ice", "form": "bolt", "outcome": "known",
		"trace": PackedVector2Array([Vector2.ZERO, Vector2.ONE]), "observations": ["icicle_pin"]}
	var known := Book.record(cast)
	t.eq(Book.observations(known), [], "a cast or datagram cannot claim a discovery")
	t.check(not Book.observe("size", "ice", "bolt", "leech_flow"), "wrong reaction")
	t.check(not Book.observe("size", "ice", "rune", "icicle_pin"), "unknown page")
	t.check(Book.observe("size", "ice", "bolt", "icicle_pin"), "first actual pin")
	t.check(not Book.observe("size", "ice", "bolt", "icicle_pin"), "repeat is a no-op")
	t.check(Book.rename_spell(known.key, "Snow nail"), "rename")
	Book.record(cast.merged({"outcome": "tried", "trace": []}, true))
	var other := Book.record(cast.merged({"form": "rune"}, true))
	var reverse := Book.record(cast.merged({"subject": "ice", "payload": "size"}, true))
	Save.reset()
	Save.load_save()
	var restored := _page(known.key)
	if t.check(not restored.is_empty(), "a saved discovery survives restart"):
		t.eq(Book.observations(restored), ["icicle_pin"], "note survives a miss and rename")
		t.check(restored.attempts == 2 and restored.hits == 1 and restored.alias == "Snow nail", "attempts and alias")
		t.eq(restored.trace, known.trace, "the successful drawing remains")
		restored.observations.clear()
		t.eq(Book.observations(_page(known.key)), ["icicle_pin"], "no shared alias into the save")
	t.eq(Book.observations(_page(other.key)), [], "different form")
	t.eq(Book.observations(_page(reverse.key)), [], "different order")


func test_profile_validation_old_and_malformed_notes() -> void:
	var row := Book.record({"subject": "lightning", "payload": "water", "form": "beam", "outcome": "known"})
	row.erase("observations")
	Save.data[Book.SAVE_KEY] = [row]
	t.eq(_page(row.key).observations, [], "legacy known page has no discoveries")
	for bad: Variant in [null, "pulse_step", {"pulse_step": true}, ["bogus", 1, null, {}, "icicle_pin", ["pulse_step"]]]:
		row.observations = bad
		t.eq(_page(row.key).observations, [], "malformed or foreign reaction")
	row.observations = ["pulse_step", "junk", "pulse_step"]
	t.eq(_page(row.key).observations, ["pulse_step"], "only one validated ID")
	for state: String in ["seen", "tried"]:
		row.state = state
		t.eq(_page(row.key).observations, [], "conceal unconfirmed results")
		t.check(not Book.observe("lightning", "water", "beam", "pulse_step"), "cannot silently promote a page")
	row.state = "known"
	row.key = "lightning|water|nova"
	t.eq(Book.observations(row), [], "forged form key")


func _new_discovery(id: String, subject: String, payload: String, lab := false) -> void:
	var m := await lab_match(BOOK[id]) if lab else await duel()
	await lane(m, 6.0)
	if not lab:
		Records.attach(m.court, m.casters)
	_player(m.court.caster)
	var target := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "bolt", target.torso.global_position)
	var key := Book.key_for(subject, payload, "bolt")
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, id + " paid drawing"):
		var events: Dictionary = c.told
		t.check(_page(key).is_empty(), id + " no page while airborne")
		t.check(await until(2 * HZ, func(): return events.has("paid_off")), id + " reaches a body")
		t.check(events.get("paid_off") == target, id + " effect on the intended rival")
		await Kit.steps(self, HZ)
		_one_hit(key, [])
	await Kit.close(self, m)
	Save.reset()
	Save.load_save()
	_one_hit(key, [])
	var row := _page(key)
	if row.get("state") == "known":
		t.eq(Book.title(row), SpellNames.render(Grammar.name_parts(subject, payload, "bolt", false)), id + " named after reload")
		t.check(not Book.effect(row).is_empty(), id + " retained an effect")
		t.check(_page(Book.key_for(payload, subject, "bolt")).is_empty(), id + " reverse stays hidden")


func test_rain_veil_discovered_by_a_paid_duel_hit() -> void:
	await _new_discovery("floating_screen", "water", "levitation")


func test_globe_discovered_by_a_paid_lab_hit_without_a_recorder() -> void:
	await _new_discovery("water_globe", "levitation", "water", true)


func test_lodged_metal_counts_once_before_the_burn_ends() -> void:
	await _new_discovery("brand", "metal", "fire")


func test_rain_veil_miss_is_one_attempt_and_stays_secret() -> void:
	var m := await duel()
	await lane(m, 6.0)
	Records.attach(m.court, m.casters)
	_player(m.court.caster)
	var target := m.wizard(1).f
	var c := await cast_pair(m, BOOK.floating_screen, "bolt", target.torso.global_position + UP * 8.0)
	if t.check(is_instance_valid(c), "paid jet sent overhead"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not events.has("paid_off"), "no body contact")
	await Kit.close(self, m)
	var row := _page("water|levitation|bolt")
	if t.check(row.get("state") == "tried", "closing the court records a miss"):
		t.check(row.attempts == 1 and row.hits == 0, "one miss")
		t.check(Book.title(row) == "?" and Book.effect(row) == "", "do not spoil a missed discovery")


func test_ward_interception_does_not_reveal_the_water_globe() -> void:
	var m := await duel()
	await lane(m, 6.0)
	Records.attach(m.court, m.casters)
	_player(m.court.caster)
	var guard: CasterInput = m.inputs[1]
	guard.press(1 - guard.wand_hand())
	await Kit.steps(self, 20)
	var c := await cast_pair(m, BOOK.water_globe, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c), "paid globe launched into Ward"):
		var events: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return events.has("ward")), "the guard intercepted the globe")
		await Kit.steps(self, HZ / 2)
		t.check(not events.has("paid_off"), "guarded shot never reached a body")
	guard.unpress(1 - guard.wand_hand())
	await Kit.close(self, m)
	var row := _page("levitation|water|bolt")
	if t.check(row.get("state") == "tried", "block counts only as an attempt"):
		t.check(row.attempts == 1 and row.hits == 0 and Book.title(row) == "?", "one hidden page")


func test_a_nonhuman_lab_hit_does_not_add_a_discovery() -> void:
	var m := await lab_match(BOOK.floating_screen)
	await lane(m, 6.0)
	var c := await cast_pair(m, BOOK.floating_screen, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c), "automated test launches the pair"):
		var events: Dictionary = c.told
		t.check(not c.ev.has_meta(&"field_cast"), "nonhuman pen has no book observer")
		t.check(await until(HZ, func(): return events.has("paid_off")), "a real training hit")
	await Kit.close(self, m)
	t.check(_page("water|levitation|bolt").is_empty(), "no personal page from the automated caster")


func test_duel_leech_ordinary_hit_known_even_without_a_wound() -> void:
	var m := await duel()
	await lane(m, 6.0)
	Records.attach(m.court, m.casters)
	_player(m.court.caster)
	var c := await cast_pair(m, BOOK.leech, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.has_meta(&"field_cast"), "owned by the player's pen"):
		var told: Dictionary = c.told
		t.check(_page("life|blood|bolt").is_empty(), "empty released effects did not prematurely count a miss")
		await Kit.steps(self, 2 * HZ)
		t.check(told.has("dry") and told.has("paid_off") and not told.has("drank"), "normal body contact")
		_one_hit("life|blood|bolt", [])
	await Kit.close(self, m)


func test_late_leech_flow_does_not_recount_the_hit() -> void:
	var m := await duel()
	await lane(m, 6.0)
	Records.attach(m.court, m.casters)
	_player(m.court.caster)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.leech, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c), "a paid life and blood seed"):
		var told: Dictionary = c.told
		f.torso.bleed = 2.7
		m.wizard(0).f.blood = 82.0
		t.check(await until(2 * HZ, func(): return told.has("latched")), "attached but no flow yet")
		_one_hit("life|blood|bolt", [])
		t.check(await until(HZ, func(): return told.has("drank")), "a real drain")
		_one_hit("life|blood|bolt", ["leech_flow"])
	await Kit.close(self, m)
	_one_hit("life|blood|bolt", ["leech_flow"])


func test_paid_icicle_needs_physical_support() -> void:
	var m := await lab_match(BOOK.icicle)
	await lane(m, 8.7)
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.18, 2.94, 3.6)
	Breakable.make(m.court, "ac_low_wall", "stone", foot_of(f) + Vector3.RIGHT * 0.68,
		0.0, shape, UP * 1.47, [], {}, false)
	await Kit.steps(self, 3)
	_player(m.court.caster)
	var c := await cast_pair(m, BOOK.icicle, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c), "paid icicle in a lab without CastRecord"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("pinned")), "caught on a real wall")
		_one_hit("size|ice|bolt", ["icicle_pin"])
	await Kit.close(self, m)


func _pulse(exhaust: bool) -> void:
	var m := await lab_match(BOOK.pulse)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	Matter.current.wet_part(f.torso, 0.8)
	_player(m.court.caster)
	var c := await cast_pair(m, BOOK.pulse, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c), "a paid lightning and water arc"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("poured")), "water poured"):
			_one_hit("lightning|water|bolt", [])
			if exhaust:
				c._given[f.get_instance_id()] = c.budget
			f.teleport(told.poured, true)
			t.check(await until(HZ, func(): return told.has("wet_step")), "an actual wet boot")
			t.eq(told.has("charged_step"), not exhaust, "water alone is insufficient")
			await Kit.steps(self, HZ)
			_one_hit("lightning|water|bolt", [] if exhaust else ["pulse_step"])
	await Kit.close(self, m)


func test_pulse_repeated_current_underfoot_once() -> void:
	await _pulse(false)


func test_pulse_exhausted_arc_cannot_earn_a_note() -> void:
	await _pulse(true)


func test_other_seat_cannot_finish_my_pending_leech() -> void:
	var m := await duel()
	await lane(m, 6.0)
	Records.attach(m.court, m.casters)
	_player(m.court.caster)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var mine := await cast_pair(m, BOOK.leech, "rune", foot_of(f) + Vector3.FORWARD * 4.4)
	var rival := await rival_casts(m, BOOK.leech)
	if t.check(is_instance_valid(mine) and is_instance_valid(rival) and mine != rival, "both live casts use Life then Blood"):
		t.check(not rival.ev.has_meta(&"field_cast"), "other seat has no field observer")
		me.torso.bleed = 2.7
		var told: Dictionary = rival.told
		t.check(await until(2 * HZ, func(): return told.has("drank")), "their seed drank")
		t.check(_page("life|blood|rune").is_empty(), "my waiting rune did not earn their result")
		t.eq(_page("life|blood|bolt").get("state"), "seen", "their strike is only a sighting")
	await Kit.close(self, m)
	var page := _page("life|blood|rune")
	t.check(page.get("state") == "tried" and page.attempts == 1 and page.hits == 0, "interrupted flight counts one miss")
	t.eq(Book.observations(page), [], "no discovery on exit")


func test_course_creature_hit_and_close_are_one_attempt() -> void:
	var d := await room("alchemy_toad")
	d.set_meta("course_step", 1)
	_player(d.yard.caster)
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.leech)
	if t.check(is_instance_valid(c) and c.ev.has_meta(&"field_cast"), "a personal campaign drawing"):
		t.check(await until(2 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "a real creature injury")
	await shut(d)
	_one_hit("life|blood|bolt", [])


func _queued_step(leave: bool) -> void:
	var d := await room("alchemy_toad")
	d.set_meta("course_step", 1)
	_player(d.yard.caster)
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK.pulse)
	if t.check(is_instance_valid(c) and c.ev.has_meta(&"field_cast"), "paid story Pulse"):
		# Isolate the interval between a charge being queued and the
		# director accepting it. The duel test covers real wet-foot detection.
		var limb: VoxelPart = c.leg(a)
		if t.check(is_instance_valid(limb), "live creature contact"):
			c.jolt(a, limb, limb.global_position, Vector3.FORWARD, float(c.cfg.pulse_k), true, true)
			t.check(not c.home.room.waiting.is_empty(), "impact queued")
			t.check(_page("lightning|water|bolt").is_empty(), "no credit while queued")
			if leave:
				d.projectiles.clear()
			else:
				c.home.room.step(c.home)
				_one_hit("lightning|water|bolt", ["pulse_step"])
	await shut(d)
	var page := _page("lightning|water|bolt")
	t.eq(page.get("attempts"), 1, "one cast after leaving")
	if leave:
		t.check(page.get("state") == "tried" and Book.observations(page).is_empty(), "discarded impact earns nothing")
	else:
		_one_hit("lightning|water|bolt", ["pulse_step"])


func test_campaign_queued_step_needs_a_confirmed_landing() -> void:
	await _queued_step(false)


func test_campaign_queued_step_cancelled_by_room_exit() -> void:
	await _queued_step(true)
