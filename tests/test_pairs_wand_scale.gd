extends "res://tests/size_wind_kit.gd"
const AQ := "wand_scale"
const ORDER := "psychic+size"


func test_duel_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[AQ]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER)
	await forms_on_a_man([AQ])


func test_moving_toad_forms() -> void:
	await forms_on_a_beast([AQ])
	await beast_bolt_and_coat(AQ)


func test_rival_and_ward() -> void:
	await from_the_other_seat([AQ])
	await windy_ward(AQ)


func test_twelve_metre_silhouette() -> void:
	await distinct_walls([AQ, "sight_edge"])


# This mantle equips the wielder. Measure it without an injected attack.
func _form(id: String, form: String) -> void:
	if form != "imbue":
		await super(id, form)
		return
	var m := await lab_match(BOOK[id])
	await lane(m, 5.0)
	var w := m.wizard(0)
	var rod := w.held_wand()
	var before := rod.mass
	var reach_before := rod.reach
	var rival := m.wizard(1).f
	var witness := _watch_sweep(pairs_of(m), m.casters[0], rival, id, form)
	var c := await cast_pair(m, BOOK[id], form, rival.torso.global_position, 0.16)
	if windy_paid(c, id, form) and t.check(not witness.is_empty(), "staff release witness") \
			and _paid_sweep(witness, m.casters[0], c, id + " staff") \
			and t.check(_story_receipt(c, id, form) and c.source == w.f, "the caster paid for this staff"):
		await Kit.steps(self, 30)
		var loaded := rod.mass
		var reach := rod.reach
		var ok: bool = t.check(c.coat > 0.0 and loaded > before and c.struck.is_empty(), "staff before any attacker")
		ok = t.check(w.held_wand() == rod and rod.holder == w.f and reach > reach_before
			and c.told.get("staff") == w.f.get_instance_id()
			and w.f.get_meta(&"aq_wand_scale", 0) == witness.release, "the same paid staff grows in the caster's hand") and ok
		ok = t.check(rival.alive and not witness.affected and not witness.landed and not rival.has_meta(&"aq_wand_scale"),
			"equipping the staff cannot hit the rival at a distance") and ok
		c.retire()
		ok = t.eq(rod.mass, before, "retire unequips the staff") and ok
		ok = t.check(rod.reach == reach_before and not w.f.has_meta(&"aq_wand_scale"), "staff reach and owner restored") and ok
		if ok:
			print("WAVE ", id, " ", form, " staff mass ", before, " -> ", loaded,
				" reach ", reach_before, " -> ", reach, " restored ", rod.mass, " ", rod.reach)
	await Kit.close(self, m)
