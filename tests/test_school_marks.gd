extends "res://tests/duel_a_kit.gd"
const Marks := preload("res://scripts/duel/school_marks.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const LAB := {"mode":"bot", "party":true, "school_lab":true, "probe":true,
	"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["M"]}


func _stroke(symbol: String, ending: String) -> Stroke:
	return StrokeSynth.new(12).draw({"symbol":symbol, "ending":ending, "noise":0.0,
		"size":0.23, "speed":1.2, "tick_side":1, "tick_pause_s":0.23, "events":true})


func _lab() -> DuelMatch:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "school lab open")
	await Kit.steps(self, 47)
	return m


func _event(m: DuelMatch, symbol: String, ending: String, origin: Vector3, target: Vector3) -> CastEvent:
	var cs: Caster = m.casters[0]
	var st := _stroke(symbol, ending)
	var read := cs.recognizer.recognize(st, {"symbols":[symbol]})
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	var e := CastEvent.new()
	e.spec = Grammar.compose(read, ctx)
	e.result = read
	e.stroke = st
	e.slot = 0
	e.caster = m.wizard(0)
	e.tip = origin
	e.lock_point = target
	e.aim_dir = origin.direction_to(target)
	t.eq([e.spec.subject, e.spec.form, e.spec.quality], [GlyphBank.school_of(symbol), ending, RecognitionResult.Quality.CLEAN], "clean drawn test spell")
	return e


func _fire(m: DuelMatch, symbol: String, form: String, target: Vector3) -> SpellFx:
	var ward := DuelWard.of(m.wizard(1))
	var e := _event(m, symbol, form, target + ward.facing() * 2.1, target)
	return (m.court.get_node("DuelSpells") as DuelSpells).execute(e)


func test_inert_paid_practice_stamp_and_one_real_bolt_at_the_oak() -> void:
	var lab := Lab.open(self, true) as Lab
	await Kit.steps(self, 55)
	var c := lab.court
	var marks := c.get_node("SchoolMarks") as Marks
	t.check(lab.select_target(1), "selected oak")
	var before := lab.screen.hp
	await draw(c, _stroke("M", "mark"))
	if t.check(c.casting.charge != null and c.casting.charge.ev.spec.form == "mark", "draw, pause and tick charges a Mark"):
		var ev := c.casting.charge.ev
		t.check(ev.spec.mana_cost > 0.0 and ev.spec.mass_kg == 0.0, "paid dart carries no mass")
		await tap(c)
		await Kit.steps(self, 62)
		if t.check(marks.planted == 1 and marks.armed() and marks.stamps[0].target == lab.screen, "sweep stamped the actual screen"):
			t.eq(lab.screen.hp, before, "no impact damage at placement")
			var mark := marks.stamps[0].fx.nf as MarkFx
			t.check(mark != null and mark.state == "idle" and mark.host == lab.screen, "native sigil rides its host")
			await draw(c, stroke("M", "bolt", 0.23, 0.0, 12))
			await tap(c)
			await Kit.steps(self, 80)
			t.check(marks.detonated == 1 and not marks.armed() and lab.screen.hp < before, "one actual detonation on the oak")
			if not marks.last.is_empty():
				t.check(marks.last.extra > 0 and marks.last.extra <= marks.last.base, "base bolt and capped extra channel")
	lab.queue_free()
	await Kit.steps(self, 3)


func test_real_ward_catches_a_dart_blocks_the_bolt_then_burns_off_the_stamp() -> void:
	var m := await _lab()
	var victim := m.wizard(1)
	var pane := DuelWard.of(victim)
	var ci: CasterInput = m.inputs[1]
	var marks := m.court.get_node("SchoolMarks") as Marks
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 3)
	_fire(m, "M", "mark", victim.f.torso.global_position)
	await Kit.steps(self, 20)
	t.check(not marks.armed() and pane.strikes.size() == 1 \
		and pane.strikes[0].cost == Tuning.f("mark.ward_block_cost"), "dart stopped by armed Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.steps(self, 6)
	_fire(m, "M", "mark", victim.f.torso.global_position)
	await Kit.steps(self, 19)
	if t.check(marks.armed(), "a clean chest shot plants one mark"):
		var stamp := marks.stamps[0]
		var aim := stamp.point()
		t.check(stamp.target == victim.f and aim.distance_to(victim.f.torso.global_position) < 0.7, "attached at actual contact")
		ci.press(1 - ci.wand_hand())
		await Kit.steps(self, 3)
		_fire(m, "M", "bolt", stamp.point())
		await Kit.steps(self, 25)
		t.check(marks.detonated == 0 and marks.armed() and pane.strikes.size() >= 2, "a blocked Bolt cannot spend or amplify the mark")
		await Kit.steps(self, ceili(Tuning.f("mark.ward_clear_s") * Engine.physics_ticks_per_second))
		t.check(not marks.armed() and marks.detonated == 0 and pane.strikes[-1].cost == Tuning.f("mark.ward_clear_cost"), "continuous front Ward cleanses for its fee")
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_the_same_mark_tells_a_splash_from_a_water_bolt() -> void:
	var m := await _lab()
	var marks := m.court.get_node("SchoolMarks") as Marks
	var f := m.wizard(1).f
	_fire(m, "M", "mark", f.torso.global_position)
	await Kit.steps(self, 19)
	if t.check(marks.armed(), "dry robe accepts a mark"):
		var point := marks.stamps[0].point()
		var hits := []
		m.court.hits.landed.connect(func(ev, _f, _part, _res): hits.append(ev.point))
		_fire(m, "wave", "bolt", point)
		await Kit.steps(self, 37)
		t.check(marks.detonated == 1 and marks.last.steam and not m.court.matter.clouds.is_empty(), "Water makes real obscuring steam")
		t.check(hits.size() == 1 and hits[0].is_equal_approx(marks.last.at), "one blow at the trigger's own point")
	await Kit.close(self, m)


func test_a_splash_expiration_and_ground_leave_no_hidden_damage() -> void:
	var m := await _lab()
	var marks := m.court.get_node("SchoolMarks") as Marks
	var f := m.wizard(1).f
	var floor_at := Vector3(6, 0, 1)
	var e := _event(m, "M", "mark", floor_at + Vector3.UP, floor_at)
	(m.court.get_node("DuelSpells") as DuelSpells).execute(e)
	await Kit.steps(self, 17)
	t.check(marks.stamps.is_empty() and marks.planted == 0, "bare ground fizzles")
	_fire(m, "M", "mark", f.torso.global_position)
	await Kit.steps(self, 20)
	if t.check(marks.armed(), "armed for timeout"):
		marks.stamps[0].remaining = 0.01
		await Kit.steps(self, 3)
		t.check(not marks.armed() and not m.court.solid.mark_boost.is_valid(), "expiry removes callback")
	_fire(m, "M", "mark", f.torso.global_position)
	await Kit.steps(self, 20)
	if t.check(marks.armed(), "armed for washing"):
		m.court.matter.wet_part(marks.stamps[0].host, 1.0)
		await Kit.steps(self, 3)
		t.check(marks.stamps.is_empty() and marks.detonated == 0, "water on the cloth clears without a proc")
	await Kit.close(self, m)


func test_no_free_channel_and_no_unimplemented_or_competitive_admission() -> void:
	t.eq(Marks.bonus(11.0, 60.0, 1.0), 11.0, "at most one additional equal shot")
	t.eq(Marks.bonus(17.0, 3.0, 1.0), 3.0, "small mark keeps its own budget")
	t.eq(Marks.bonus(18.0, 25.0, Tuning.f("casting.channel_power_cap")), 0.0, "no stacking over cap")
	t.eq(Marks.bonus(0.0, 25.0, 1.0), 0.0, "zero transfer stays zero")
	var m := await _lab()
	var caster: Caster = m.casters[0]
	var fire := caster.recognizer.recognize(_stroke("M", "mark"), {"symbols":["M"]})
	var water := caster.recognizer.recognize(_stroke("wave", "mark"), {"symbols":["wave"]})
	t.check(caster.form_allowed("mark", fire) and caster.will_charge(fire), "available with a real Fire tick")
	t.check(not caster.form_allowed("mark", water) and not caster.form_allowed("tether", fire) \
		and not caster.form_allowed("orbit", fire), "other marks, tethers and orbits stay closed")
	fire.echo = true
	t.check(not caster.form_allowed("mark", fire), "no Echo admission")
	m.opts.school_lab = false
	t.check(Marks.attach(m.court) == null and not caster.form_allowed("mark", water), "ordinary duels stay unavailable")
	await Kit.close(self, m)
