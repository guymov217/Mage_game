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
	var c := await cast_pair(m, BOOK[id], form, m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, id, form):
		await Kit.steps(self, 30)
		t.check(c.coat > 0.0 and rod.mass > before and c.struck.is_empty(), "staff before any attacker")
		c.retire()
		t.eq(rod.mass, before, "retire unequips the staff")
	await Kit.close(self, m)
