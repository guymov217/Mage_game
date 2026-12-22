extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Rising := preload("res://scripts/spells/duel_raise.gd")


func _exercise(a: String, b: String, form: String) -> void:
	var symbols := [Grammar.school(a).symbol, Grammar.school(b).symbol]
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true, "clear_lane":true,
			"round_s":120.0, "final_test_at_s":110.0, "school_symbols":symbols})
	t.check(await Kit.fight(self,m),"enter the local laboratory")
	m.wizard(1).f.teleport(Vector3(6,0,-4),true)
	m.wizard(0).f.teleport(Vector3(6,0,3),true)
	await Kit.steps(self,48)
	var cs: Caster = m.casters[0]
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	var pos := Vector3(6,0,-1.5)
	var pen := StrokeSynth.new(643)
	var path: Stroke
	for attempt in 32:
		var example := pen.draw({"symbols":symbols,"ending":form,"noise":0.0,"size":0.23,"speed":1.2,"comma_s":0.6,"events":true})
		var rec := cs.recognizer.recognize(example,cs.read_opts())
		if rec.ending==form and rec.glyphs.size()==2 and rec.subject().symbol==symbols[0] and rec.payload().symbol==symbols[1] and rec.subject().polarity==RecognitionResult.Polarity.NORMAL:
			path = example
			break
	if not t.check(path!=null,"recognizable floor gesture "+a+" "+b+" "+form):
		await Kit.close(self,m)
		return
	await draw(m.court,path)
	if not t.check(cs.charge!=null,"release prepares "+form):
		await Kit.close(self,m)
		return
	t.check(cs.fire({"point":pos}),"manual aim and click")
	var spell := cs.last_event.spec
	t.eq([spell.subject,spell.payload,spell.form],[a,b,form],"live drawing chooses both schools")
	t.check(cs.pool.mana<Tuning.f("mana.max"),"no free cast")
	await Kit.steps(self,7)
	var live := false
	for child in m.court.get_children():
		if form=="rune" and child is RuneTrap and child.school==a:
			live = child.caster==m.wizard(0).f and child.R>0.0 and child.state=="wait" and child.global_position.distance_to(pos)<0.2
		if form=="raise" and child is Rising and child.spec==spell:
			live = child.caster==m.wizard(0).f and not child.trial and child.fx.relief!=null
	t.check(live,"actual gameplay node on the floor for "+form)
	await Kit.close(self,m)


func test_real_gestures_create_an_armed_trap_and_a_live_raise() -> void:
	await _exercise("lightning","time","rune")
	await _exercise("sound","nature","raise")


func test_all_ordered_advanced_loadouts_have_a_real_rune_definition() -> void:
	var picker := Picker.new()
	var total := 0
	for a: String in GlyphShapes.all_symbols():
		for b: String in GlyphShapes.all_symbols():
			picker._choices=[a,b]
			if not picker._forms().has("raise"):
				continue
			total += 1
			t.check(not RuneTrap.row_of(GlyphBank.school_of(a)).is_empty() and not RuneTrap.row_of(GlyphBank.school_of(b)).is_empty(),"both drawing orders have physical triggers")
			t.eq(picker._forms(),["bolt","rune","raise"],"only the three supported local forms")
	t.eq(total,735,"all ordered pairs containing an advanced glyph")
	picker.free()
