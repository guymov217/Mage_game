extends "res://tests/dark_floor_kit.gd"
const ID := "singing_shard"
const ORDER := "ice+sound"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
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


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _brittle(m: DuelMatch,at: Vector3,kind: String) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.39,1.24,0.28)
	var b := Breakable.make(m.court,"ac_low_wall",kind,at,0.0,box,Vector3.UP*0.66,[],{},false,0.23)
	b.has_chunk_model = false
	return b


func test_stab_precedes_the_ring_and_real_brittle_projectiles() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.46,5.0)
	var f := m.wizard(1).f
	var glass := _brittle(m,foot_of(f)+Vector3.BACK*1.23,"glass")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("pressure") and not hits.is_empty()),"a cold stab reached the victim"):
			t.check(hits[0].h.kind=="stab" and hits[0].h.heat<0.0 and not glass.broken,"ice before sound")
			if t.check(await until(HZ,func():return marks.has("brittle") and marks.has("splinters")),"the note broke a real pane"):
				t.check((not is_instance_valid(glass) or glass.broken) and c.thrown.any(func(p):return p.has_meta(&"singing_tooth") and p.in_flight()),"outgoing swept particles")
	await Kit.close(self,m)


func test_air_stops_the_sound_but_not_the_paid_ice() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.38,5.0)
	var f := m.wizard(1).f
	var glass := _brittle(m,foot_of(f)+Vector3.BACK*1.26,"ice")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"a real moving shard"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.thrown[0].pos)
		await Kit.steps(self,HZ)
		t.check(marks.has("damped") and marks.has("pressure") and not marks.has("rang") and not glass.broken,"the remaining physical stab never rang")
	await Kit.close(self,m)


func test_fire_intercepts_the_main_shard() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.82,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one main shard"):
		var marks: Dictionary = c.told
		c.flame(c.thrown[0].pos,0.32)
		await Kit.steps(self,HZ)
		t.check(marks.has("melted") and not marks.has("rang") and hits.is_empty(),"the melted shard has no late sound")
	await Kit.close(self,m)


func test_a_nearby_wooden_prop_does_not_become_ice() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	var plank := _brittle(m,foot_of(f)+Vector3.BACK*1.19,"wood")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("rang")),"actual ring"):
			t.check(not plank.broken and not c.spent.has(plank.get_instance_id()),"only brittle matter can feed the note")
	await Kit.close(self,m)


func test_air_on_the_far_side_of_a_screen_cannot_hush_the_note() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.53,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("hummed") and not c.tones.is_empty()),"an actual note is pending"):
			var at: Vector3 = c.tones[0].at
			var screen := StaticBody3D.new()
			screen.collision_layer = VoxelPart.LAYER_WORLD
			var box := BoxShape3D.new()
			box.size = Vector3(1.38,1.44,0.12)
			var shape := CollisionShape3D.new()
			shape.shape = box
			screen.add_child(shape)
			m.court.add_child(screen)
			screen.global_position = at+Vector3.BACK*0.47
			await Kit.steps(self,1)
			c.gust(at+Vector3.BACK*0.89,0.97)
			t.check(await until(HZ,func():return marks.has("rang")) and not marks.has("damped"),"a screened gust cannot cancel a paid ring")
	await Kit.close(self,m)
