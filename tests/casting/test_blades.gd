extends OrdanTest
## The blades school (docs/DESIGN.md "אסכולת הלהבים (החלטה של גיא)"): its glyph "cut and barb" (symbol `barb`), its
## grammar (blades as the body and as the payload, the named pairs Searing and Frostbite, the reaping blade) and casting
## it by DRAWING: StrokeSynth draws the stroke, the Recognizer reads it, the Grammar composes the SpellSpec.
## The grammar unit tests build RecognitionResults by hand (the one place allowed to skip drawing, as test_grammar.gd).

const Ex := preload("res://tests/casting/spell_examples.gd")
const S := RecognitionResult.Size
const P := RecognitionResult.Polarity
const MVP_ENDINGS := ["burst", "bolt", "beam", "wall", "rune"]
const DRAWINGS := 20


func _ctx() -> CastContext:
	var c := CastContext.new()
	c.stance = CastContext.STANDING
	return c


func _cast(glyphs: Array, ending: String, size: int = S.MEDIUM) -> SpellSpec:
	return Grammar.compose(Ex.result(glyphs, ending, size), _ctx())


func _blade(polarity: int = P.NORMAL) -> RecognitionResult.Glyph:
	return Ex.glyph("barb", "blades", polarity)


# ------------------------------------------------------------------ grammar (hand-built results)

func test_blades_as_the_body() -> void:
	eq(Grammar.school_for_symbol("barb"), "blades", "the cut-and-barb glyph is the blades' symbol")
	var lance := _cast([_blade()], "bolt")
	eq(lance.subject, "blades", "subject")
	eq(lance.damage_kind, "cut", "a blade cuts (the school's main damage)")
	eq(lance.name, "Razor Lance", "name from the parts: school adjective + form noun")
	near(lance.heat, 0.0, 1e-6, "no heat")
	near(lance.wet, 0.0, 1e-6, "not wet")
	near(lance.charge_e, 0.0, 1e-6, "no charge")
	near(lance.push, 0.15, 1e-6, "barely pushes (doc: push 0.15)")
	check(lance.color.is_equal_approx(Color.html("#fff096")), "pale white-gold")
	var fire := _cast([Ex.glyph("M", "fire")], "bolt")
	near(lance.mana_cost / fire.mana_cost, 13.0 / 12.0, 1e-4, "base cost 13 against fire's 12")
	check(lance.push < fire.push * 2.0 and lance.push < _cast([Ex.glyph("spiral", "air")], "bolt").push, "pushes far less than wind")
	var stone := _cast([Ex.glyph("square", "earth")], "bolt")
	check(lance.mass_kg < stone.mass_kg, "lighter than a stone (mass 0.2 against 1.0)")


func test_every_mvp_form_is_named() -> void:
	var want := {"burst": "Razor Burst", "bolt": "Razor Lance", "beam": "Razor Ray", "wall": "Razor Wall", "rune": "Razor Snare",
		"nova": "Razor Nova", "raise": "Razor Rising", "imbue": "Razor Mantle"}
	for form: String in want:
		var s := _cast([_blade()], form)
		eq(s.form, form, form)
		eq(s.name, want[form], form + " name")
		eq(s.damage_kind, "cut", form + " cuts")


func test_great_blade() -> void:
	var small := _cast([_blade()], "bolt", S.SMALL)
	var great := _cast([_blade()], "bolt", S.LARGE)
	eq(great.name, "Great Razor Lance", "a large glyph is a Great blade")
	eq(small.name, "Razor Lance", "small keeps the plain name")
	check(great.radius_m > small.radius_m and great.mana_cost > small.mana_cost, "a great blade is bigger and dearer")


func test_named_pairs_blades_first() -> void:
	var searing := _cast([_blade(), Ex.glyph("M", "fire")], "bolt")
	eq(searing.combo, "Searing", "blades then fire: the cauterized cut")
	eq(searing.name, "Searing Lance", "name")
	eq(searing.damage_kind, "cut", "the body is the blade")
	near(searing.heat, 1.0, 1e-6, "the contact burns")
	var frost := _cast([_blade(), Ex.glyph("triangle", "ice")], "bolt")
	eq(frost.combo, "Frostbite", "blades then ice: the frozen cut")
	eq(frost.name, "Frostbite Lance", "name")
	eq(frost.damage_kind, "cut", "the body is the blade")
	near(frost.heat, -1.0, 1e-6, "the contact freezes")
	eq(_cast([_blade(), Ex.glyph("M", "fire")], "wall", S.LARGE).name, "Great Searing Wall", "with a size word and another form")


func test_order_matters_blades_second() -> void:
	# fire then blades is another spell (a fireball bursting into burning blade shards: Cinder), not the Searing cut
	var fire_blades := _cast([Ex.glyph("M", "fire"), _blade()], "bolt")
	eq(fire_blades.combo, "Cinder", "fire then blades is its own reaction (מטריצת השילובים)")
	eq(fire_blades.name, "Cinder Lance", "its own name, not Searing")
	eq(fire_blades.subject, "fire", "the body is the fireball")
	eq(fire_blades.payload, "blades", "the blades are what happens on contact")
	eq(fire_blades.damage_kind, "burn", "the body's damage")
	var ex := Grammar.extras(fire_blades)
	near(float(ex["contact"]["push"]), 0.15, 1e-6, "the contact is the blades'")
	var ice_blades := _cast([Ex.glyph("triangle", "ice"), _blade()], "bolt")
	eq(ice_blades.name, "Frost-Razor Lance", "ice then blades: an ice shard with an edge")
	eq(ice_blades.damage_kind, "stab", "the shard stabs")
	# a body that deals no damage of its own takes the blades' cut
	eq(_cast([Ex.glyph("omega", "levitation"), _blade()], "bolt").damage_kind, "cut", "levitation then blades cuts")
	var water_blades := _cast([Ex.glyph("wave", "water"), _blade()], "beam")
	eq(water_blades.name, "Jetcut Ray", "the water knife (מטריצת השילובים: Jetcut)")


func test_reaping_blade_pulls() -> void:
	# the mirror image is the same symbol with reversed polarity: the reaping blade pulls slightly instead of pushing
	var reap := _cast([_blade(P.MIRRORED)], "bolt")
	eq(reap.subject, "blades", "still the blades")
	eq(reap.damage_kind, "cut", "still a cut")
	near(reap.push, -0.15, 1e-6, "a slight pull toward the caster")
	eq(reap.name, "Inverse Razor Lance", "name")


# ------------------------------------------------------------------ cast by drawing

func _draw_and_cast(synth: StrokeSynth, rec: Recognizer, spec: Dictionary) -> Dictionary:
	var st := synth.draw(spec)
	var res := rec.recognize(st)
	var spell := Grammar.compose(res, _ctx())
	return {"res": res, "spell": spell}


func test_drawn_blade_every_mvp_ending() -> void:
	var synth := StrokeSynth.new(4242)
	var rec := Recognizer.new()
	var target := Tuning.f("quality.recognition_target")
	var line: PackedStringArray = []
	for e: String in MVP_ENDINGS:
		var sym_ok := 0
		var both_ok := 0
		var named_ok := 0
		for i in DRAWINGS:
			var d := _draw_and_cast(synth, rec, {"symbol": "barb", "ending": e})
			var res: RecognitionResult = d["res"]
			var spell: SpellSpec = d["spell"]
			if res.glyphs[0].symbol == "barb":
				sym_ok += 1
				if res.ending == e:
					both_ok += 1
					var noun := String(Grammar.ending(e)["noun"])
					var size_word := Grammar.size_word_of(res.size_class)
					var want := ("%s Razor %s" % [size_word, noun]).strip_edges()
					if spell.subject == "blades" and spell.damage_kind == "cut" and spell.form == e and spell.name == want:
						named_ok += 1
		line.append("%s %d/%d/%d" % [e, sym_ok, both_ok, named_ok])
		at_least(float(sym_ok) / DRAWINGS, target, "%s: the glyph read as the blades" % e)
		at_least(float(both_ok) / DRAWINGS, 0.9, "%s: glyph and ending" % e)
		eq(named_ok, both_ok, "%s: every right reading composes a Razor %s that cuts" % [e, e])
	report("blades drawn, %d each (symbol / +ending / named): %s" % [DRAWINGS, ", ".join(line)])


func test_drawn_named_pairs_and_sizes() -> void:
	var synth := StrokeSynth.new(777)
	var rec := Recognizer.new()
	const DRAWN := 40   # (ten were too few: one unsure drawing more or less decided the test)
	# (medium drawings: the synth's own sizes reach past casting.size_medium_max, where "Great" is the right name)
	var cases := [
		{"spec": {"symbols": ["barb", "M"], "ending": "bolt", "size": 0.28}, "name": "Searing Lance"},
		{"spec": {"symbols": ["barb", "triangle"], "ending": "bolt", "size": 0.28}, "name": "Frostbite Lance"},
		{"spec": {"symbols": ["M", "barb"], "ending": "bolt", "size": 0.28}, "name": "Cinder Lance"},
		{"spec": {"symbol": "barb", "ending": "bolt", "size": 0.5}, "name": "Great Razor Lance"},
		{"spec": {"symbol": "barb", "ending": "wall", "size": 0.1}, "name": "Razor Wall"},
	]
	for c: Dictionary in cases:
		var ok := 0
		var got: Dictionary = {}
		for i in DRAWN:
			var d := _draw_and_cast(synth, rec, c["spec"])
			var spell: SpellSpec = d["spell"]
			got[spell.name] = int(got.get(spell.name, 0)) + 1
			if spell.name == c["name"]:
				ok += 1
		report("%-18s %d/%d %s" % [c["name"], ok, DRAWN, str(got)])
		at_least(ok, 0.9 * DRAWN, "%s drawn and named (%s)" % [c["name"], str(got)])
