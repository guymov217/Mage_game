extends "res://tests/dark_floor_kit.gd"
const ID := "burial"
const ORDER := "life+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pod_hit",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)



func test_a_late_arm_sinks_then_fire_reopens_an_empty_grave() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("planted")),"a living patch took root"):
			var at: Vector3 = marks.planted
			var p := cold_arm(m,at+Vector3.BACK*0.93)
			var original := p.global_position.y
			if t.check(await until(HZ,func():return p.has_meta(&"ossuary_spent")),"a late real limb was claimed"):
				await Kit.steps(self,HZ/2)
				t.check(not p.visible and p.freeze and p.collision_layer==0 and p.global_position.y<original-0.9,"actual detached geometry sank out of play")
				t.check(c.denies_raise(at) and not c.denies_raise(at+Vector3.FORWARD*4.7),"bounded denial")
				pairs_of(m).touch("fire","bolt",at)
				t.check(not c.denies_raise(at) and marks.has("opened"),"fire permits new stock without restoring old stock")
	await Kit.close(self,m)


func test_only_bone_matter_is_spent_in_the_mound() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.0,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*1.5
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("planted")),"the mound is rooted"):
			var items := []
			for material: String in ["bone","metal"]:
				var p := m.court.solid.spawn({"cls":material,"mat":"bone_chunk" if material=="bone" else "metal_needle","pos":marks.planted+UP*0.09,"vel":Vector3.ZERO,"heat":0.0})
				p.state = SolidPieces.REST
				items.append(p)
			await Kit.steps(self,HZ/3)
			t.check(items[0].state==SolidPieces.GONE and items[1].state!=SolidPieces.GONE,"ordinary loose iron survives")
			t.check(c.guards.is_empty(),"Burial never raises a substitute skeleton")
	await Kit.close(self,m)


func test_fresh_stock_inside_the_patch_is_unavailable_before_the_next_scan() -> void:
	const Bones := preload("res://scripts/duel/pairs/bone_hands.gd")
	const Frame := preload("res://scripts/duel/pairs/rib_walker.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m, 7.21, 5.0)
	var at := foot_of(m.wizard(1).f) + Vector3.LEFT * 2.7
	var c := await cast_pair(m, BOOK[ID], "raise", at)
	if windy_paid(c, ID, "raise"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("planted")), "one rooted patch"):
			var spot: Vector3 = notes.planted
			var chip := m.court.solid.spawn({"cls":"bone", "mat":"bone_chunk", "pos":spot + UP * 0.11,
				"mass_kg":0.52, "size_m":0.16, "vel":Vector3.ZERO, "heat":0.0})
			chip.state = SolidPieces.REST
			var frame := Frame.new()
			var outside := spot + Vector3.BACK * (Tuning.f("combo.burial.radius_m") + 0.42)
			t.check(Bones.buried(c, spot) and not Bones.buried(c, outside), "the patch is finite")
			t.check(Bones.nearest(c, outside, 3.8).is_empty() and not frame.can_stand(c, spot), "a search from outside cannot borrow buried stock or enter the frame")
			t.check(chip.state == SolidPieces.REST, "denying the search did not spend the chip")
			pairs_of(m).touch("fire", "bolt", spot)
			t.check(not Bones.buried(c, spot) and frame.can_stand(c, spot) and Bones.nearest(c, spot, 1.0).get("piece") == chip, "fire reopens both checks before the next scan")
			frame.free()
	await Kit.close(self, m)
