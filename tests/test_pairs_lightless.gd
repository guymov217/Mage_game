extends "res://tests/pair_robe_kit.gd"
const BATCH := ["lightless"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("lightless")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.lightless)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_light_counter_bends_the_actual_wisp() -> void:
	var m := await duel()
	await lane(m,7.0)
	var c := await cast_pair(m,BOOK.lightless,"bolt",m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(),"paid dark wisp"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var events: Dictionary = c.told
		t.check(c.release_look().light == Color.BLACK and c.glows().is_empty(),"neither a release lamp nor a travel glow")
		pairs_of(m).touch("light","flash",p.pos)
		var after := p.vel
		t.check(events.has("turned") and c.look.bright and before.angle_to(after) > 0.45 and after.length() < before.length(),"a real speed loss and turn")
		pairs_of(m).touch("light","flash",p.pos)
		t.check(p.vel.is_equal_approx(after),"a single flash cannot steer twice")
		await Kit.steps(self,HZ)
		t.check(not events.has("paid_off"),"the former target is missed")
	await Kit.close(self,m)


func test_live_dark_front_no_lamp_then_water() -> void:
	var m := await duel()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.lightless,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before,"paid shadow then fire"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("black")), "a live black fire reaches the body"):
			var p: VoxelPart = events.black
			t.check(ClothLayer.on_fire(f) and not c.marks.is_empty() and not c.marks.front().spots.is_empty(),"the flame is real burning matter")
			var spent := float(c.left_for(f))
			pairs_of(m).touch("light","flash",p.global_position)
			t.check(events.has("visible") and not events.has("turned") and ClothLayer.on_fire(f),"light reveals the moving char without dousing it")
			await Kit.steps(self,9)
			t.check(not p._has_glow(1) and c.glows().is_empty() and c.left_for(f) == spent,"no lamp, glowing voxel or extra strike")
			pairs_of(m).touch("water","wet",p.global_position)
			await Kit.steps(self,10)
			t.check(events.has("doused") and not ClothLayer.on_fire(f),"water actually puts out the dark flame")
	await Kit.close(self,m)


func test_the_wisp_burns_wood_and_cannot_touch_the_wizard_behind_it() -> void:
	var m := await duel()
	await lane(m,6.1)
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4,2.5,0.29)
	var b := Breakable.make(m.court,"ac_low_wall","wood",foot_of(f) - Vector3.RIGHT * 1.97,PI * 0.5,shape,UP * 1.25,[],{},false)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK.lightless,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before,"paid bolt aimed through a real wooden panel"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("wood")), "a real prop catches"):
			var fire: Dictionary = Matter.current.surface.fires[b.pid]
			t.check(fire.get("lightless",false) and Matter.current.prop_state(b).burning and not events.has("paid_off"), "char spreads only on the cover and stays dark")
			pairs_of(m).touch("water","wet",fire.at)
			t.check(not Matter.current.prop_state(b).burning and not Matter.current.surface.fires.has(b.pid),"soaking a board ends its dark fire")
	await Kit.close(self,m)
