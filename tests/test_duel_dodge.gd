extends Node
## The duel's dash (docs/tech/duel_core.md package B; docs/DESIGN.md "הגנה והתחמקות": זינוק): Shift through CasterInput's
## virtual controller (dodge()) throws him defense.dodge_m along his move (backwards standing) by an impulse program on his
## body; for defense.dodge_iframes_s the aimed spells pass (DuelDodge.passing, Knockback.dodge_check: R3's paths ask it), but a
## Burst still lands on a dashing wizard (HitQueue.push_area never asks); 2 charges, each back after 3 s; mid-stroke it drops
## the stroke at no mana; it keeps a charged spell; not in the air; not under ice's rune root. Headless, deterministic.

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


func _gear(c: Courtyard) -> DuelDodge:
	var w := DuelWard.attach(c.wizards[0], c.caster, c.casting.pool)
	w.fx_on = false
	return DuelDodge.attach(c.wizards[0], c.caster)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length()


func test_three_metres_along_the_move_or_back_and_the_pass_window() -> void:
	var c := _court()
	await _steps(120)
	var d := _gear(c)
	var w: Wizard = c.wizards[0]
	var f := w.f
	var ci := c.caster
	# along his move: right (the courtyard's open side lane of the spawn)
	ci.keys.d = true
	await _steps(2)
	var p0 := f.torso.global_position
	var want := ci.cam.flat_right()
	var passed := [0, 0]
	ci.dodge()
	t.check(d.dashing() and DuelDodge.passing(f) and bool(Knockback.dodge_check.call(f)), "Shift: the dash goes and aimed spells pass through him (Knockback.dodge_check)")
	ci.keys.d = false
	for i in int(round(0.6 / FRAME)):
		await get_tree().physics_frame
		if DuelDodge.passing(f):
			passed[0] += 1
		else:
			passed[1] += 1
	var moved := f.torso.global_position - p0
	var along := Vector2(moved.x, moved.z).dot(Vector2(want.x, want.z))
	print("   dash: %.2f m along the move (%.2f m flat), passing %d frames" % [along, _flat(p0, f.torso.global_position), passed[0]])
	t.check(absf(along - Tuning.f("defense.dodge_m")) <= Tuning.f("defense.dodge_m") * 0.2, "about %.0f m along his move (%.2f m)" % [Tuning.f("defense.dodge_m"), along])
	t.check(absf(passed[0] * FRAME - Tuning.f("defense.dodge_iframes_s")) <= 2.0 * FRAME, "aimed spells pass for %.2f s (%.3f s)" % [Tuning.f("defense.dodge_iframes_s"), passed[0] * FRAME])
	t.check(f.state == "stand" and f.alive, "he lands on his feet (a move of his own, never a fall)")
	# standing still: backwards
	await _secs(1.0)
	var back := -Vector3(sin(w.face_yaw), 0.0, cos(w.face_yaw))
	var p1 := f.torso.global_position
	ci.dodge()
	await _secs(0.6)
	var mv := f.torso.global_position - p1
	var bk := Vector2(mv.x, mv.z).dot(Vector2(back.x, back.z))
	t.check(absf(bk - Tuning.f("defense.dodge_m")) <= Tuning.f("defense.dodge_m") * 0.2, "standing still it goes backwards (%.2f m)" % bk)
	t.check(d.dashes.size() == 2 and d.cues.size() == 2 and d.cues[0].cue == "dash", "each dash asks its sound cue")
	await _done(c)


## A stone Bolt's body shot at `f`'s trunk from `dist` m in front of him (no gravity: straight in), its cast `cast`.
func _bolt_at(c: Courtyard, f: Fighter, cast: int, form := "bolt", dist := 1.2) -> SolidPieces.Piece:
	var target := f.torso.global_position
	var dir := Vector3(-sin(c.wizards[0].face_yaw), 0.0, -cos(c.wizards[0].face_yaw))
	return c.solid.spawn({"mat": "stone_chunk", "school": "earth", "form": form, "cast": cast, "pos": target - dir * dist,
		"vel": dir * 30.0, "size_m": 0.12, "mass_kg": 0.3, "thick_m": 0.12, "g": 0.0, "leading": "flat"})


func test_a_bolt_passes_through_during_the_window_and_meets_him_after() -> void:
	var c := _court()
	await _steps(120)
	var d := _gear(c)
	var f: Fighter = c.wizards[0].f
	var met := {}
	c.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary) -> void:
		if info.get("fighter") == f:
			met[p.cast] = true)
	# in the window: a Bolt's body and the chunk of a Burst, side by side
	c.caster.dodge()
	await _steps(2)
	t.check(DuelDodge.passing(f), "he is inside the dash's pass window")
	_bolt_at(c, f, 901, "bolt")
	_bolt_at(c, f, 902, "burst")
	await _steps(12)
	t.check(not met.has(901), "a Bolt's body passes through him during the %.2f s (R3: SolidPieces asks Knockback.dodge_check)" % Tuning.f("defense.dodge_iframes_s"))
	t.check(met.has(902), "a Burst's chunk still meets him mid-dash (aimed forms only: %s)" % [Tuning.arr("defense.dodge_pass_forms")])
	# after the window: the same Bolt meets him
	await _secs(1.0)
	t.check(not DuelDodge.passing(f) and d.dashing() == false, "the dash is over")
	_bolt_at(c, f, 903, "bolt")
	await _steps(12)
	t.check(met.has(903), "out of the window the Bolt meets him")
	await _done(c)


func test_a_burst_still_lands_on_a_dashing_wizard() -> void:
	var c := _court()
	await _steps(120)
	var d := _gear(c)
	var f: Fighter = c.wizards[0].f
	var landed := [0, 0.0]
	c.hits.landed.connect(func(_ev, who, _part, res) -> void:
		if who == f:
			landed[0] += 1
			landed[1] = float(landed[1]) + float(res.get("dmg", 0.0)))
	c.caster.dodge()
	await _steps(6)
	t.check(DuelDodge.passing(f), "he is inside the dash's pass window")
	var ev := HitEvent.new()
	ev.school = "fire"
	ev.kind = "blunt"
	ev.point = f.torso.global_position + Vector3(0.0, -0.3, 0.6)
	ev.radius_m = 3.0
	ev.velocity = Vector3(0, 0, 12.0)
	ev.mass_kg = 5.0
	var n := c.hits.push_area(ev, f)
	await _steps(8)
	t.check(n > 0 and landed[0] > 0 and float(landed[1]) > 0.0, "a Burst still hits him mid-dash (%d blows, %.1f dmg): a dash answers aimed spells only" % [landed[0], landed[1]])
	var pushed := false
	for r: Dictionary in c.knock.record:
		if is_same(r.f, f) and bool(r.get("blast", false)):
			pushed = true
	t.check(pushed, "and its blast pushes him")
	await _done(c)


func test_two_charges_three_seconds_each() -> void:
	var c := _court()
	await _steps(120)
	var d := _gear(c)
	var ci := c.caster
	t.check(d.state().charges == 2 and d.state().max == 2, "two charges")
	ci.dodge()
	await _secs(0.7)
	ci.dodge()
	await _secs(0.7)
	t.check(d.state().charges == 0 and (d.state().refill as Array).size() == 2, "both spent")
	t.check(not d.dodge(Vector3.RIGHT), "a third does not go")
	var r0: float = (d.state().refill as Array)[0]
	t.check(r0 > 0.0 and r0 < 1.0, "the first refills (%.2f)" % r0)
	await _secs(Tuning.f("defense.dodge_recharge_s") - 1.4 + 0.05)
	t.check(d.state().charges == 1, "one back %.0f s after it was spent" % Tuning.f("defense.dodge_recharge_s"))
	await _secs(Tuning.f("defense.dodge_recharge_s"))
	t.check(d.state().charges == 2, "the second %.0f s after that" % Tuning.f("defense.dodge_recharge_s"))
	await _done(c)


func test_mid_stroke_it_drops_the_stroke_free_and_keeps_a_charge() -> void:
	var c := _court()
	await _steps(120)
	var d := _gear(c)
	var ci := c.caster
	var p := c.casting.pool
	ci.press(ci.wand_hand())
	for i in 30:
		ci.look(Vector2(4.0, 3.0))
		await get_tree().physics_frame
	t.check(ci.drawing, "a stroke is being drawn")
	var m0 := p.mana
	ci.dodge()
	await _steps(2)
	t.check(not ci.drawing and c.casting.last_cancel.get("reason", "") == "dodge", "the dash drops the stroke")
	t.check(float(c.casting.last_cancel.get("mana_lost", -1.0)) == 0.0 and p.mana >= m0 - 1e-6, "at no mana (%.2f -> %.2f)" % [m0, p.mana])
	ci.unpress(ci.wand_hand())
	# a charged spell is kept, its time running on (package A's charge: the dash never touches it)
	await _secs(0.8)
	var ch := ChargedSpell.new()
	ch.school = "fire"
	ch.form = "bolt"
	ch.t0 = c.casting.clock
	c.casting.charge = ch
	t.check(ci.dodge_pressed.get_connections().size() > 0 and d.dodge(Vector3.RIGHT), "a dash with a charged spell goes")
	await _steps(4)
	t.check(c.casting.charge == ch, "the charged spell is kept")
	c.casting.charge = null
	await _done(c)


func test_not_in_the_air_not_down_not_under_ice_root() -> void:
	var c := _court()
	await _steps(120)
	var d := _gear(c)
	var w: Wizard = c.wizards[0]
	var f := w.f
	var ci := c.caster
	ci.jump()
	await _steps(3)
	t.check(d.jumps == 1 and w.airborne(), "Space: he jumps (Wizard.jump)")
	t.check(not d.dodge(Vector3.RIGHT) and d.state().charges == 2, "no dash in the air")
	await _secs(1.5)
	t.check(not w.airborne() and f.state == "stand", "landed")
	# ice's rune root takes his dodge (data/runes.json statuses: takes "dodge")
	var sid := ""
	var st: Dictionary = RuneTrap.data().statuses
	for k: String in st:
		if ((st[k] as Dictionary).get("takes", []) as Array).has("dodge"):
			sid = k
	t.check(sid != "", "a rune status takes the dodge (%s)" % sid)
	RuneTrap._status[f.get_instance_id()] = {sid: RuneTrap.clock() + 5.0}
	t.check(RuneTrap.takes(f).has("dodge") and not d.dodge(Vector3.RIGHT), "rooted by ice: no dash")
	t.check(not w.jump(), "and no jump")
	RuneTrap.reset()
	t.check(d.dodge(Vector3.RIGHT), "free again, he dashes")
	await _secs(1.0)
	f.fall(2.0)
	await _steps(4)
	t.check(f.state != "stand" and not d.dodge(Vector3.RIGHT), "down, no dash")
	await _done(c)



func test_a_beam_looks_past_a_dash() -> void:
	var c := _court()
	await _steps(60)
	_gear(c)
	var f: Fighter = c.wizards[0].f
	var at := f.torso.global_position
	var from := at + c.magister.flat_forward() * 2.0
	t.check(SpellPhysics.beam_contact(from, at).get("fighter") == f, "uncovered torso")
	c.caster.dodge()
	t.check(DuelDodge.passing(f), "the dash is active")
	t.check(SpellPhysics.beam_contact(from, at).get("fighter") != f, "the beam sees past him")
	await _done(c)


## Straight at a wall, at a slant and into a corner: he stops before it or goes on along it, and walks away from it afterwards.
## Every map and every kind of wall: tests/dash_walls.gd.
func test_a_wall_stops_the_dash_and_lets_him_go() -> void:
	var c := _court()
	await _steps(120)
	var d := _gear(c)
	var f: Fighter = c.wizards[0].f
	var bound := c.ward
	var keep := Tuning.f("defense.dodge_wall_m")
	for row: Array in [["straight", Vector3(3.0, 1.0, bound.z1 - 1.4), Vector3(0, 0, 1), Vector3(0, 0, -1)],
			["at a slant", Vector3(3.0, 1.0, bound.z1 - 1.4), Vector3(0.7, 0, 0.7), Vector3(0, 0, -1)],
			["into the corner", Vector3(bound.x1 - 1.4, 1.0, bound.z1 - 1.4), Vector3(0.6, 0, 0.8), Vector3(-0.7, 0, -0.7)]]:
		f.teleport(row[1])
		await _steps(60)
		for i in 2:
			d.charges = 2
			d.dodge(row[2])
			await _steps(1)
			t.check(not d.wizard.dash_v.is_zero_approx(), "%s: he is in his dash" % row[0])
			await _steps(41)
		var p: Vector3 = f.torso.global_position
		t.check(p.x < bound.x1 - keep * 0.5 and p.z < bound.z1 - keep * 0.5, "%s: he stays in the arena (%.2f and %.2f m off)" % [row[0], bound.x1 - p.x, bound.z1 - p.z])
		t.check(f.state == "stand", "%s: on his feet" % row[0])
		c.caster.cam.yaw = atan2(row[3].x, row[3].z)
		c.caster.keys.w = true
		await _secs(1.0)
		c.caster.keys.w = false
		t.check((f.torso.global_position - p).dot(row[3]) > 0.6, "%s: he walks away (%.2f m)" % [row[0], (f.torso.global_position - p).dot(row[3])])
	await _done(c)
