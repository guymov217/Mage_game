extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Rising := preload("res://scripts/spells/duel_raise.gd")
const MORE := ["burst","beam","wall","nova","imbue"]
## The built pairs and what they open beyond Bolt, Rune and Raise (docs/tech/unique_pairs.md). A new pair adds its row here.
const OWN_FORMS := {"nature+fire":MORE,"life+telekinesis":MORE,"telekinesis+life":MORE,"light+ice":MORE,
	"ice+light":MORE,"metal+fire":MORE,"sound+ice":MORE,"fire+nature":["wall","nova"]}
## The pairs of two ordinary schools: not a room of the School Lab's picker by themselves, but their forms open there too.
const PLAIN_FORMS := ["fire+water","water+fire","fire+earth","earth+fire","water+earth","earth+water",
	"water+ice","ice+water","ice+earth","earth+ice","air+ice","ice+air",
	"air+fire","fire+air","air+water","water+air","air+earth","earth+air"]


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
	var own := 0
	var plain := 0
	for a: String in GlyphShapes.all_symbols():
		for b: String in GlyphShapes.all_symbols():
			picker._choices=[a,b]
			if not picker._forms().has("raise"):
				continue
			var id := "%s+%s" % [GlyphBank.school_entry(a).id, GlyphBank.school_entry(b).id]
			if id in PLAIN_FORMS:
				plain += 1
				for form: String in Tuning.arr("duel.forms") + ["raise","imbue"]:
					t.check(picker._forms().has(form),"%s opens %s" % [id,form])
				continue
			total += 1
			t.check(not RuneTrap.row_of(GlyphBank.school_of(a)).is_empty() and not RuneTrap.row_of(GlyphBank.school_of(b)).is_empty(),"both drawing orders have physical triggers")
			# The pairs with a mechanic of their own open the endings they were designed for; every other pair keeps three.
			var want: Array = ["bolt","rune","raise"]
			if OWN_FORMS.has(id):
				own += 1
				want.append_array(OWN_FORMS[id])
			t.eq(picker._forms(),want,"%s: exactly its own forms" % id)
	t.eq(total,735,"all ordered pairs containing an advanced glyph")
	t.eq(plain,PLAIN_FORMS.size(),"every pair of ordinary schools with its own spell was seen")
	t.eq(own,OWN_FORMS.size(),"every pair with its own mechanic was seen")
	picker.free()
