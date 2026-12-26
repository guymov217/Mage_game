extends RefCounted
## The same flick makes both forms. A stored ink trace has no timing, so
## the book, lesson and practice court spell out what to do at its tip.

static func form_name(form: String) -> String:
	if form == "beam" and Loc.code() == "en":
		return SpellNames.part(Grammar.ending("beam").noun)
	return Loc.t(form.capitalize())


static func comparison(separator := "    /    ") -> String:
	var timing := Loc.t("hold still for %.2f s") % Tuning.f("casting.beam_hold_s")
	return "%s · %s%s%s · %s" % [Loc.t("Bolt"), Loc.t("release now"), separator, form_name("beam"), timing]


static func aim(form: String, hand: String) -> String:
	if form == "beam":
		return Loc.t("Aim and hold the %s mouse button to fire.") % hand
	return Loc.t("Aim now. Click the %s mouse button to fire.") % hand
