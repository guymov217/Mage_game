extends "res://tests/pair_robe_kit.gd"
const Pins := preload("res://scripts/duel/wand_parts.gd")
const BATCH := ["iron_slip"]


func test_iron_slip_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.iron_slip), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "water then metal")
	await forms_on_a_man(BATCH)


func test_iron_slip_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("iron_slip")


func test_iron_slip_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "water" and c.spec.payload == "metal" and c.spec.form == form, "paid " + form)


func test_iron_slip_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.iron_slip)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_iron_slip_pins_only() -> void:
	for code in 64:
		t.eq(Pins.iron_pin(code), code in [2, 18, 34, 50], "only Lead + Plain, independent of the gem")
	t.check(not Pins.iron_pin(66), "unvalidated builds never grant a pin")


func test_iron_slip_same_wand_back() -> void:
	var m := await duel({"wands":[0, 2]})
	await lane(m, 5.0)
	var wizard := m.wizard(1)
	var f := wizard.f
	var w := wizard.held_wand()
	var layer := w.collision_layer
	var c := await cast_pair(m, BOOK.iron_slip, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("slip")), "wet hand releases the iron pin"):
			t.check(w.holder == null and wizard.held_wand() == null, "wand truly leaves the hand")
			t.check(not RuneTrap.claim_control(f, 0.1), "the disarm claims one shared immunity")
			if t.check(await until(2 * HZ, func(): return marks.has("caught")), "the owner receives the wand in time"):
				t.check(wizard.held_wand() == w and w.holder == f and not w.freeze and w.collision_layer == layer, "same weapon, holder and collision state")
				var meters := float(marks.get("skid_m", 0.0))
				t.check(meters > 0.17 and meters <= Tuning.f("combo.disarm_max_m") + 0.01, "wet slide actually moved and stopped inside its cap")
				var reply := await rival_casts(m, BOOK.iron_slip)
				t.check(_paid(reply), "the recovered hand can draw a paid spell again")
	await Kit.close(self, m)


func test_iron_slip_oak_keeps_the_tug() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var wizard := m.wizard(1)
	var w := wizard.held_wand()
	var c := await cast_pair(m, BOOK.iron_slip, "bolt", wizard.f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("wood")), "wood cannot release"):
			t.check(not marks.has("slip") and wizard.held_wand() == w, "oak stays in hand")
			t.check(float(marks.get("tug_Ns", 0.0)) > 0.05 and marks.has("wash"), "a real sideways tug and wetness remain useful")
			var at: Vector3 = c.tugs[0].goal
			pairs_of(m).touch("lightning", "blunt", at)
			await Kit.steps(self, 5)
			t.check(marks.has("grounded") and c.tugs.is_empty(), "lightning ends the magnetism")
	await Kit.close(self, m)


func test_iron_slip_dry_hand_beats_pin() -> void:
	var m := await duel({"wands":[0, 2]})
	await lane(m, 5.0)
	var wizard := m.wizard(1)
	var w := wizard.held_wand()
	var c := await cast_pair(m, BOOK.iron_slip, "bolt", wizard.f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("wash")), "the paid jet soaks the hand"):
			await Kit.steps(self, 4)
			var fore: VoxelPart = wizard.f.arm[wizard.wand_side()].fore
			t.check(float(Matter.current.read(fore).wet) >= float(c.cfg.wet_grip), "grip was in the spray")
			Matter.current.add_part(fore, "wet", -1.0)
			await Kit.steps(self, HZ / 3)
			t.check(marks.has("dry_grip") and not marks.has("slip") and wizard.held_wand() == w, "a dry grip keeps even an iron pin")
	await Kit.close(self, m)


func test_iron_slip_ice_ends_slide_and_zone_recall() -> void:
	var m := await duel({"wands":[0, 2]})
	await lane(m, 5.0)
	var wizard := m.wizard(1)
	var w := wizard.held_wand()
	var c := await cast_pair(m, BOOK.iron_slip, "bolt", wizard.f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return float(marks.get("skid_m", 0.0)) > 0.12), "wand is skidding"):
			var spot: Vector3 = c.loose[0].at
			var was := float(marks.skid_m)
			pairs_of(m).touch("ice", "blunt", spot)
			await Kit.steps(self, 5)
			t.check(c.ice != null and c.ice.has(spot) and not c.wet_at(spot), "ice replaces wet cells")
			t.eq(float(marks.skid_m), was, "no more sliding after freeze")
			c.retire()
			await Kit.steps(self, 3)
			t.check(wizard.held_wand() == w and w.holder == wizard.f and not w.freeze, "zone retirement also gives the wand back")
	await Kit.close(self, m)
