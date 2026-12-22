extends "res://tests/duel_a_kit.gd"
## Atlas only. The headless room does not build the canvas, so call the
## same HUD observer and its physics tick directly.
const Coach := preload("res://scripts/creatures/atlas_coach.gd")
const DT := 1.0 / 120.0


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("rune_snake"), true, false, AcademySession.saved_look())
	d.caster.draw_then_aim = true
	d.set_meta("course_step", 13)
	d.set_meta("story_beat", 12)
	for i in 4:
		await get_tree().physics_frame
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await frames(2)
	Physique.forced = ""


func _event(d: CreatureDirector) -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = d.wizard
	ev.stroke = StrokeSynth.new(71001).draw({"symbol":"M", "ending":"bolt", "noise":0.0,
			"size":0.25, "hz":120, "screen":Vector2(1600,900)})
	ev.result = d.caster.recognizer.recognize(ev.stroke, {"symbols":["M"]})
	ev.spec = Grammar.compose(ev.result, CastContext.new())
	ev.tip = d.hand()
	ev.aim_dir = Vector3.DOWN
	ev.lock_point = ev.tip + Vector3.DOWN * 2.0
	return ev


func test_only_the_story_snake_can_attach() -> void:
	var d := await _room()
	d.remove_meta("story_beat")
	t.check(Coach.attach(d) == null, "a standalone bestiary trial never attaches coaching")
	d.set_meta("story_beat", 11)
	t.check(Coach.attach(d) == null, "the adjacent lift puzzle stays independent")
	d.set_meta("story_beat", 12)
	d.activity = "expert"
	t.check(Coach.attach(d) == null, "expert hazards remain independent")
	d.activity = "lift"
	t.check(Coach.attach(d) == null, "puzzle exclusion also holds with a stale beat")
	t.check(not d.projectiles.bolt_observer.is_valid(), "no observer escaped those guards")
	d.activity = ""
	var cue := Coach.attach(d) as Coach
	cue.update()
	t.eq(cue.lesson("ordinary").goal, "ordinary", "first attempt keeps the original lesson")
	t.eq(cue.counter, "water", "the original bronze head answers to the first stone")
	d.remove_meta("course_step")
	cue.update()
	t.check(cue.lesson("ordinary").is_empty() and not cue.point.is_finite(), "no guidance outside the course")
	await _close(d)


func test_only_resolved_player_bolts_prompt_a_single_freeze_hint() -> void:
	var d := await _room()
	var cue := Coach.attach(d) as Coach
	var a := d.active[0]
	var ev := _event(d)
	t.check(ev.spec.form == "bolt" and ev.spec.quality == RecognitionResult.Quality.CLEAN, "clean drawn Bolt")
	d.projectiles.hostile_from(a, a.pos(), "earth", a.pos() + Vector3.DOWN * 3.0)
	var echo := _event(d)
	echo.result.echo = true
	d.projectiles.launch(echo)
	for i in 90:
		d.projectiles.advance(DT)
	cue.update()
	t.eq(cue.misses, 0, "enemy projectiles and Echoes are ignored")
	for n in 2:
		d.projectiles.launch(_event(d))
		d.projectiles.advance(DT)
		cue.update()
		t.eq(cue.misses, n, "a Bolt in flight is not a miss")
		t.eq(cue.phase, "answer", "no early interruption")
		for i in 90:
			d.projectiles.advance(DT)
		cue.update()
		t.eq(cue.misses, n + 1, "one floor strike counts once")
	t.eq(cue.phase, "ice", "two terminal misses suggest Ice")
	t.eq(cue.lesson("ordinary").school, "ice", "the demonstration follows the suggestion")
	t.eq(cue.counter, "water", "the puzzle solution itself did not change")
	d.clock += 8.0
	d.projectiles.launch(ev)
	for i in 90:
		d.projectiles.advance(DT)
	cue.update()
	t.eq(cue.phase, "answer", "the suggestion expires and does not loop")
	await _close(d)


func test_the_opening_tracks_real_ice_knock_and_brain_time() -> void:
	var d := await _room()
	var cue := Coach.attach(d) as Coach
	var a := d.active[0]
	d.impact(a, "ice", "bolt", 0.2, a.part_target("head"), Vector3.RIGHT, "", "head", 25)
	for i in 90:
		await get_tree().physics_frame
		if Coach.frozen(a) > 0.0:
			break
	cue.update()
	t.check(Coach.frozen(a) > 0.0 and cue.phase == "opening", "an actual Ice impact freezes the active brain")
	t.eq(cue.lesson("ordinary").school, "water", "the answer replaces the freeze instruction immediately")
	t.check(a.part_at(cue.point) in ["head", "jaw"], "the cue follows an answerable posed part")
	var brain := a.brain as RuneSnakeBrain
	d.clock += 3.0
	cue.update()
	t.eq(cue.phase, "opening", "director time cannot prematurely end an opening")
	brain.clock += 2.1
	cue.update()
	t.eq(cue.phase, "answer", "the real status expiration clears the cue")
	await _close(d)


func test_split_charge_and_frost_track_the_correct_surviving_head() -> void:
	var d := await _room()
	var cue := Coach.attach(d) as Coach
	var first := d.active[0]
	cue.update()
	d.impact(first, "air", "bolt", 0.2, first.part_target("stone_psychic"), Vector3.RIGHT, "", "stone_psychic", 81)
	if not t.eq(d.active.size(), 2, "the physical chain split"):
		await _close(d)
		return
	var tail := d.active[1]
	cue.update()
	t.check(cue.target == first and cue.phase == "split", "the first answer remains stable through the split")
	var brain := tail.brain as RuneSnakeBrain
	brain.on_knock({"tier":KnockbackModel.ROCK,"school":"ice"})
	cue.update()
	t.check(cue.phase == "opening" and cue.target == tail, "the frozen half gets the opening")
	t.eq(cue.counter, "fire", "the tail now leads with an Ice stone")
	t.eq(tail.part_at(cue.point), "stone_ice", "the new leading stone is the target")
	var charge := ChargedSpell.new()
	charge.form = "bolt"
	charge.school = "water"
	d.caster.charge = charge
	cue.update()
	t.check(cue.target == first and cue.counter == "water" and cue.phase == "split", "a matching charged answer selects its own head")
	d.caster.charge = null
	cue.update()
	d.impact(tail, "fire", "bolt", 0.2, cue.point, Vector3.RIGHT, "", "stone_ice", 82)
	cue.update()
	t.check(cue.target == first and cue.counter == "water" and cue.phase == "answer", "no stale cue for the defeated half")
	await _close(d)


func test_repeated_non_bolt_endings_do_not_count_as_misses() -> void:
	var d := await _room()
	var cue := Coach.attach(d) as Coach
	for i in 2:
		var ev := _event(d)
		ev.spec.subject = "water"
		ev.spec.form = "mark"
		d.last_cast = ev
		cue.update()
		cue.update()
		t.eq(cue.phase, "answer" if i == 0 else "ending", "the same cast cannot count twice")
	t.eq(cue.misses, 0, "a bad ending is not an aim error")
	d.last_cast = _event(d)
	cue.update()
	t.eq(cue.phase, "answer", "a straight ending immediately clears the correction")
	await _close(d)


func test_practice_endings_in_a_story_fight_are_never_silent_paid_spells() -> void:
	var d := await _room()
	var slate := preload("res://scripts/ordan/book/lab_slate.gd")
	var cs := d.caster
	# draw() feeds 120 Hz samples. Stamp them on that same simulation clock,
	# even when the host is rendering another match or running ahead of real time.
	d.yard.caster.frame_clock = true
	var hand := d.yard.caster.wand_hand()
	for i in slate.ENDING.size():
		d.last_unavailable = null
		await draw(d.yard, slate.example(i), hand)
		var ev := d.last_unavailable
		if t.check(ev != null, "rejected at release " + slate.ENDING[i]):
			t.eq(ev.spec.form, slate.ENDING[i], "the notice identifies the form")
			t.eq(ev.mana_before, ev.mana_after, "no cost for a form with no matching action")
			t.check(not d.status.is_empty() and cs.charge == null, "notice instead of empty charge")
			t.check(not cs.form_allowed(ev.spec.form,ev.result), "not offered in this room")
			t.check(cs.ctx.last_result == null and cs.events.is_empty(), "no fake cast or Echo")
		await frames(12)
	await _close(d)
