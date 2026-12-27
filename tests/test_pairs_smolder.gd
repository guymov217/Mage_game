extends "res://tests/pair_robe_kit.gd"
const BATCH := ["smolder"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("smolder")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.smolder)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_doused_robe_relights_but_the_hit_does_not_repeat() -> void:
	var m := await duel()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.smolder,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before,"paid fire then shadow"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("soot") and events.has("ember")), "touch, one sight claim and ignition"):
			var floor_at: Vector3 = c.banks[0].at
			var paid := float(c.left_for(f))
			var a: Vector3 = m.wizard(0).f.torso.global_position
			t.check(c.obscures(a,f.torso.global_position) and c.hides_trace(m.wizard(0),m.wizard(1)),"the same bank hides a rival's trace from human and bot")
			for p: VoxelPart in f.parts:
				Matter.douse_part(p)
			t.check(not ClothLayer.on_fire(f),"put out the robe only")
			f.teleport(floor_at,true)
			t.check(await until(HZ * 2,func(): return events.has("relit") and ClothLayer.on_fire(f)),"standing in live coals relights real material")
			t.check(is_equal_approx(c.left_for(f),paid) and c._claims.size() == 1,"no new impulse, damage budget or control")
			pairs_of(m).touch("light","flash",floor_at + UP * 0.74)
			t.check(events.has("shown") and not c.obscures(a,f.torso.global_position),"light opens a view without putting out the field")
			pairs_of(m).touch("water","wet",floor_at + UP * 0.54)
			t.check(events.has("drowned") and c.faces.is_empty() and not c.hazard(floor_at).is_finite(),"flooding leaves harmless grey haze")
			for p: VoxelPart in f.parts:
				Matter.douse_part(p)
			await Kit.steps(self,HZ + 16)
			t.check(not ClothLayer.on_fire(f),"no relight from drowned coals")
	await Kit.close(self,m)


func test_wind_lowers_and_carries_the_actual_canopy() -> void:
	var m := await duel()
	await lane(m,6.0)
	var c := await cast_pair(m,BOOK.smolder,"nova",m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.banks.is_empty(),"paid smoke nova"):
		var e: Dictionary = c.banks.front()
		var at: Vector3 = e.at
		var high := float(c.height(e))
		pairs_of(m).touch("air","gust",at + UP * 0.64 - Vector3.RIGHT * 0.29)
		await Kit.steps(self,12)
		t.check(c.told.has("thinned") and c.height(e) < high * 0.6 and at.distance_to(e.at) > 0.04,"the upwind edge clears in the real world")
	await Kit.close(self,m)
