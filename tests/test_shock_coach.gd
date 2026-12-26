extends "res://tests/duel_a_kit.gd"
## Replay the on-screen nib through the real, unrestricted trial reader.
const Coach := preload("res://scripts/creatures/trial_view.gd")


func test_brief_pause_is_separate_from_dot_combo_and_beam() -> void:
	var pause := Coach.SHOCK_FLICK - Coach.SHOCK_STOP
	t.check(pause > 0 and pause < Tuning.f("casting.dot_pause_min_s") and pause < Tuning.f("casting.comma_pause_s"), "a short stop")
	t.check(Coach.SHOCK_HOLD > Tuning.f("casting.beam_hold_s"), "a separate hold after the flick")
	var combo := {"school":"lightning", "payload":"water", "bolt":true, "combo":true}
	t.check(not Coach.single_shock(combo), "first glyph still waits for a comma")
	t.eq(Coach.controls(combo,false,true,false,false), Loc.t("Draw %s. Hold until the ring fills. Draw %s, flick up and left, then release.") % [Loc.t("Lightning"),Loc.t("Water")], "existing combo stays intact")
	var bolt := {"school":"lightning", "bolt":true}
	t.eq(Coach.controls(bolt,true,true,true,false), Loc.t("Aim now. Click the %s mouse button to fire.") % Loc.t("right"), "charged and swapped")
	t.eq(Coach.controls(bolt,false,true,false,true), Loc.t("Lower your Ward to cast."), "Ward takes priority")


func _open(room: String) -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("mirror_shard"), true, false, AcademySession.saved_look(), room)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	d.set_meta("course_step", 1)
	await frames(18)
	return d


func _trace(d: CreatureDirector, beam: bool) -> bool:
	for i in 3:
		d.mystery.ask()          # the drawing demonstration belongs to the third hint
	var plan: Dictionary = d.mystery.lesson()
	t.check(Coach.single_shock(plan), "the instrument asks for Lightning")
	if beam:                     # any form answers the rod; the hint itself shows the bolt
		plan.erase("bolt")
		plan.beam = true
	var how := Loc.t("Draw Z. Pause briefly, then flick up and right. Hold still until the ring fills, then release.") if beam else Loc.t("Draw Z. Pause briefly at the bottom right. Flick up and right and release immediately.")
	t.eq(Coach.controls(plan,false,true,false,false), how, "the displayed instruction follows the nib")
	var line := Coach.icon_line(GlyphShapes.build(d.glyph("lightning")))
	var corner := Coach.shock_nib(line, Coach.SHOCK_STOP)
	var tip := Coach.shock_nib(line, Coach.SHOCK_TIP)
	t.eq(corner, line[-1], "pause on the lower-right corner")
	t.eq(Coach.shock_nib(line, Coach.SHOCK_FLICK), corner, "the pen holds still")
	t.check(tip.x > corner.x and tip.y < corner.y, "the flick leaves the Z, away from the hourglass")
	var pen := d.yard.caster
	pen.begin(pen.wand_hand())
	var start := pen.pen
	var unit := get_viewport().get_visible_rect().size.y * 0.22 / 42.0
	var release := Coach.SHOCK_TIP + (Coach.SHOCK_HOLD if beam else 0.0)
	while pen.drawing and pen.stroke_time() < release:
		await get_tree().physics_frame
		if pen.drawing:
			var point := start + (Coach.shock_nib(line, pen.stroke_time()) - line[0]) * unit
			# A stationary mouse sends no motion events.
			if not pen.pen.is_equal_approx(point):
				pen.pen_to(point)
	pen.release()
	if not t.check(pen.charged(), "the shown Z leaves a spell on the wand"):
		return false
	var spell := d.caster.charge.ev.spec
	return t.check(spell.subject == "lightning" and spell.payload == "" and spell.copies == 1 \
		and spell.form == ("beam" if beam else "bolt"), "one clean Lightning ending, got " + spell.name)


func test_animated_z_bolt_wakes_the_dial() -> void:
	var d := await _open("frost")
	d.mystery.fill = "wet"        # the channel is bridged; test_puzzles_early answers the whole room
	if await _trace(d, false):
		t.check(d.caster.charge.ev.spec.name.ends_with("Shock Lance"), "the demonstrated bolt is a Shock Lance")
		d.caster.fire({"point":d.mystery.ROD})
		await frames(110)
		t.check(d.mystery.completed >= 0, "the real projectile wakes the dial")
	done(d.yard)
	await frames(2)


func test_animated_z_beam_keeps_its_final_hold() -> void:
	var d := await _open("frost")
	d.mystery.fill = "wet"
	await _trace(d, true)
	done(d.yard)
	await frames(2)
