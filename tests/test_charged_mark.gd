extends "res://tests/duel_a_kit.gd"
const Marks := preload("res://scripts/duel/school_marks.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const LAB := {"mode":"bot", "party":true, "school_lab":true, "probe":true,
	"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["wave", "Z"]}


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


func _plant(m: DuelMatch) -> Marks:
	var marks := m.court.get_node("SchoolMarks") as Marks
	_fire(m, "wave", "mark", m.wizard(1).f.torso.global_position)
	await Kit.steps(self, 20)
	t.check(marks.armed() and marks.stamps[0].target == m.wizard(1).f, "the water tick is stuck to this fighter")
	return marks


func test_charged_is_one_paid_contact_and_forks_only_to_wet_parts() -> void:
	var m := await _lab()
	var marks := await _plant(m)
	if not marks.armed():
		await Kit.close(self, m)
		return
	var f := m.wizard(1).f
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var matter := m.court.matter
	var host := marks.stamps[0].host as VoxelPart
	var near: Array[VoxelPart] = []
	for part: VoxelPart in f.parts:
		if part != host and near.size() < 2:
			matter.wet_part(part, 1.0)
			near.append(part)
	var hits := []
	var seen := []
	m.court.hits.landed.connect(func(ev, _f, _part, _res): hits.append(ev.point))
	lab.reacted.connect(func(id, _at, k):
		var total := 0.0
		var dry := 0.0
		for part: VoxelPart in f.parts:
			var q := float(matter.read(part).charge)
			total += q
			if part not in near and part != host:
				dry += q
		seen.append(id)
		t.check(is_equal_approx(total, k) and dry == 0.0, "one charge in total, no dry neighbour")
		t.check(matter.read(near[0]).charge > 0.0 and matter.read(near[1]).charge > 0.0, "both wet branches conduct")
		t.check(matter.read(host).wet < 0.01, "the mark's deposit was spent before the reaction"))
	_fire(m, "Z", "bolt", marks.stamps[0].point())
	var p := lab.last_body
	if t.check(p != null and p.get_meta(&"water_mark_trigger", false), "real lightning piece"):
		await Kit.steps(self, 40)
		t.eq(seen, ["charged"], "one named reaction replaces the ordinary one")
		t.check(marks.detonated == 1 and not marks.armed() and not p.has_meta(&"water_mark_trigger"), "consumed exactly once")
		t.check(hits.size() == 1 and hits[0].is_equal_approx(marks.last.at) and marks.last.extra == 0.0, "one physical strike without a second bonus")
	await Kit.close(self, m)


func test_lightning_behind_a_ward_does_not_jump_to_an_inscription() -> void:
	var m := await _lab()
	var marks := await _plant(m)
	if marks.armed():
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var ci: CasterInput = m.inputs[1]
		ci.press(1 - ci.wand_hand())
		await Kit.steps(self, 3)
		_fire(m, "Z", "bolt", marks.stamps[0].point())
		await Kit.steps(self, 21)
		t.check(lab.last_body.ward_hit and marks.armed() and marks.detonated == 0, "Ward intercepts before discharge")
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_echo_and_another_piece_cannot_claim_the_trigger() -> void:
	var m := await _lab()
	var marks := await _plant(m)
	if marks.armed():
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var stamp := marks.stamps[0]
		var point := stamp.point()
		var e := _event(m, "Z", "bolt", point + Vector3.UP * 2.0, point)
		e.result.echo = true
		lab.launch(e)
		t.check(not lab.last_body.has_meta(&"water_mark_trigger"), "echo cannot spend a mark")
		var p := lab.last_body
		p.set_meta(&"water_mark_trigger", true)
		p.contacts = 1
		var hit := {"at":point, "normal":Vector3.UP, "first":true, "body":true, "part":stamp.host,
			"fighter":stamp.target, "dir":Vector3.DOWN, "floor":false}
		var wrong := {"used":false, "double":false, "effects":{"lightning":0.1}, "reverse":false, "trigger_id":stamp.dart.get_instance_id()}
		lab._impact(p, hit, wrong)
		t.check(marks.armed() and marks.detonated == 0, "metadata without the released identity is insufficient")
		p.contacts = 2
		t.eq(marks.consume_water(p, hit), 0.0, "a second sweep is never eligible")
	await Kit.close(self, m)
