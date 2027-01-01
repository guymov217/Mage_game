extends RefCounted
## The same flick makes both forms. A stored ink trace has no timing, so
## the book, lesson and practice court spell out what to do at its tip.

## Which way the pen leaves the last symbol, in symbols' sizes (y down): every book that draws an ending draws it from here.
const TAIL := {"wall": Vector2(0.52, 0.0), "rune": Vector2(0.0, 0.52), "raise": Vector2(0.0, -0.52), "bolt": Vector2(0.4, -0.36), "beam": Vector2(0.4, -0.36)}


static func form_name(form: String) -> String:
	if form == "beam" and Loc.code() == "en":
		return SpellNames.part(Grammar.ending("beam").noun)
	return Loc.t(form.capitalize())


static func comparison(separator := "    /    ") -> String:
	var timing := Loc.t("hold until it lights up")
	return "%s · %s%s%s · %s" % [Loc.t("Bolt"), Loc.t("release now"), separator, form_name("beam"), timing]


static func aim(form: String, hand: String) -> String:
	if form == "beam":
		return Loc.t("Aim and hold the %s mouse button to fire.") % hand
	return Loc.t("Aim now. Click the %s mouse button to fire.") % hand
