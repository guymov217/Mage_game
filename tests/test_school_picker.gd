extends Node

const Picker := preload("res://scripts/duel/school_picker.gd")
const Pairs := preload("res://scripts/duel/pairs/unique_pairs.gd")
const Charge := preload("res://scripts/duel/school_charge.gd")
const Kit := preload("res://tests/duel_c_kit.gd")

var t


# Keep real movement samples, pauses and speed variation. End with the
# direction shown in the picker instead of the simulator's random flick.
class GuidePen extends StrokeSynth:
	var direction := Vector2.ZERO

	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, gbox: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + direction.normalized() * gbox.size.length() * 0.65, 10)
		return out


func test_order_changes_the_advice_and_uses_the_active_language() -> void:
	var examples := [["Y","Y"],["three_arcs","three_arcs"],["horseshoe","spiral"],["spiral","horseshoe"],["two_bars","claws"],["claws","two_bars"],["wave","X"],["X","wave"],["three_arcs","hourglass"],["hourglass","three_arcs"],["Z","crescent"],["crescent","Z"],["S","triangle"],["S","square"]]
	examples.append_array([["S","omega"],["omega","S"],["triangle","S"],["square","S"]])
	examples.append_array([["triangle","crescent"],["crescent","triangle"]])
	var old := Loc.code()
	var total := 0
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var seen := {}
		var ordinary := Picker.floor_advice(["S","triangle"])
		var deck := Picker.floor_advice(["S","omega"])
		var bumper := Picker.floor_advice(["omega","S"])
		t.check(deck!=bumper and ordinary!=deck and ordinary!=bumper, str(lang[0]) + " distinguish floor strikes from other endings")
		for phrase: String in [deck,bumper]:
			var small := HubFonts.face(true).get_string_size(phrase,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			t.check(not phrase.is_empty() and small<=888,str(lang[0]) + " readable spring footer")
		for pair: Array in examples:
			var line := Picker.bolt_hint(pair)
			t.check(not line.is_empty() and not seen.has(line), str(lang[0]) + " distinct advice for " + str(pair))
			seen[line] = true
			var face := HubFonts.face(true)
			var width := face.get_string_size(Loc.t("Bolt") + "   ·   " + line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			t.check(width <= 888, str(lang[0]) + " advice fits before clipping")
			total += 1
	Loc.apply(old)
	for other in [[], ["wave"], ["triangle", "Z"], ["square", "hourglass"], ["M", "wave"], ["Z", "Z"]]:
		t.eq(Picker.bolt_hint(other), "", "no advice for a different recipe")
	t.eq(total, examples.size()*Loc.LANGS.size(), "all recipe hints in all languages")


func test_spring_swap_and_light_lesson_restore_each_others_controls() -> void:
	var m := Kit.start(self, {"mode":"bot","foe":"bot","bot_tier":2,"arena":"courtyard",
		"party":true,"school_lab":true,"probe":true})
	if not t.check(await Kit.wait_phase(self,m,"bow",240), "new local bow"):
		await Kit.close(self,m)
		return
	var picker := m.court.get_node("SchoolPicker") as Picker
	var ci := m.court.caster
	var before := ci.strokes_begun
	picker.open()
	picker._tiles["S"].pressed.emit()
	picker._slots[1].pressed.emit()
	picker._tiles["omega"].pressed.emit()
	t.eq(picker._choices, ["S","omega"], "two deliberate slot choices")
	t.check(Picker.bolt_hint(picker._choices).contains(Loc.t("Levitation")), "upward spring")
	picker._swap.pressed.emit()
	t.eq(picker._choices, ["omega","S"], "Swap previews the bumper")
	t.eq(Picker.bolt_hint(picker._choices), Loc.t("Aim between you and a foe. The steel disc throws back whatever hits it."), "return to sender")
	t.eq(picker._direction(), Vector2(-1,-1), "both recipes end up and left")
	if t.check(is_instance_valid(picker._offer) and picker._offer.visible, "lesson still offered"):
		picker._offer.pressed.emit()
		t.check(picker._lesson and picker._swap.disabled and Picker.bolt_hint(picker._choices).is_empty(),
			"the Light lesson cannot inherit spring advice")
		picker._offer.pressed.emit()
		t.check(not picker._lesson and picker._choices==["omega","S"] and not picker._swap.disabled,
			"leaving the lesson restores the actual desk")
	picker.close()
	t.eq(m.opts.school_symbols, ["omega","S"], "remember the confirmed pair")
	t.eq(ci.strokes_begun, before, "preview does not draw or cast")
	await Kit.close(self,m)


func test_spring_samples_use_bounded_static_pieces_without_gameplay() -> void:
	const Preview := preload("res://scripts/duel/school_preview.gd")
	const Look := preload("res://scripts/duel/spring_pair_art.gd")
	var stage := Node3D.new()
	add_child(stage)
	for hanging: bool in [false,true]:
		var art := Preview.spring_sample(stage,hanging)
		t.check(art.reduced and not art.is_processing() and not art.is_physics_processing(),
			"still preview works with reduced motion")
		t.check(art.hanging==hanging and art.plates.is_empty()==hanging and art.used>64 and art.used<Look.CAP,
			"match the supported deck or two-sided spring")
		t.check(art.get_child_count()==0 and stage.get_child_count()==1, "only one visual batch")
		art.free()
	stage.free()


func test_picker_limits_real_input_and_remembers_order() -> void:
	var m := Kit.start(self, {"mode": "bot", "foe": "bot", "party": true})
	var player: Caster = m.casters[0]
	var bot: Caster = m.casters[1]
	var bot_symbols := bot.symbols.duplicate()
	var starts: int = m.inputs[0].strokes_begun
	t.check(Picker.attach(m) == null, "ordinary social duel keeps its normal vocabulary")
	m.opts.school_lab = true
	m.opts.ranked = true
	t.check(Picker.attach(m) == null, "ranked cannot mount the picker")
	m.opts.ranked = false
	var picker: Variant = Picker.attach(m)
	t.eq(player.symbols, ["wave"], "Water opens the solo comparison")
	t.check(not get_tree().paused, "headless attach never stalls the round")
	picker.open()
	t.check(get_tree().paused and picker.visible, "the school menu pauses the bow clock")
	t.eq(picker._tiles.size(), 28, "every school is selectable")
	for sym: String in GlyphShapes.all_symbols():
		t.check(picker._paths[sym].size() > 1 and GlyphBank.has(sym), "real stroke for " + sym)
	picker._tiles["triangle"].pressed.emit()
	picker._slots[1].pressed.emit()
	picker._tiles["Z"].pressed.emit()
	picker._swap.pressed.emit()
	t.eq(player.symbols, ["wave"], "edits do not change the live caster until confirmed")
	picker.close()
	t.eq(player.symbols, ["Z", "triangle"], "both real templates, in the chosen order")
	# Shiver and Insulator both own eight endings. The school lab keeps
	# its floor casts first and opens the pair's other five in book order.
	var storm := ["bolt", "rune", "raise", "burst", "beam", "wall", "nova", "imbue"]
	t.eq(player.forms_allowed, storm, "all and only the Lightning and Ice endings")
	for form: String in storm:
		t.check(player.form_allowed(form), "the caster admits " + form)
	t.check(not player.earth_spring, "an experimental loadout cannot use Earth Raise")
	t.eq(bot.symbols, bot_symbols, "bot was not edited")
	t.eq(m.inputs[0].strokes_begun, starts, "no synthetic stroke")
	t.check(not get_tree().paused, "resume after a choice")
	# The menu shows a suggestion. A stroke in the other order still wins.
	var pen := StrokeSynth.new(12)
	var stroke := pen.draw({"symbols": ["triangle", "Z"], "ending": "bolt", "noise": 0.0,
		"size": 0.23, "speed": 1.2, "comma_s": 0.55})
	var read := player.recognizer.recognize(stroke, player.read_opts())
	t.check(read.glyphs.size() == 2 and read.glyphs[0].symbol == "triangle" and read.glyphs[1].symbol == "Z" \
		and read.ending == "bolt", "the actual gestures decide flight, impact and ending")
	await m._next_round()
	player = m.casters[0]
	picker = m.court.get_node("SchoolPicker")
	t.eq(picker._choices, ["Z", "triangle"], "the next round restores the choice")
	t.eq(player.symbols, ["Z", "triangle"], "the new caster receives the saved vocabulary")
	t.eq(player.forms_allowed, storm, "the next round restores the pair's endings")
	picker.open()
	picker._tiles["triangle"].pressed.emit()
	picker.close()
	t.eq(m.opts.school_symbols, ["triangle", "triangle"], "same-school pair is remembered as two glyphs")
	t.eq(player.symbols, ["triangle"], "a repeated glyph uses one recognizer template")
	t.eq(player.forms_allowed, Tuning.arr("duel.forms"), "normal duel forms restored")
	picker.open()
	picker._single.pressed.emit()
	picker._tiles["Z"].pressed.emit()
	t.eq(picker._forms(), ["bolt", "rune", "raise"], "solo Lightning keeps only the lab floor casts and Bolt")
	picker._tiles["square"].pressed.emit()
	picker.close()
	t.eq(m.opts.school_symbols, ["square"], "one glyph returns to solo Earth")
	t.eq(player.forms_allowed, Tuning.arr("duel.forms"), "Earth cannot unlock every Raise")
	t.check(player.earth_spring, "solo Earth permits the controlled jump")
	var guide := GuidePen.new(12)
	guide.direction = picker._direction()
	var rise := guide.draw({"symbol": "square", "ending": "raise", "noise": 0.0, "size": 0.23})
	var upward := player.recognizer.recognize(rise, player.read_opts())
	t.check(upward.ending == "raise" and player.form_allowed("raise", upward), "the solo Earth arrow teaches the jump")
	picker.open()
	picker._slots[1].pressed.emit()
	picker._tiles["square"].pressed.emit()
	t.eq(picker._direction(), Picker.flick("square"), "two squares return to the Bolt guide")
	picker.free()
	t.check(not get_tree().paused, "leaving the menu with the court releases the pause")
	await Kit.close(self, m)


func test_every_canonical_solo_and_ordered_pair_reads_as_shown() -> void:
	var picker := Picker.new()
	var normal := GlyphBank.mvp_symbols()
	var forms := Tuning.arr("duel.forms")
	var pen := GuidePen.new(12)
	var reader := Picker.LabReader.new()
	for count in [1, 2]:
		var clean := 0
		for first: String in GlyphShapes.all_symbols():
			for last: String in GlyphShapes.all_symbols() if count == 2 else [""]:
				var expected := [first, last] if count == 2 else [first]
				var available := [first] if count == 1 or last == first else expected
				picker._choices = expected
				var regular: bool = first in normal and (count == 1 or last in normal)
				var opened: Array = ["bolt", "rune", "raise"]
				for form: String in Pairs.forms_of(expected):   # (a pair with its own mechanic opens the endings it was designed for)
					if form not in opened and form != "tether":
						opened.append(form)
				var plain: Array = forms.duplicate()            # (two of the seven keep the duel's six, and add what their own spell has)
				for form: String in Pairs.forms_of(expected):
					if form not in plain:
						plain.append(form)
				t.eq(picker._forms(), plain if regular else opened, "allowed forms for " + str(expected))
				pen.direction = Picker.flick(expected[-1])
				var stroke := pen.draw({"symbols": expected, "ending": "bolt", "noise": 0.0,
					"size": 0.23, "speed": 1.2, "comma_s": 0.55, "events": true})
				var read := reader.recognize(stroke, {"symbols": available})
				var got := []
				var forward := true
				for g in read.glyphs:
					got.append(g.symbol)
					forward = forward and g.polarity == RecognitionResult.Polarity.NORMAL
				if t.check(got == expected and forward and read.ending == "bolt" and read.quality == RecognitionResult.Quality.CLEAN,
						"guide %s yielded %s, ending %s, forward %s" % [expected, got, read.ending, forward]):
					clean += 1
		t.eq(clean, 28 if count == 1 else 784, "clean canonical Bolt readings")
		print("   %d glyph(s)    %d clean canonical Bolts" % [count, clean])
	pen.direction = Picker.flick("plus")
	var back := pen.draw({"symbol": "plus", "ending": "bolt", "noise": 0.0, "polarity": "reversed"})
	var reversed := reader.recognize(back, {"symbols": ["plus"]})
	t.check(reversed.subject() != null and reversed.subject().polarity == RecognitionResult.Polarity.REVERSED,
		"Light drawn from the bottom stem retains intentional reversal")
	picker.free()


func test_held_seals_preserve_school_order_and_follow_the_tip() -> void:
	var seen := {}
	for symbol: String in GlyphShapes.all_symbols():
		var spec := SpellSpec.new()
		spec.form = "bolt"
		spec.subject = GlyphBank.school_of(symbol)
		var held := Charge.new()
		add_child(held)
		held.configure(spec)
		t.check(held.payload == null and held.subject.mesh.get_surface_count() == 1, "one seal for " + spec.subject)
		t.check(not seen.values().has(held.subject.mesh), "distinct glyph for " + spec.subject)
		seen[spec.subject] = held.subject.mesh
		held.free()
	for order in [["lightning", "water"], ["water", "lightning"], ["gravity", "gravity"]]:
		var spec := SpellSpec.new()
		spec.form = "bolt"
		spec.subject = order[0]
		spec.payload = order[1]
		var held := Charge.new()
		add_child(held)
		held.configure(spec)
		var tip := Vector3(3, 2, 1)
		held.follow(tip, tip + Vector3.RIGHT, Basis.IDENTITY, 0.25, 0.9)
		t.check(held.subject.mesh == seen[order[0]] and held.payload.mesh == seen[order[1]], "same shapes in reading order")
		t.check(held.global_position.is_equal_approx(tip + Vector3.RIGHT * held.reach), "charge seats just beyond tip")
		t.check(held.subject.global_position.x < held.payload.global_position.x, "the payload follows the subject")
		held.free()
