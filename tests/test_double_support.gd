extends Node
## Exercise the live lab's shared-contact callback. The sweep itself and its
## actual two-glyph input are covered separately in test_school_bolt.
const Kit := preload("res://tests/duel_c_kit.gd")
const Lab := preload("res://scripts/duel/school_bolt.gd")
const Support := preload("res://scripts/duel/double_support.gd")
const LAB := {"mode": "bot", "party": true, "school_lab": true, "probe": true,
	"clear_lane": true, "round_s": 120.0, "final_test_at_s": 110.0}
var t


func test_life_and_blood_respect_the_existing_wounds() -> void:
	var f := Fighter.new()
	for i in 5:
		var p := VoxelPart.new()
		f.parts.append(p)
		f.add_child(p)
	f.torso = f.parts[0]
	var arm: VoxelPart = f.parts[1]
	var leg: VoxelPart = f.parts[2]
	var broken: VoxelPart = f.parts[3]
	var missing: VoxelPart = f.parts[4]
	t.eq(Support._pulse(null, f, 1.0), 0.0, "healthy body has no bonus pulse")
	arm.bleed = 2.0
	leg.artery = 1.0
	missing.severed = true
	missing.bleed = 9.0
	var pulse := Support._pulse(null, f, 1.0)
	t.check(is_equal_approx(pulse, f.blood_lost(3.0, Support.PULSE_S)), "one pulse across attached cuts")
	t.eq(arm.bleed, 2.0, "no permanent extra bleeding")
	arm.bleed = 100.0
	t.eq(Support._pulse(null, f, 1.0), Support.MAX_LOSS, "bounded across all limbs")
	f.blood = 2.0
	Support._pulse(null, f, 1.0)
	t.eq(f.blood, 1.0, "secondary pulse cannot directly kill")
	arm.fracture = 1
	leg.fracture = 1
	broken.fracture = 2
	broken.fractured = true
	broken.stump = true
	broken.stump_t = 0.4
	f.heart_t = 2.0
	f.dying = 3.0
	Support._mend(null, f, 2.0)
	t.eq(arm.fracture + leg.fracture, 1, "close one hairline fracture only")
	t.check(broken.fractured and broken.fracture == 2 and broken.stump, "no regrowth or broken bone repair")
	t.check(missing.severed and missing.bleed == 9.0, "no effects on detached limbs")
	t.eq(Support._pulse(null, f, 1.0), 0.0, "life stops ordinary, arterial and stump bleeding")
	t.eq([f.heart_t, f.dying], [2.0, 3.0], "no reset of critical injury timers")
	t.eq(f.blood, 3.0, "healing is paid once per cast")
	f.free()


func _hit(lab: Lab, school: String, target: Fighter, at: Vector3, twice := true, ward := false) -> void:
	var piece := SolidPieces.Piece.new()
	piece.school = school
	piece.caster = lab.duel.wizard(0).f
	piece.form = "bolt"
	piece.ward_hit = ward
	var hit := {"first": true, "body": target != null, "fighter": target, "part": target.torso if target != null else null,
		"at": at, "normal": Vector3.UP, "dir": Vector3.FORWARD, "floor": target == null}
	var shared := {"double": twice, "reverse": false, "effects": {school: 1.0}, "used": false}
	lab._impact(piece, hit, shared)
	# A second copy of the same cast must not spend the budget again.
	lab._impact(piece, hit, shared)


func test_lab_impact_and_ward_counterplay() -> void:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "enter lab")
	await Kit.steps(self, 48)
	var lab: Lab = m.court.get_node("PartyMagic").lab
	var a := m.wizard(0).f
	var b := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var pt := b.torso.global_position
	a.torso.bleed = 2.0
	_hit(lab, "life", null, pt)
	t.eq(a.torso.bleed, 0.0, "double Life on terrain closes caster's wounds")
	b.torso.bleed = 2.0
	var before := b.blood
	_hit(lab, "blood", b, pt, true, true)
	t.eq(b.blood, before, "Ward intercepts the whole pulse")
	_hit(lab, "blood", b, pt)
	t.check(is_equal_approx(before - b.blood, b.blood_lost(2.0, Support.PULSE_S)), "one extra beat through the lab")
	_hit(lab, "sound", b, pt)
	t.check(ci.trial_guard and ci.wizard.tip_light_off and ci.holds.is_empty(), "wand silenced without immobilising")
	var other_hand := 1 - ci.wand_hand()
	ci.press(other_hand)
	await Kit.steps(self, 3)
	t.check(ci.ward_held() and ci.trial_guard and not ci.wizard.tip_light_off, "raising Ward cleanses resonance")
	pt = b.torso.global_position
	_hit(lab, "lightning", null, pt + Vector3.RIGHT)
	var matter := m.court.matter
	t.eq(matter.read(b.torso).charge, 0.0, "Ward stops the jump from terrain")
	ci.unpress(other_hand)
	await Kit.steps(self, 3)
	t.check(not ci.trial_guard, "lowering Ward frees the wand")
	pt = b.torso.global_position
	_hit(lab, "lightning", null, pt + Vector3.RIGHT, false)
	_hit(lab, "lightning", null, pt + Vector3.RIGHT * 5.0)
	t.eq(matter.read(b.torso).charge, 0.0, "ordinary lightning needs a conductor and the double has a range limit")
	_hit(lab, "lightning", null, pt + Vector3.RIGHT)
	t.eq(matter.read(b.torso).charge, 1.0, "one visible dry hop from scenery")
	t.eq(matter.read(a.torso).charge, 0.0, "no jump back to the caster")
	await Kit.close(self, m)


func test_resonance_expires_and_cannot_chain() -> void:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "enter lab")
	await Kit.steps(self, 48)
	var lab: Lab = m.court.get_node("PartyMagic").lab
	var b := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var h := ci.wand_hand()
	t.check(ci.can_begin(h), "wand initially ready")
	_hit(lab, "sound", b, b.torso.global_position)
	ci.press(h)
	ci.unpress(h)
	t.check(not ci.drawing and not ci.can_begin(h), "cannot begin a fresh stroke")
	var half := ceili(Support.SILENCE_S * Engine.physics_ticks_per_second * 0.5)
	await Kit.steps(self, half)
	t.check(ci.trial_guard, "silence lasts for its short window")
	_hit(lab, "sound", b, b.torso.global_position)
	await Kit.steps(self, half + 4)
	t.check(ci.can_begin(h) and not ci.wizard.tip_light_off, "repetition did not extend the window")
	_hit(lab, "sound", b, b.torso.global_position)
	t.check(ci.can_begin(h), "shared immunity survives resonance")
	await Kit.close(self, m)
