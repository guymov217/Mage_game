extends OrdanTest
## EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md 2.1, C1, and 10.1 "test_grammar_form_momentum"): every form carries a
## momentum, set by Grammar.compose in one place. Burst, Nova and Mark: mass x v_ref x form_k; Beam: a flux of that many N s per
## second (extra.flux); Wall and Rune: mass x the raise speed; Orbit: per body; Bolt and Raise unchanged. A large and a charged
## cast carry more.

const Ex := preload("res://tests/casting/spell_examples.gd")
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis", "lightning", "arcane"]


func _spec(school: String, form: String, size := RecognitionResult.Size.MEDIUM, charge_s := 0.0) -> SpellSpec:
	return Grammar.compose(Ex.result([Ex.glyph("M", school)], form, size, RecognitionResult.Speed.MEDIUM, charge_s), CastContext.new())


func _p(s: SpellSpec) -> float:
	return float(Grammar.extras(s).get("momentum", 0.0))


func _k(form: String) -> float:
	return float(((SpellContact.data().forms as Dictionary).get(form, {}) as Dictionary).get("form_k", 0.0))


func test_every_form_has_its_momentum() -> void:
	var v_ref := float(Tuning.arr("spell.bolt_speed_mps")[1])
	var raise := Tuning.f("spell.raise_speed_mps")
	for school: String in SCHOOLS:
		for form: String in ["burst", "nova", "mark"]:
			var s := _spec(school, form)
			if s == null or s.form != form:
				continue   # (Mark is on its own branch: an ending this branch does not know composes as a Burst)
			if form == "mark":
				# (the mark lands with no push: mass_kg and momentum 0, DESIGN "סימן: בלי נזק"; its weight against cover and
				# spells is extra.cover_momentum, mass x v_ref x form_k, spell_physics.md forms.mark)
				near(_p(s), 0.0, 1e-9, "%s mark: no push on a wizard" % school)
				check(float(Grammar.extras(s).get("cover_momentum", 0.0)) > 0.0, "%s mark: its cover momentum" % school)
				continue
			near(_p(s), s.mass_kg * v_ref * _k(form), 1e-3, "%s %s: mass x v_ref x form_k" % [school, form])
			check(_p(s) > 0.0, "%s %s carries momentum" % [school, form])
		var b := _spec(school, "beam")
		if b != null:
			var flux := float(Grammar.extras(b).get("flux", -1.0))
			near(flux, b.mass_kg * v_ref * _k("beam"), 1e-3, "%s beam: the flux" % school)
			near(_p(b), flux, 1e-6, "%s beam: momentum is the flux per second" % school)
		for form: String in ["wall", "rune"]:
			var w := _spec(school, form)
			if w != null:
				near(_p(w), w.mass_kg * raise, 1e-3, "%s %s: mass x raise speed" % [school, form])


func test_bolt_and_raise_are_unchanged() -> void:
	for school: String in SCHOOLS:
		var b := _spec(school, "bolt")
		check(_p(b) > 0.0, "%s bolt carries momentum" % school)
		near(_p(b), b.mass_kg * b.speed_mps, 0.05 * _p(b), "%s bolt: mass x speed (its sideways carry included)" % school)
		var r := _spec(school, "raise")
		if r != null:
			near(_p(r), r.mass_kg * Tuning.f("spell.raise_speed_mps"), 1e-3, "%s raise: mass x raise speed" % school)


func test_large_and_charged_carry_more() -> void:
	for school: String in SCHOOLS:
		for form: String in ["bolt", "burst", "beam", "nova"]:
			var m := _spec(school, form)
			var l := _spec(school, form, RecognitionResult.Size.LARGE)
			var c := _spec(school, form, RecognitionResult.Size.MEDIUM, Tuning.f("casting.full_charge_s"))
			if m == null or l == null or c == null:
				continue
			check(_p(l) > _p(m), "%s %s: large > medium (%.1f > %.1f)" % [school, form, _p(l), _p(m)])
			check(_p(c) > _p(m), "%s %s: charged > uncharged (%.1f > %.1f)" % [school, form, _p(c), _p(m)])
