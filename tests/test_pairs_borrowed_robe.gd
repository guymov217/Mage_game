extends "res://tests/dark_floor_kit.gd"
const ID := "borrowed_robe"
const ORDER := "necromancy+illusion"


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
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_decoy_reuses_the_summoner_head_hat_and_dye_with_a_real_shell() -> void:
	const Echo := preload("res://scripts/duel/pairs/shadow_twin.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m,8.21,5.0)
	var me := m.wizard(0)
	var other := m.wizard(1)
	var at := foot_of(other.f)+Vector3.LEFT*3.41
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var arm := cold_arm(m,at+Vector3.BACK*0.97)
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and is_instance_valid(c.mask) and c.mask.visible),"the guard wears a lit face"):
			var serial: int = pairs_of(m).serial
			var skin: Node3D = c.mask
			var body: CharacterBody3D = c.guards[0]
			t.check(marks.dressed==me.f.get_instance_id() and skin._caster==me.f and skin._caster!=other.f,"appearance belongs to the caster only")
			for src: MultiMeshInstance3D in [me.hat.mi,me.f.head.fine.mi]:
				var row: Dictionary = skin._pieces.get(src.get_instance_id(),{})
				if t.check(not row.is_empty(),"current caster geometry"):
					var copy := row.image as MultiMeshInstance3D
					t.check(copy!=src and copy.multimesh==src.multimesh and copy.material_override==src.material_override,"same face, dye and clothing on new nodes")
			t.check(skin.scale==Vector3.ONE and skin.find_children("*","CollisionObject3D",true,false).is_empty() and skin.find_children("*","AudioStreamPlayer3D",true,false).is_empty(),"no independent weapon collider, voice or second body")
			t.check(body.collision_layer==VoxelPart.LAYER_WORLD and arm.has_meta(&"ossuary_spent") and body.get_meta(&"raised_by")==me.f.get_instance_id(),"one shell and one summon")
			var focus := other.f.torso.global_position
			var true_at := me.f.torso.global_position
			t.eq(Echo.offer(null,me.f,focus,true_at,0),skin.global_position,"a hostile seeker can choose the disguised guard")
			await Kit.steps(self,HZ/4)
			t.eq(pairs_of(m).serial,serial,"the false pen never releases a real spell")
			pairs_of(m).touch("light","flash",body.global_position+UP)
			t.check(marks.has("stripped") and not me.f.has_meta(Echo.KEY) and body.has_meta(&"raised_by") and body.collision_layer!=0,"Light exposes real bone")
			t.eq(Echo.offer(null,me.f,focus,true_at,0),true_at,"no stale aim after reveal")
			pairs_of(m).touch("life","bolt",body.global_position+UP)
			t.check(c.guards.is_empty() and not body.has_meta(&"raised_by"),"Life breaks the remaining body")
	await Kit.close(self,m)


func test_a_swept_pebble_reveals_bone_dust_and_briefly_drops_the_mask() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.21
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		cold_arm(m,at+Vector3.BACK*0.81)
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and is_instance_valid(c.mask) and c.mask.visible),"dressed guard"):
			var body: Node3D = c.guards[0]
			var d: Vector3 = body.face
			var hp: float = body.hp
			m.court.solid.spawn({"school":"earth","mat":"stone_pebble","form":"bolt","kind":"blunt","pos":body.global_position+UP+d*0.72,
				"size_m":0.09,"mass_kg":0.37,"vel":-d*12.0,"g":0.0,"caster":m.wizard(1).f})
			if t.check(await until(HZ,func():return marks.has("bone_dust")),"a real shot lands on the shell"):
				t.check(body.hp<hp and not c.mask.visible and not c.source.has_meta(&"ord_shadow_echo"),"a wound costs HP and makes the lie visible")
				t.check(await until(HZ,func():return is_instance_valid(c) and is_instance_valid(c.mask) and c.mask.visible),"the same surviving body can resume the feint")
	await Kit.close(self,m)


func test_imbue_fakes_a_bone_injury_without_creating_an_extra_fighter() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.62,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.17)
	if windy_paid(c,ID,"imbue"):
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = Vector3.LEFT*8.7
		h.mass_kg = 1.0
		HitQueue.current.push(h,me,me.torso,8.7,me.torso.global_position+Vector3.RIGHT*0.11,85,Vector3.LEFT)
		m.court.hits.drain()
		t.check(c.told.get("fake_injury")==me.torso and c.told.has("bone_dust") and c.spent==0 and c.coat<=0.0,"the true wearer sheds dust exactly as the guard would")
	await Kit.close(self,m)


func test_an_empty_raise_cannot_fake_a_blocking_collider() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(m.wizard(1).f)+Vector3.LEFT*3.25)
	if windy_paid(c,ID,"raise"):
		var marks: Dictionary = c.told
		t.check(await until(HZ,func():return marks.has("bare")),"no remains in this courtyard")
		t.check(c.guards.is_empty() and not marks.has("dressed") and not m.wizard(0).f.has_meta(&"ord_shadow_echo"),"no body, illusion lease or extra blocking shell")
	await Kit.close(self,m)
