extends "res://tests/pair_robe_kit.gd"
const BATCH := ["looking_glass"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("looking_glass")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.looking_glass)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_only_the_reflection_reverses_a_step_and_light_clears_it() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var w := m.wizard(1)
	var f := w.f
	var c := await cast_pair(m, BOOK.looking_glass, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid mirror jet"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("mirror") and events.has("washed")), "the real jet reached the body and the floor"):
			await Kit.steps(self, HZ / 2)
			t.check(not events.has("wink") and not f.has_meta(&"psychic_step"), "eyes on the caster leave the step alone")
			t.check(not c.pool.under(f).is_empty(), "the wash spread under the boots")
			var wet: VoxelPart = events.washed
			t.check(float(Matter.current.read(wet).wet) > 0.0, "the struck part really is wet")
			aim_at(m, foot_of(f) + Vector3.LEFT * 0.43, 1)
			var yaw := w.face_yaw
			var pitch := float(m.inputs[1].cam.pitch)
			if t.check(await until(HZ/2, func(): return events.has("wink")), "eyes in the water, the reflection winks"):
				var wish := Vector3(0.66,0.0,0.39)
				w.move_world = wish
				var before := w.drive_input()
				t.check(f.has_meta(&"psychic_step") and w.move_world == wish and is_equal_approx(w.face_yaw,yaw), "the forced step never overwrites movement intent or aim")
				t.check(is_equal_approx(pitch, float(m.inputs[1].cam.pitch)), "the camera stays where the player left it")
				pairs_of(m).touch("light","flash",f.head.global_position)
				var after := w.drive_input()
				w.move_world = Vector3.ZERO
				var a := Vector2(before.mx,before.mz)
				var b := Vector2(after.mx,after.mz)
				t.check(a.length() > 0.4 and a.is_equal_approx(-b), "only the voluntary walk reverses")
				t.check(events.has("clarity") and not f.has_meta(&"psychic_step"), "light immediately restores the walk")
				await Kit.steps(self,HZ)
				t.check(not f.has_meta(&"psychic_step") and c._used.size() == 1, "a second glance cannot refresh the same cast")
	await Kit.close(self,m)


func test_jump_and_land_breaks_the_reflection_without_drying_the_floor() -> void:
	var m := await duel()
	await lane(m,5.0)
	var w := m.wizard(1)
	var f := w.f
	var c := await cast_pair(m,BOOK.looking_glass,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before,"a second paid mirror"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("mirror")), "a fresh pool"):
			await Kit.steps(self,HZ/2)
			t.check(w.jump(), "the splash does not take the jump")
			if t.check(await until(2*HZ,func(): return events.has("stamped")), "the landing actually stamps the surface"):
				t.check(c.wet_at(events.stamped), "water remains after stamping")
				aim_at(m,foot_of(f) + Vector3.LEFT * 0.48,1)
				await Kit.steps(self,HZ/2)
				t.check(not events.has("wink"),"broken water cannot catch his glance")
	await Kit.close(self,m)


func test_ice_deflects_a_jet_or_breaks_the_settled_surface() -> void:
	for flying: bool in [false,true]:
		var m := await duel()
		await lane(m,6.1)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK.looking_glass,"bolt",f.torso.global_position)
		if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(), "an actual airborne jet"):
			var events: Dictionary = c.told
			if flying:
				var p: SolidPieces.Piece = c.thrown[0]
				var before := p.vel
				pairs_of(m).touch("ice", "cold", p.pos)
				t.check(events.has("deflected") and p.vel.angle_to(before) > 0.52, "ice knocks the jet off its line")
				await Kit.steps(self,HZ)
				t.check(not events.has("paid_off"), "no splash on a missed target")
			elif t.check(await until(HZ, func(): return events.has("mirror")), "the jet reaches his boots"):
				await Kit.steps(self,HZ/2)
				var spot := foot_of(f)
				pairs_of(m).touch("ice","cold",spot)
				t.check(events.has("frozen") and not c.wet_at(spot), "ice kills the conducting mirror")
				aim_at(m,spot + Vector3.LEFT * 0.47,1)
				await Kit.steps(self,HZ/2)
				t.check(not events.has("wink"), "frozen water will not invert the viewer")
		await Kit.close(self,m)
