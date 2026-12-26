extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Rising := preload("res://scripts/spells/duel_raise.gd")
const PairBook := preload("res://tests/pair_duel_kit.gd")
# This independent roster drives the paid pair suites. Do not ask the picker
# or its forms_of() helper which rows or forms the test should expect.
const ORDINARY := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const DUEL := ["burst", "bolt", "beam", "wall", "rune", "nova"]
const LAB := ["bolt", "rune", "raise"]
const FULL := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]
const EXTRA := ["burst", "beam", "wall", "nova", "imbue"]
# Keep the original advanced coverage even if a row disappears from both
# the executable registry and the paid suites. Fire first has five forms.
const ORIGINAL := ["nature+fire", "life+telekinesis", "telekinesis+life", "light+ice",
	"ice+light", "metal+fire", "sound+ice", "fire+nature"]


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
	var symbols := GlyphShapes.all_symbols()
	var rune_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/runes.json"))
	var school_rows: Dictionary = rune_data.runes
	var schools := {}
	t.eq(symbols.size(), 28, "every glyph in the design is exercised")
	t.eq(Tuning.arr("duel.forms"), DUEL, "ordinary duel gate and order")
	for symbol: String in symbols:
		var school := GlyphBank.school_of(symbol)
		t.check(not school.is_empty() and not schools.has(school), symbol + " identifies one school")
		schools[school] = true
		t.eq(GlyphBank.school_entry(symbol).get("mvp", false), school in ORDINARY, school + " school tier")
		var row := RuneTrap.row_of(school)
		if not t.check(school_rows.has(school) and not row.is_empty(), school + " has a physical rune"):
			continue
		t.eq(row, school_rows[school], school + " resolves its own rune")
		t.check(row.get("impl", false) and row.get("can_sever", true) == false, school + " is an implemented non-severing trap")
		var knock: Dictionary = row.get("knock", {})
		t.check(rune_data.dirs.has(knock.get("dir", "")) and float(knock.get("k", 0.0)) > 0.0, school + " has a defined impulse")
		for size in 3:
			var radius := RuneTrap.radius_of(school, size)
			t.check(is_finite(radius) and radius > 0.0, "%s trigger radius at size %d" % [school, size])
	t.eq(schools.size(), school_rows.size(), "every rune has a drawable glyph")

	var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/pairs.json"))
	var built := {}
	for recipe: Array in PairBook.BOOK.values():
		if not t.check(recipe.size() == 2, "one ordered glyph pair per paid recipe"):
			continue
		var key := GlyphBank.school_of(recipe[0]) + "+" + GlyphBank.school_of(recipe[1])
		t.check(not built.has(key), key + " occurs once in the paid suites")
		built[key] = true
		var entry: Dictionary = registry.get(key, {})
		var forms: Array = ["bolt", "wall", "nova", "rune", "raise"] if key == "fire+nature" else FULL
		t.eq(entry.get("forms", []), forms, key + " implements the designed forms in order")
	for key: String in registry:
		# The single-symbol nature+ tether has its own lasso gate.
		if key != "_about" and key != "nature+":
			t.check(built.has(key), key + " is exercised by a paid pair suite")
	for key: String in ORIGINAL:
		t.check(built.has(key), key + " original advanced spell is retained")

	var picker := Picker.new()
	var advanced := 0
	var ordinary := 0
	var own := 0
	for a: String in symbols:
		for b: String in symbols:
			var first := GlyphBank.school_of(a)
			var second := GlyphBank.school_of(b)
			var id := first + "+" + second
			var want: Array
			if first in ORDINARY and second in ORDINARY:
				# Every distinct ordered ordinary pair owns all eight forms.
				# Repeated glyphs retain only the six ordinary duel forms.
				want = DUEL if first == second else DUEL + ["raise", "imbue"]
				t.eq(built.has(id), first != second, id + " ordinary ownership")
				if first != second:
					ordinary += 1
			else:
				advanced += 1
				want = LAB
				if built.has(id):
					want = LAB + (["wall", "nova"] if id == "fire+nature" else EXTRA)
			if built.has(id):
				own += 1
			picker._choices = [a, b]
			t.eq(picker._forms(), want, "%s: exactly its own forms" % id)
	t.eq(advanced, 735, "all ordered pairs containing an advanced glyph")
	t.eq(ordinary, ORDINARY.size() * (ORDINARY.size() - 1), "every distinct ordinary order")
	t.eq(own, PairBook.BOOK.size(), "every paid pair was checked through the picker")
	picker.free()
