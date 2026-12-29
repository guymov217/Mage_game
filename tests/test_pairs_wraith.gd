extends "res://tests/dark_floor_kit.gd"
const ID := "wraith"
const ORDER := "shadow+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "wall", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func _check_stock(c: Node, f: Fighter, limb: VoxelPart, dark: bool) -> void:
	# Sample the same floor and sight rays used by the hunter before the bolt arrives.
	var floor_at: Vector3 = c.ground(limb.global_position)
	var origin: Vector3 = c.ground(f.torso.global_position + UP * 0.12)
	if not t.check(floor_at.is_finite() and origin.is_finite(), "stock and receiver have solid ground"):
		return
	var clear: bool = c.sees(origin + UP * 0.19, floor_at + UP * 0.18)
	var exposure := ShadeProbe.lux(c, floor_at)
	print("WRAITH_STOCK origin=", origin, " floor=", floor_at, " lux=", exposure,
		" clear=", clear, " room=", c.room_left(), " marks=", c.told.keys())
	t.check(clear and limb.global_position.distance_to(origin) <= float(c.cfg.stock_m), "open stock in range")
	t.check(c.room_left() and not c.told.has("pressure"), "free summon slot before impact")
	t.check(limb.severed and ShadeProbe.stock(c.court, floor_at), "detached stock is available")
	t.eq(ShadeProbe.unlit(c, floor_at), dark, "the actual floor has the intended lighting")


func test_actual_cold_limb_wakes_once_and_life_releases_its_slot() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m,6.2,5.0)
	dim_hall(m.court)
	var f := m.wizard(1).f
	# Stay in the clear lane at z=5, away from the column at (3, 3.5).
	var spot := f.torso.global_position.slide(UP) + Vector3.LEFT * 1.75
	var limb := cold_arm(m,spot)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		_check_stock(c, f, limb, true)
		t.check(ShadeProbe.stock(m.court,spot),"real detached stock")
		var reached := await until(HZ,func():return marks.has("wraith"))
		print("WRAITH_WAKE target=", f.get_instance_id(), " events=", marks.keys(),
			" foot=", marks.get("wraith"), " faded=", marks.get("faded"), " spent=", limb.has_meta(&"ossuary_spent"))
		t.eq(marks.get("pressure"), f.get_instance_id(), "paid bolt reached the intended receiver")
		if t.check(reached,"corpse shadow installed"):
			t.check(limb.has_meta(&"ossuary_spent") and not ShadeProbe.stock(m.court,spot),"no repeat harvest")
			t.eq(c.leases.size(),1,"one summon slot")
			if t.check(not c.hunters.is_empty(),"moving shadow exists"):
				var hunter: Dictionary = c.hunters[0]
				var from: Vector3 = hunter.at
				await Kit.steps(self,8)
				t.check(from.distance_to(hunter.at)>0.04,"the hand crawls along the floor")
				pairs_of(m).touch("life","bolt",hunter.at+UP*0.04)
				t.check(c.leases.is_empty() and c.hunters.is_empty(),"life frees the same slot")
	await Kit.close(self,m)


func test_lit_remains_and_no_free_summon() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	# Stay in the clear lane at z=5, away from the column at (3, 3.5).
	var at := f.torso.global_position.slide(UP) + Vector3.LEFT * 1.21
	var p := cold_arm(m,at)
	var lamp := hand_lamp(m.court,at+UP*1.7)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		_check_stock(c, f, p, false)
		t.check(not ShadeProbe.unlit(c,at),"the placed lamp lights the corpse")
		t.check(await until(HZ,func():return marks.has("pressure")),"dark wisp still touches")
		t.check(marks.has("bare") and not marks.has("wraith") and not p.has_meta(&"ossuary_spent"),"preserve lit stock")
	lamp.queue_free()
	await Kit.close(self,m)


func test_a_surface_hunter_reaches_a_boot_without_a_second_blow() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m,6.2,5.0)
	dim_hall(m.court)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	# Stay in the clear lane at z=5, away from the column at (3, 3.5).
	var spot := f.torso.global_position.slide(UP) + Vector3.LEFT * 1.12
	var limb := cold_arm(m,spot)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		_check_stock(c, f, limb, true)
		var reached := await until(2*HZ,func():return marks.has("ankle"))
		print("WRAITH_WAKE target=", f.get_instance_id(), " events=", marks.keys(),
			" foot=", marks.get("wraith"), " faded=", marks.get("faded"), " spent=", limb.has_meta(&"ossuary_spent"))
		t.eq(marks.get("pressure"), f.get_instance_id(), "paid bolt reached the intended receiver")
		if t.check(reached,"the hunter reaches the real target"):
			t.eq(marks.ankle,f.get_instance_id(),"same target")
			t.eq(hits.size(),1,"the grip cannot repeat the paid wisp")
			t.check(c.hunters.is_empty() and c.bound.size()==1 and c.leases.size()==1,"one summon becomes one grip")
			pairs_of(m).touch("light","bolt",c.bound[0].at+UP*0.11)
			t.check(c.bound.is_empty() and c.leases.is_empty(),"light releases the grasp")
	await Kit.close(self,m)
