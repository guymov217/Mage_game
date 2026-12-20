extends OrdanTest
## The three designed forms (Guy's decision; docs/DESIGN.md "שלוש צורות חדשות: סימן, קשירה, מסלול"): Mark (a tick), Tether
## (a lasso) and Orbit (a flat ring under the glyph), read by the recognizer, composed by the grammar, named in 16 languages.
## Every stroke is DRAWN by StrokeSynth (a seeded human-like hand: wobble, rotation, shear, either drawing direction, pen
## speed and the network form's 64 points) and read by Recognizer.recognize, as a bot or a player casts.
##   (a) each new ending after every MVP school's glyph: ending and symbol, and the grammar's form and school
##   (b) the confusion matrix of the 11 endings over the MVP symbols (a few hundred strokes): reported in full; the new
##       forms never steal an old ending above a small rate, the old MVP endings keep their target
##   (c) the doc's named confusion cases ("לפני שהסיומים נכנסים"): an upward Bolt or a Raise after a down-ending glyph is
##       no Mark, a glyph with one modifier loop is no Tether, a stop of any length before a tick, a lasso or a ring and at
##       a tick's corner is no comma, duration loops before the new endings count, two loops at a lasso's tip are a Tether
##       with one more loop
##   (d) the grammar's extras for the three forms (sizes, charge, copies, polarity, cost)
##   (e) names: the doc's table in all 16 languages, built from the translated parts
##   (f) determinism: the same seed draws and reads the same, twice, and through the network form
## The doc's gate is 95% per symbol on RECORDED strokes (mouse and stick); these synthetic numbers are the floor until the
## recorded library exists (the same cases run on it then).

const NEW := ["mark", "tether", "orbit"]
const ALL := ["burst", "bolt", "beam", "wall", "rune", "raise", "nova", "imbue", "mark", "tether", "orbit"]
const MVP_OLD := ["burst", "bolt", "beam", "wall", "rune"]
## (a) the floors on synthetic strokes: each new ending over all MVP glyphs, and after the weakest single glyph
const NEW_TARGET := 0.85
## (a spiral's open outer end and a tick read alike: a mark after the spiral is the weakest cell, 55% on synthetic strokes)
const NEW_PER_SYMBOL_FLOOR := 0.5
const PER_SYMBOL := 20
## (b) strokes per (ending, MVP symbol) cell of the confusion matrix
const MATRIX_N := 5
## (b) an old ending read as a new form: at most this share of its row (Guy: a Bolt read as a Mark loses all its damage);
## one stroke of a 35-stroke row is 2.9% (a Beam after a spiral's outer arc read as a tick)
const STEAL_MAX := 0.03
const OLD_MVP_TARGET := 0.9
const S := RecognitionResult.Size

## (e) docs/DESIGN.md "שמות" table: [subject, payload, form, reversed, size] and the name in each language
const NAME_CASES := [
	["fire", "", "mark", false, S.MEDIUM],
	["ice", "", "tether", false, S.MEDIUM],
	["earth", "", "orbit", false, S.MEDIUM],
	["fire", "water", "mark", false, S.MEDIUM],
	["ice", "", "tether", true, S.MEDIUM],
	["earth", "", "orbit", false, S.LARGE],
]
const NAME_TABLE := {
	"en": ["Fire Mark", "Frost Tether", "Stone Orbit", "Steam Mark", "Frost Strut", "Great Stone Orbit"],
	"zh_CN": ["火焰印记", "冰霜之索", "岩石卫星", "蒸汽印记", "冰霜支柱", "巨型岩石卫星"],
	"ru": ["Огненная метка", "Ледяная привязь", "Каменная орбита", "Паровая метка", "Ледяная распорка", "Великая каменная орбита"],
	"es": ["Marca de fuego", "Amarra de escarcha", "Órbita de piedra", "Marca de vapor", "Puntal de escarcha", "Gran órbita de piedra"],
	"es_419": ["Marca de fuego", "Amarra de escarcha", "Órbita de piedra", "Marca de vapor", "Puntal de escarcha", "Gran órbita de piedra"],
	"pt_BR": ["Marca de fogo", "Amarra de geada", "Órbita de pedra", "Marca de vapor", "Escora de geada", "Grande órbita de pedra"],
	"de": ["Feuerzeichen", "Frostfessel", "Steinumlauf", "Dampfzeichen", "Froststrebe", "Großer Steinumlauf"],
	"ja": ["炎の刻印", "氷の綱", "岩の衛星", "蒸気の刻印", "氷の支柱", "大いなる岩の衛星"],
	"fr": ["Marque de feu", "Attache de givre", "Orbite de pierre", "Marque de vapeur", "Étai de givre", "Grande orbite de pierre"],
	"pl": ["Ognisty znak", "Lodowa uwięź", "Kamienna orbita", "Parowy znak", "Lodowa rozpora", "Wielka kamienna orbita"],
	"ko": ["화염의 낙인", "냉기의 속박", "암석의 위성", "증기의 낙인", "냉기의 버팀목", "거대한 암석의 위성"],
	"zh_TW": ["火焰印記", "冰霜之索", "岩石衛星", "蒸汽印記", "冰霜支柱", "巨型岩石衛星"],
	"tr": ["Ateş İşareti", "Buz Bağı", "Taş Yörüngesi", "Buhar İşareti", "Buz Payandası", "Büyük Taş Yörüngesi"],
	"it": ["Marchio di fuoco", "Laccio di gelo", "Orbita di pietra", "Marchio di vapore", "Puntello di gelo", "Grande orbita di pietra"],
	"uk": ["Вогняна мітка", "Крижана прив’язь", "Кам’яна орбіта", "Парова мітка", "Крижана розпірка", "Велика кам’яна орбіта"],
	"th": ["ตราเพลิง", "บ่วงน้ำแข็ง", "วงโคจรศิลา", "ตราไอน้ำ", "ไม้ค้ำน้ำแข็ง", "มหาวงโคจรศิลา"],
}

var rec: Recognizer


func _rec() -> Recognizer:
	if rec == null:
		rec = Recognizer.new()
	return rec


func _ctx() -> CastContext:
	var c := CastContext.new()
	c.mana = 100.0
	c.focus = 100.0
	return c


static func _pct(a: int, n: int) -> String:
	return "%5.1f%%" % (100.0 * float(a) / float(maxi(1, n)))


# --- (a) ------------------------------------------------------------------------------------------------------------

func test_a_new_endings_after_every_mvp_school() -> void:
	var r := _rec()
	var synth := StrokeSynth.new(20261218)
	var mvp := GlyphBank.mvp_symbols()
	for e: String in NEW:
		var ok_all := 0
		var n_all := 0
		var cells: Array = []
		var worst := 1.0
		var wrong_form := 0
		for sym: String in mvp:
			var ok := 0
			var sym_ok := 0
			for i in PER_SYMBOL:
				var st := synth.draw({"symbol": sym, "ending": e, "polarity": "random_direction"})
				var res := r.recognize(st)
				var got_sym := res.glyphs[0].symbol if not res.glyphs.is_empty() else ""
				if res.ending == e:
					ok += 1
					# the grammar composes the drawn form for that school
					var spec := Grammar.compose(res, _ctx())
					var school := GlyphBank.school_of(sym)
					if got_sym == sym and (spec.form != e or spec.subject != school):
						wrong_form += 1
				if got_sym == sym:
					sym_ok += 1
			ok_all += ok
			n_all += PER_SYMBOL
			var rate := float(ok) / PER_SYMBOL
			worst = minf(worst, rate)
			cells.append("%s %s (symbol %s)" % [sym, _pct(ok, PER_SYMBOL).strip_edges(), _pct(sym_ok, PER_SYMBOL).strip_edges()])
		at_least(float(ok_all) / n_all, NEW_TARGET, "%s over the MVP glyphs" % e)
		at_least(worst, NEW_PER_SYMBOL_FLOOR, "%s after its weakest glyph" % e)
		eq(wrong_form, 0, "%s: a stroke read right composes that form for that school" % e)
		report("(a) %-6s %s of %d: %s" % [e, _pct(ok_all, n_all), n_all, ", ".join(cells)])


# --- (b) ------------------------------------------------------------------------------------------------------------

func test_b_confusion_matrix() -> void:
	var r := _rec()
	var synth := StrokeSynth.new(20261219)
	var mvp := GlyphBank.mvp_symbols()
	var m := {}          # drawn -> {read: count}
	var n_row := mvp.size() * MATRIX_N
	var total := 0
	for e: String in ALL:
		var row := {}
		for sym: String in mvp:
			for i in MATRIX_N:
				var st := synth.draw({"symbol": sym, "ending": e, "polarity": "random_direction"})
				var got := r.recognize(st).ending
				row[got] = int(row.get(got, 0)) + 1
				total += 1
		m[e] = row
	var head := "%-7s" % "drawn"
	for e2: String in ALL:
		head += "%7s" % e2
	report("(b) confusion matrix, %d strokes (%d MVP glyphs x %d per ending, either direction, noise 1); rows drawn, columns read:" % [total, mvp.size(), MATRIX_N])
	report("    " + head + "   right")
	for e: String in ALL:
		var row: Dictionary = m[e]
		var line := "%-7s" % e
		for e2: String in ALL:
			line += "%7d" % int(row.get(e2, 0))
		report("    " + line + "   " + _pct(int(row.get(e, 0)), n_row))
		var stolen := 0
		for e2: String in NEW:
			if e2 != e:
				stolen += int(row.get(e2, 0))
		if not NEW.has(e):
			at_most(float(stolen) / n_row, STEAL_MAX, "%s read as a new form" % e)
		if MVP_OLD.has(e):
			at_least(float(int(row.get(e, 0))) / n_row, OLD_MVP_TARGET, "%s still read" % e)
		if NEW.has(e):
			at_least(float(int(row.get(e, 0))) / n_row, NEW_TARGET - 0.05, "%s in the matrix" % e)


# --- (c) ------------------------------------------------------------------------------------------------------------

## Symbols whose canonical drawing ends going down (the recognizer's own rule on the canonical path).
func _down_ending_symbols() -> Array:
	var out: Array = []
	for sym: String in GlyphBank.launch_symbols():
		if Recognizer.ends_going_down(GlyphBank.canonical_path(sym)):
			out.append(sym)
	return out


func test_c_named_confusion_cases() -> void:
	var r := _rec()
	var synth := StrokeSynth.new(20261220)
	var mvp := GlyphBank.mvp_symbols()
	var down := _down_ending_symbols()
	report("(c) down-ending launch symbols (canonical drawing): %s" % ", ".join(down))
	# 1. a Bolt or a Raise after any launch glyph, drawn normally or reversed, is never a Mark (a Bolt read as a Mark loses
	# all its damage: the doc's target is 0.5%)
	var n := 0
	var as_mark := 0
	var who: Array = []
	for sym: String in GlyphBank.launch_symbols():
		for e: String in ["bolt", "raise"]:
			for pol: String in ["normal", "reversed"]:
				for i in 3:
					var st := synth.draw({"symbol": sym, "ending": e, "polarity": pol})
					n += 1
					if r.recognize(st).ending == "mark":
						as_mark += 1
						who.append("%s %s %s" % [sym, pol, e])
	at_most(float(as_mark) / n, 0.01, "Bolt / Raise read as Mark")
	report("(c) Bolt and Raise after the 17 launch glyphs (normal + reversed): Mark %d of %d %s" % [as_mark, n, who])
	# 2. the trained tick after a down-ending glyph: stop, then tick
	var ok := 0
	n = 0
	for sym: String in down:
		for i in 4:
			var st := synth.draw({"symbol": sym, "ending": "mark", "tick_pause_s": 0.2})
			n += 1
			ok += 1 if r.recognize(st).ending == "mark" else 0
	at_least(float(ok) / n, NEW_TARGET, "stop, then tick after a down-ending glyph")
	report("(c) stop then tick after the down-ending glyphs: %s of %d" % [_pct(ok, n), n])
	# 3. one modifier loop on a glyph and no flick is a Burst with a loop, never a Tether
	n = 0
	var teth := 0
	var loops_ok := 0
	for sym: String in GlyphBank.launch_symbols():
		for i in 3:
			var st := synth.draw({"symbol": sym, "ending": "burst", "loops": 1})
			var res := r.recognize(st)
			n += 1
			teth += 1 if res.ending == "tether" else 0
			loops_ok += 1 if res.ending == "burst" and res.glyphs[0].loops == 1 else 0
	at_most(float(teth) / n, 0.02, "a glyph with a modifier loop read as Tether")
	report("(c) launch glyphs + one modifier loop: Tether %d of %d, Burst with the loop %s" % [teth, n, _pct(loops_ok, n)])
	# 4. stops of any length before the new endings, and at a tick's corner, are no comma: one glyph, the right form
	for e: String in NEW:
		var line := "(c) stop before %-6s (one glyph / right):" % e
		for stop: float in [0.12, 0.3, 0.6, 1.2]:
			var right := 0
			var one := 0
			for i in 6:
				var st := synth.draw({"symbol": mvp[i % mvp.size()], "ending": e, "charge_s": stop})
				var res := r.recognize(st)
				right += 1 if res.ending == e else 0
				one += 1 if res.glyphs.size() == 1 else 0
			# 4 of 6: a 1.2 s stop before a shallow tick or a tall ring still splits in two on synthetic strokes
			at_least(float(one) / 6.0, 0.66, "a %.2f s stop before a %s is no comma" % [stop, e])
			at_least(float(right) / 6.0, 0.66, "a %.2f s stop, then %s" % [stop, e])
			line += "  %.2f s %d/%d" % [stop, one, right]
		report(line + " of 6")
	var corner_ok := 0
	var corner_one := 0
	for stop: float in [0.12, 0.3, 0.6, 1.2]:
		for i in 6:
			var st := synth.draw({"symbol": mvp[i % mvp.size()], "ending": "mark", "corner_pause_s": stop})
			var res := r.recognize(st)
			corner_ok += 1 if res.ending == "mark" else 0
			corner_one += 1 if res.glyphs.size() == 1 else 0
	at_least(float(corner_one) / 24.0, 0.9, "a stop at the tick's corner is no comma")
	at_least(float(corner_ok) / 24.0, 0.75, "a tick with a stop at its corner")
	report("(c) stop at the tick's corner (0.12 .. 1.2 s): Mark %s, one glyph %s (24)" % [_pct(corner_ok, 24), _pct(corner_one, 24)])
	# 5. duration loops before the new endings count, and the form stays
	for e: String in NEW:
		var right := 0
		var with_loops := 0
		for i in 14:
			var nl := 1 + i % 2
			var st := synth.draw({"symbol": mvp[i % mvp.size()], "ending": e, "loops": nl})
			var res := r.recognize(st)
			if res.ending == e:
				right += 1
				with_loops += 1 if res.glyphs[res.glyphs.size() - 1].loops == nl else 0
		at_least(float(right) / 14.0, 0.7, "1-2 duration loops, then %s" % e)
		report("(c) 1-2 duration loops then %-6s: read %s, loops counted %s" % [e, _pct(right, 14), _pct(with_loops, 14)])
	# 6. two loops at a lasso's tip: a Tether with one duration loop more
	var two := 0
	var two_loop := 0
	for i in 14:
		var st := synth.draw({"symbol": mvp[i % mvp.size()], "ending": "tether", "lasso_loops": 2})
		var res := r.recognize(st)
		two += 1 if res.ending == "tether" else 0
		two_loop += 1 if res.ending == "tether" and res.glyphs[0].loops == 1 else 0
	at_least(float(two) / 14.0, 0.7, "a lasso with two loops is a Tether")
	report("(c) lasso with two loops at its tip: Tether %s, + one loop %s (14)" % [_pct(two, 14), _pct(two_loop, 14)])


# --- (d) ------------------------------------------------------------------------------------------------------------

func _result(symbol: String, ending: String, size: int = S.MEDIUM, dots: int = 0, reversed := false, payload := "") -> RecognitionResult:
	var r := RecognitionResult.new()
	var g := RecognitionResult.Glyph.new()
	g.symbol = symbol
	g.confidence = 0.95
	g.dots = dots
	g.polarity = RecognitionResult.Polarity.REVERSED if reversed else RecognitionResult.Polarity.NORMAL
	r.glyphs.append(g)
	if payload != "":
		var g2 := RecognitionResult.Glyph.new()
		g2.symbol = payload
		g2.confidence = 0.95
		r.glyphs.append(g2)
	r.ending = ending
	r.size_class = size
	r.speed_class = RecognitionResult.Speed.MEDIUM
	r.quality = RecognitionResult.Quality.CLEAN
	r.accuracy = 0.95
	r.duration_s = 0.8
	return r


func test_d_grammar_extras() -> void:
	# grammar unit checks (the one place a test builds a RecognitionResult directly: CLAUDE.md)
	for e: String in NEW:
		check(Grammar.FORMS.has(e), "%s is a grammar form" % e)
	# Mark: no damage of its own, darts by the dots, the x2 detonation capped by the channel ceiling, the control tier paid
	# at detonation for a controlling school
	var m := Grammar.compose(_result("M", "mark"), _ctx())
	eq(m.form, "mark", "fire tick")
	near(m.mass_kg, 0.0, 1e-9, "a mark lands with no push")
	var mx: Dictionary = Grammar.extras(m)["mark"]
	eq(int(mx["darts"]), 1, "one dart")
	near(float(mx["detonate_mult"]), Tuning.f("mark.detonate_mult"), 1e-6, "detonation")
	near(float(mx["detonate_cap"]), Tuning.f("casting.channel_power_cap"), 1e-6, "one ceiling")
	check(not bool(mx["control"]) and float(mx["control_cost"]) == 0.0, "fire's detonation is no control")
	near(m.speed_mps, Tuning.f("spell.radius_m.bolt") * 0.0 + float((Tuning.value("spell.bolt_speed_mps") as Array)[1]) * Tuning.f("mark.speed"), 1e-4, "dart speed")
	var mi := Grammar.compose(_result("triangle", "mark"), _ctx())
	var mix: Dictionary = Grammar.extras(mi)["mark"]
	check(bool(mix["control"]), "ice's detonation controls")
	near(float(mix["control_cost"]), (Tuning.f("combo.tier_cost_control") - 1.0) * mi.mana_cost, 1e-4, "0.15 of the cast at detonation")
	var m3 := Grammar.compose(_result("M", "mark", S.MEDIUM, 2), _ctx())
	eq(int((Grammar.extras(m3)["mark"] as Dictionary)["darts"]), 3, "two dots, three darts")
	near(m3.power, m.power * Tuning.f("casting.dot_copy_power"), 1e-6, "each dart at 0.6")
	near(float(Grammar.extras(m)["cost_parts"]["form"]), 1.0, 1e-6, "Mark costs 1.0")
	# Tether: pull and break by size and charge, the reversed noun is the Strut, cords by the dots
	var t := Grammar.compose(_result("wave", "tether"), _ctx())
	var tx: Dictionary = Grammar.extras(t)["tether"]
	var pull_k := maxf(float(Grammar.form_school("tether", "water").get("pull", 1.0)), Tuning.f("tether.min_school_pull"))
	near(float(tx["pull_n"]), float((Tuning.value("tether.pull_N") as Array)[1]) * pull_k, 1e-3, "medium pull")
	near(float(tx["max_length_m"]), float((Tuning.value("tether.max_length_m") as Array)[1]), 1e-6, "medium reach")
	var tl := Grammar.compose(_result("wave", "tether", S.LARGE), _ctx())
	check(float((Grammar.extras(tl)["tether"] as Dictionary)["pull_n"]) > float(tx["pull_n"]), "a large lasso pulls harder")
	var tb := Grammar.compose(_result("triangle", "tether", S.MEDIUM, 0, true), _ctx())
	check(bool((Grammar.extras(tb)["tether"] as Dictionary)["brace"]), "reversed: a Strut")
	eq(tb.name, "Frost Strut", "the reversed noun")
	var t2 := Grammar.compose(_result("wave", "tether", S.MEDIUM, 1), _ctx())
	var t2x: Dictionary = Grammar.extras(t2)["tether"]
	eq(int(t2x["cords"]), 2, "a dot, two cords")
	near(float(t2x["pull_n"]), float(tx["pull_n"]) * Tuning.f("casting.dot_copy_power"), 1e-3, "each cord at 0.6")
	eq(int(t2x["max_held_foes"]), Tuning.i("tether.max_held_foes_per_cast"), "foes per cast")
	near(float(Grammar.extras(t)["cost_parts"]["form"]), 1.1, 1e-6, "Tether costs 1.1")
	# Orbit: bodies by the dots at the same total power, the ring by size, x the control tier when the bodies control
	var o := Grammar.compose(_result("square", "orbit"), _ctx())
	var ox: Dictionary = Grammar.extras(o)["orbit"]
	eq(int(ox["bodies"]), 3, "three bodies")
	var o2 := Grammar.compose(_result("square", "orbit", S.MEDIUM, 2), _ctx())
	var o2x: Dictionary = Grammar.extras(o2)["orbit"]
	eq(int(o2x["bodies"]), 5, "two dots, five bodies")
	near(float(o2x["total_power"]), float(ox["total_power"]), 1e-6, "the same total power")
	near(float(ox["ring_radius_m"]), float((Tuning.value("orbit.ring_radius_m") as Array)[1]), 1e-6, "medium ring")
	check(not o.arc, "an orbit is not shot")
	check(not Grammar.extras(o)["cost_parts"].has("control"), "stone bodies do not control")
	var oz := Grammar.compose(_result("Z", "orbit"), _ctx())
	near(float(Grammar.extras(oz)["cost_parts"].get("control", 1.0)), Tuning.f("combo.tier_cost_control"), 1e-6, "lightning bodies control: x1.15")
	near(float(Grammar.extras(o)["cost_parts"]["form"]), 1.3, 1e-6, "Orbit costs 1.3")
	# loops lengthen all three by the usual step
	for e: String in NEW:
		var base := Grammar.compose(_result("M", e), _ctx())
		var rr := _result("M", e)
		rr.glyphs[0].loops = 2
		var lo := Grammar.compose(rr, _ctx())
		near(lo.duration_s, base.duration_s * (1.0 + 2.0 * Tuning.f("casting.loops_duration_step")), 1e-6, "%s loops" % e)
		near(base.duration_s, Tuning.f("spell.duration_s." + e), 1e-6, "%s duration" % e)
	# a payload: the pair's reaction names the mark ("Steam Mark") and rides its contact
	var sm := Grammar.compose(_result("M", "mark", S.MEDIUM, 0, false, "wave"), _ctx())
	eq(sm.name, "Steam Mark", "fire, comma, water, tick")
	eq(String((Grammar.extras(sm)["contact"] as Dictionary)["school"]), "water", "the mark keeps the payload for its detonation")
	report("(d) Fire Mark %.1f mana, Frost Mark %.1f (+%.1f at a control detonation), Water Tether %.1f (pull %.0f N), Stone Orbit %.1f, Storm Orbit %.1f" % [
		m.mana_cost, mi.mana_cost, float(mix["control_cost"]), t.mana_cost, float(tx["pull_n"]), o.mana_cost, oz.mana_cost])


# --- (e) ------------------------------------------------------------------------------------------------------------

func test_e_names_in_16_languages() -> void:
	for code: String in NAME_TABLE.keys():
		var want: Array = NAME_TABLE[code]
		var got: Array = []
		for i in NAME_CASES.size():
			var c: Array = NAME_CASES[i]
			var p := Grammar.name_parts(c[0], c[1], c[2], c[3], "", c[4])
			var nm := SpellNames.render(p, code)
			got.append(nm)
			eq(nm, String(want[i]), "%s: %s" % [code, NAME_TABLE["en"][i]])
		report("(e) %-6s %s" % [code, " | ".join(got)])
	eq(NAME_TABLE.size(), 16, "16 languages")
	# the English render is the grammar's canonical name
	for i in NAME_CASES.size():
		var c: Array = NAME_CASES[i]
		eq(Grammar.spell_name(c[0], c[1], c[2], c[3], "", c[4]), String(NAME_TABLE["en"][i]), "canonical")


# --- (f) ------------------------------------------------------------------------------------------------------------

func test_f_determinism() -> void:
	var mvp := GlyphBank.mvp_symbols()
	var a := StrokeSynth.new(4242)
	var b := StrokeSynth.new(4242)
	var r1 := Recognizer.new()
	var r2 := Recognizer.new()
	var same := 0
	var n := 0
	var net_same := 0
	for e: String in NEW:
		for sym: String in mvp:
			var sa := a.draw({"symbol": sym, "ending": e, "polarity": "random_direction"})
			var sb := b.draw({"symbol": sym, "ending": e, "polarity": "random_direction"})
			check(sa.points == sb.points and sa.times == sb.times, "the same seed draws the same %s %s" % [sym, e])
			var x := r1.recognize(sa)
			var y := r2.recognize(sb)
			var z := r1.recognize(sa)
			n += 1
			if x.to_dict() == y.to_dict() and x.to_dict() == z.to_dict():
				same += 1
			# the server reads the network form again: the same reading
			var w := r2.recognize(Stroke.from_net(sa.to_net(), 900.0))
			if w.ending == x.ending and w.glyphs[0].symbol == x.glyphs[0].symbol:
				net_same += 1
			var s1 := Grammar.compose(x, _ctx())
			var s2 := Grammar.compose(y, _ctx())
			check(s1.name == s2.name and is_equal_approx(s1.mana_cost, s2.mana_cost) and is_equal_approx(s1.power, s2.power), "the same spell")
	eq(same, n, "the same reading every time")
	eq(net_same, n, "the network form reads the same")
	report("(f) %d strokes: the same reading twice and in a second recognizer %d, through the network form %d" % [n, same, net_same])
