extends Node
## The duel's Ward (docs/tech/duel_core.md package B; docs/DESIGN.md "הגנה והתחמקות"): DuelWard on the courtyard's player
## wizard, raised by the EMPTY hand's button through CasterInput's virtual controller (press / unpress), the way a bot or the
## mouse raises it. Durability 100, every spell from the front charged through take() (the one owner: Knockback.ward_take),
## broken 2.5 s with the hand's recoil, 20/s back lowered, no mana refill and walk 0.7 held, no stroke while held, none in the
## air, the push through it halved from the front only (Knockback.ward_check: a real bolt's push through HitQueue), a Burst
## and a Beam from the front charged to the pane (area_take / beam_take: R8's helpers), sealed in the final test, and the
## hooks pointing at the new Wards on a second court. Headless, deterministic.

var t

const FRAME := 1.0 / 120.0


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _steps(int(round(s / FRAME)))


func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	c.casting.show_placeholder = false
	return c


func _done(c: Courtyard) -> void:
	if c.caster != null and c.caster.drawing:
		c.caster.cancel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DuelWard.remove_hooks()
	c.queue_free()
	Physique.forced = ""
	await _steps(2)


## His Ward and his dash (the duel attaches both: DuelDodge carries Space's jump).
func _ward(c: Courtyard) -> DuelWard:
	var d := DuelWard.attach(c.wizards[0], c.caster, c.casting.pool)
	d.fx_on = false
	DuelDodge.attach(c.wizards[0], c.caster)
	return d


## The empty hand (the one without the wand).
func _empty(c: Courtyard) -> int:
	return 1 - c.caster.wand_hand()


func _near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps


## A bolt of `J` N s of fire on his trunk, flying along `dir` (a HitEvent through the real HitQueue -> SpellHits ->
## Knockback path, as test_ordan_knockback builds them).
func _bolt(c: Courtyard, f: Fighter, J: float, dir: Vector3) -> HitEvent:
	var ev := HitEvent.new()
	ev.school = "fire"
	ev.kind = "blunt"
	ev.velocity = dir * 22.0
	ev.mass_kg = J / 22.0
	ev.point = f.torso.global_position - dir * (maxf(f.torso.half_ext.x, f.torso.half_ext.z) + 0.01)
	c.hits.push(ev, f, f.torso)
	return ev


func _last_push(c: Courtyard, f: Fighter) -> Dictionary:
	for i in range(c.knock.record.size() - 1, -1, -1):
		if is_same(c.knock.record[i].f, f):
			return c.knock.record[i]
	return {}


func test_raised_by_the_empty_hand_no_refill_slow_walk_no_stroke_and_lowered() -> void:
	var c := _court()
	await _steps(60)
	var d := _ward(c)
	var ci := c.caster
	var p := c.casting.pool
	t.check(_near(d.hp, Tuning.f("defense.ward_durability")) and not d.up, "it starts whole (%.0f) and down" % d.hp)
	ci.press(_empty(c))
	await _steps(2)
	t.check(d.up and DuelWard.held(c.wizards[0]) and p.ward_up, "the empty hand's button raises it")
	t.check(_near(float(ci.walk_mods.get("ward", 1.0)), Tuning.f("defense.ward_walk"), 1e-6), "walk x %.2f while held" % float(ci.walk_mods.get("ward", 1.0)))
	ci.keys.w = true
	await _steps(2)
	t.check(_near(c.wizards[0].move_world.length(), Tuning.f("defense.ward_walk"), 0.02), "his walk is %.2f of his pace" % c.wizards[0].move_world.length())
	ci.keys.w = false
	# no mana refill while held
	p.mana = 40.0
	p.last_cast_time = p.time - 10.0
	await _secs(1.0)
	t.check(_near(p.mana, 40.0, 1e-4), "no mana refill while held (%.2f)" % p.mana)
	# no stroke while held, and the wand stays in its hand (J)
	ci.press(ci.wand_hand())
	await _steps(2)
	t.check(not ci.drawing, "the wand's button begins no stroke while the Ward is up")
	ci.unpress(ci.wand_hand())
	t.check(not ci.swap_hand(), "J does nothing while the Ward is up")
	# lowered: the refill comes back
	ci.unpress(_empty(c))
	await _steps(2)
	t.check(not d.up and not p.ward_up and not ci.walk_mods.has("ward"), "the button up lowers it")
	await _secs(1.0)
	t.check(p.mana > 40.0 + 0.5 * Tuning.f("mana.regen_per_s"), "lowered, mana refills (%.2f)" % p.mana)
	# not mid-stroke: the empty hand's press while drawing raises nothing
	ci.press(ci.wand_hand())
	await _steps(2)
	t.check(ci.drawing, "a stroke begins with the Ward down")
	d.press(true)   # (as if the empty hand's button reached it mid-stroke)
	await _steps(3)
	t.check(not d.up, "no Ward mid-stroke")
	ci.cancel("held")
	d.press(false)
	# not in the air: a jump lowers it and it does not rise until he lands
	await _steps(30)
	ci.press(_empty(c))
	await _steps(2)
	t.check(d.up, "raised again")
	ci.jump()
	await _steps(2)
	var lowered_in_air := not d.up
	var airborne := false
	for i in 60:
		await get_tree().physics_frame
		if c.wizards[0].airborne():
			airborne = true
			if d.up:
				lowered_in_air = false
	t.check(airborne and lowered_in_air, "a jump lowers it and it stays down in the air (airborne seen: %s)" % airborne)
	await _secs(1.5)
	t.check(d.up, "landed with the button still down, it rises again")
	await _done(c)


func test_durability_cracks_break_at_once_broken_time_and_regen() -> void:
	var c := _court()
	await _steps(60)
	var d := _ward(c)
	var f: Fighter = c.wizards[0].f
	var seen := []
	d.struck.connect(func(_w, _at, cost: float, hp_left: float) -> void: seen.append([cost, hp_left]))
	var broke := [0]
	d.broken.connect(func(_w) -> void: broke[0] += 1)
	t.check(DuelWard.take(f, 30.0, f.torso.global_position, "fire") < 0.0, "a Ward that is down takes nothing (-1: the spell meets him)")
	c.caster.press(_empty(c))
	await _steps(2)
	var dmg: Array = Tuning.arr("defense.ward_bolt_damage")
	var plain := lerpf(float(dmg[0]), float(dmg[1]), 0.5)
	var left := float(Knockback.ward_take.call(f, plain, f.torso.global_position, "fire"))
	t.check(Knockback.ward_take.is_valid() and _near(left, Tuning.f("defense.ward_durability") - plain, 1e-4) and _near(d.hp, left, 1e-6), "a plain bolt's %.0f through Knockback.ward_take: %.0f left (the Ward's one owner)" % [plain, left])
	t.check(seen.size() == 1 and _near(float(seen[0][0]), plain, 1e-6), "struck is told the cost")
	t.check(d.cues.any(func(q): return q.cue == "ward_crack_1"), "below %.0f%% the first crack's cue" % (float(Tuning.arr("defense.ward_crack_frac")[0]) * 100.0))
	# a great charged spell breaks it at once (its cost >= what is left)
	DuelWard.take(f, Tuning.f("defense.ward_durability"), f.torso.global_position, "earth")
	t.check(broke[0] == 1 and not d.up and d.hp <= 0.0 and d.need_press, "a great charged spell breaks it at once")
	t.check(d.cues.any(func(q): return q.cue == "ward_break"), "the break's cue")
	t.check(_near(float(d.state().broken_left_s), Tuning.f("defense.ward_broken_s"), 0.02), "no Ward for %.1f s" % float(d.state().broken_left_s))
	# held through the broken time: it does not come back by itself, nor with a fresh press before the time is out
	c.caster.unpress(_empty(c))
	await _steps(2)
	c.caster.press(_empty(c))
	await _secs(Tuning.f("defense.ward_broken_s") - 0.2)
	t.check(not d.up, "pressed again inside the broken time: still no Ward")
	t.check(d.hp <= 0.0, "nothing comes back inside the broken time (%.1f)" % d.hp)
	await _secs(0.4)
	t.check(not d.up, "the press that came during the broken time is spent (the hand recoiled)")
	t.check(d.hp > 0.0, "after it, lowered, it refills (%.1f)" % d.hp)
	c.caster.unpress(_empty(c))
	await _steps(2)
	var h0 := d.hp
	await _secs(1.0)
	t.check(_near(d.hp - h0, Tuning.f("defense.ward_regen_per_s"), 0.5), "lowered it refills %.1f/s" % (d.hp - h0))
	c.caster.press(_empty(c))
	await _steps(2)
	t.check(d.up, "after the broken time a fresh press raises it")
	var h1 := d.hp
	await _secs(1.0)
	t.check(_near(d.hp, h1, 1e-6), "held, it does not refill")
	await _done(c)


func test_the_front_takes_the_push_at_half_the_side_and_behind_pass() -> void:
	var c := _court()
	await _steps(120)
	var d := _ward(c)
	var f: Fighter = c.wizards[0].f
	var fwd := d.facing()
	var right := fwd.cross(Vector3.UP).normalized()
	t.check(d.covers_dir(-fwd) and d.covers_dir((-fwd + right * 0.5).normalized()), "a spell coming from in front (and 27 deg off) meets the pane")
	t.check(not d.covers_dir(right) and not d.covers_dir(fwd), "from the side or behind it passes (\"פגיעה מאחור או מהצד עוברת\")")
	var out := {}
	for k in ["open", "front", "behind"]:
		if k != "open":
			c.caster.press(_empty(c))
		await _steps(2)
		_bolt(c, f, 31.0, fwd if k == "behind" else -fwd)
		await _steps(3)
		out[k] = _last_push(c, f)
		c.caster.unpress(_empty(c))
		await _secs(2.5)
	t.check(not out.open.is_empty() and not out.front.is_empty() and not out.behind.is_empty(), "every bolt pushed him")
	if not out.open.is_empty() and not out.front.is_empty() and not out.behind.is_empty():
		t.check(is_equal_approx(float(out.front.dv), float(out.open.dv) * Tuning.f("defense.ward_push")), "from the front the Ward lets half the push through (%.3f vs %.3f)" % [out.front.dv, out.open.dv])
		t.check(is_equal_approx(float(out.behind.dv), float(out.open.dv)), "from behind it passes whole (%.3f)" % out.behind.dv)
	t.check(f.state == "stand", "he is on his feet")
	# a rune's burst from below: the Ward counts only aimed down
	c.caster.press(_empty(c))
	await _steps(2)
	c.magister.pitch = deg_to_rad(-60.0)
	t.check(_near(Knockback.rune_ward_k(f), Tuning.f("defense.ward_push"), 1e-6), "aimed down at a rune, the Ward halves its push")
	c.magister.pitch = 0.0
	t.check(_near(Knockback.rune_ward_k(f), 1.0, 1e-6), "level, it does not")
	await _done(c)


func test_a_burst_and_a_held_beam_from_the_front_charge_the_pane() -> void:
	var c := _court()
	await _steps(60)
	var d := _ward(c)
	var f: Fighter = c.wizards[0].f
	var fwd := d.facing()
	var tor := f.torso.global_position
	c.caster.press(_empty(c))
	await _steps(2)
	# a Burst centred in front: the pane takes it (the body none: the R8 call site sends it to the pane)
	t.check(DuelWard.area_take(f, tor + fwd * 1.5, 0.8, 1.0, "fire"), "a Burst from the front is taken by the pane")
	t.check(_near(Tuning.f("defense.ward_durability") - d.hp, Tuning.f("defense.ward_area_cost") * 0.8, 1e-4), "at defense.ward_area_cost x its share (%.1f)" % (Tuning.f("defense.ward_durability") - d.hp))
	var hp0 := d.hp
	t.check(not DuelWard.area_take(f, tor - fwd * 1.5, 0.8, 1.0, "fire") and _near(d.hp, hp0), "a Burst from behind lands on him (the pane takes nothing)")
	t.check(not DuelWard.beam_take(f, tor - fwd * 6.0, FRAME, 1.0, tor, "fire"), "a Beam from behind reaches him")
	# a Beam held on the pane drains it, then breaks it
	var windows := 0
	var from := tor + fwd * 8.0
	while d.up and windows < 2000:
		DuelWard.beam_take(f, from, FRAME, 1.0, tor + fwd * 0.5, "fire")
		windows += 1
		await get_tree().physics_frame
	var held_s := windows * FRAME
	t.check(not d.up and d.hp <= 0.0, "a held Beam breaks it")
	t.check(_near(held_s, hp0 / Tuning.f("defense.ward_beam_cost_per_s"), 0.05), "after %.2f s (%.0f at %.0f/s)" % [held_s, hp0, Tuning.f("defense.ward_beam_cost_per_s")])
	t.check(not DuelWard.beam_take(f, from, FRAME, 1.0, tor, "fire"), "broken, the stream reaches him")
	await _done(c)


func test_sealed_in_the_final_test_and_hooks_follow_the_new_court() -> void:
	var c := _court()
	await _steps(60)
	var d := _ward(c)
	var old_f: Fighter = c.wizards[0].f
	c.caster.press(_empty(c))
	await _steps(2)
	d.seal(true)
	await _steps(2)
	t.check(not d.up and d.state().sealed, "the final test seals it: lowered")
	c.caster.unpress(_empty(c))
	await _steps(2)
	c.caster.press(_empty(c))
	await _secs(0.5)
	t.check(not d.up, "and never raised again this round")
	t.check(DuelWard.of_fighter(old_f) == d and DuelWard.by_fighter.size() == 1, "one Ward known, his")
	# a new court (the round's rebuild: the old one freed first, then the new one built)
	c.queue_free()
	await _steps(2)
	var c2 := _court()
	await _steps(30)
	var d2 := DuelWard.attach(c2.wizards[0], c2.caster, c2.casting.pool)
	d2.fx_on = false
	DuelWard.install_hooks()
	var f2: Fighter = c2.wizards[0].f
	t.check(DuelWard.by_fighter.size() == 1 and DuelWard.of_fighter(f2) == d2, "the old Ward is forgotten, the new one known (%d)" % DuelWard.by_fighter.size())
	c2.caster.press(1 - c2.caster.wand_hand())
	await _steps(2)
	var left := float(Knockback.ward_take.call(f2, 10.0, f2.torso.global_position, "ice"))
	t.check(_near(left, d2.hp) and _near(d2.hp, Tuning.f("defense.ward_durability") - 10.0), "Knockback.ward_take charges the new court's Ward (%.0f)" % left)
	t.check(bool(Knockback.ward_check.call(f2, -d2.facing())), "Knockback.ward_check answers for it")
	t.check(Knockback.dodge_check.is_valid() and not bool(Knockback.dodge_check.call(f2)), "the dash's hook is installed too (no dash: nothing passes)")
	await _done(c2)



func test_live_contacts_share_one_durability_pool() -> void:
	var c := _court()
	await _steps(60)
	var d := _ward(c)
	var spells := DuelSpells.attach(c)
	var f: Fighter = c.wizards[0].f
	var at := f.torso.global_position
	var from := at + d.facing() * 2.0
	c.caster.press(_empty(c))
	await _steps(2)
	var hp0 := d.hp
	var contact := SpellPhysics.beam_contact(from, at)
	t.check(contact.get("ward", false), "Beam stops at the Ward")
	var window := SpellContact.t("beam_agg_s")
	var beam := SpellPhysics.beam_window(81, "fire", 12.0, window, 20.0, contact, {}, false, 1.5)
	t.check(beam.get("ward", false) and not beam.get("body", false), "Beam hits the pane only")
	t.check(_near(hp0 - d.hp, 1.5 * window * Tuning.f("defense.ward_beam_cost_per_s")), "charged Beam window")
	var ev := CastEvent.new()
	ev.spec = SpellSpec.new()
	ev.spec.form = "burst"
	ev.spec.subject = "fire"
	ev.caster = c.wizards[1]
	spells._area(ev, f, from, at, from.direction_to(at), 2.0, 3.0)
	t.eq(d.strikes.size(), 2, "the Burst went to the same pane")
	SpellPhysics.bolt({"school": "earth", "from": from, "to": at, "cast": 82})
	await _steps(40)
	t.eq(d.strikes.size(), 3, "the real Bolt charged that Ward once")
	t.check(SpellPhysics.current.ward_hp.is_empty(), "no second durability pool")
	await _done(c)
