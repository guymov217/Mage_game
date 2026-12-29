extends "res://tests/aperture_kit.gd"
const ID := "battlement"
const ORDER := "earth+size"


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
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func _shelter(m: DuelMatch) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(1.16,1.86,1.31)
	return Breakable.make(m.court,"ac_low_wall","stone",Vector3(0.0,0.033,5.0),0.0,box,Vector3.UP*0.93,[],{},false,17.0)


func test_exact_cover_and_occupied_restore() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,9.53,5.0)
		var block := _shelter(m)
		var basis0 := block.global_transform
		var aim := block.global_position+Vector3.UP*1.1
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func(): return notes.has("resized")),"solid contact"):
				t.eq(notes.course,block.pid,"only the support hit")
				await Kit.steps(self,HZ/3)
				var k := Tuning.f("size.payload_step_down" if back else "size.payload_step_up")
				t.check(is_equal_approx(block.global_basis.x.length(),k),"physical scale follows the actual final glyph")
				t.check(block.global_position.distance_to(basis0.origin)<0.012,"firm footing")
				var blocker: Breakable.Piece
				if back:
					blocker = hour_stone(m,Vector3(0.0,1.62,5.0))
					await Kit.steps(self,4)
				pairs_of(m).touch("size","bolt",aim)
				if back:
					await Kit.steps(self,HZ/4)
					t.check(block.global_basis.x.length()<0.9,"do not enlarge inside the occupant")
					blocker.queue_free()
				t.check(await until(HZ,func(): return block.global_transform.is_equal_approx(basis0)),"restore the exact original only after clearance")
				t.check(not block.has_meta(&"ord_stone_course") and not notes.has("pressure"),"return the support without hurting the hidden target")
		await Kit.close(self,m)


func test_headroom_wins_and_ordinary_pressure_survives() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.7,5.0)
	var b := _shelter(m)
	var cap := hour_stone(m,b.global_position+Vector3.UP*2.14)
	var c := await cast_pair(m,BOOK[ID],"bolt",b.global_position+Vector3.UP)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("clearance")),"overhead rock limits growth")
		t.check(b.global_basis.x.length()*1.86<2.12 and is_instance_valid(cap),"no penetration")
		cap.queue_free()
		t.check(await until(HZ/2,func():return b.global_basis.x.length()>1.28),"resume while the lease is still live")
	await Kit.close(self,m)
	m = await lab_match(BOOK[ID])
	await lane(m,7.0,5.0)
	var f := m.wizard(1).f
	c = await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("measured")),"a body takes a real size step")
		t.check(notes.has("pressure") and not notes.has("course") and f.has_meta(&"measure_owner"),"body first stops the rock")
	await Kit.close(self,m)


func test_real_panel_grows_on_impact_and_stops_at_cap() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.7,5.0)
	var c := await cast_pair(m,BOOK[ID],"wall",Vector3(0,0,5.0))
	if windy_paid(c,ID,"wall"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("panel")),"raised course"):
			var b: Breakable = notes.panel
			await Kit.steps(self,HZ/4)
			var box := b.whole_shape.shape as BoxShape3D
			var old := box.size.y
			for i in 6:
				b.struck(b.global_position+Vector3.UP*0.32,8.13,Vector3.RIGHT)
			await Kit.steps(self,HZ/2)
			t.check(box.size.y>old+0.17 and box.size.y<=1.961,"paid wall thickens to a physical limit")
			pairs_of(m).touch("size","bolt",b.global_position+Vector3.UP*0.75)
			await Kit.steps(self,2)
			t.check(not is_instance_valid(b),"remove the one raised section")
	await Kit.close(self,m)


func test_air_deflection_on_paid_bolt() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.5,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one rock"):
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("air","bolt",p.pos)
		t.check(p.vel.angle_to(v)>0.76,"real deflection")
	await Kit.close(self,m)
