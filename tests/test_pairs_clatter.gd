extends "res://tests/dark_floor_kit.gd"
const ID := "clatter"
const ORDER := "necromancy+sound"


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


func test_struck_wall_answers_a_nearby_slinger_but_spares_a_distant_one() -> void:
	for distance: float in [2.12,4.23]:
		var m := await lab_match(BOOK[ID])
		await lane(m,8.32,5.0)
		var f := m.wizard(1).f
		var at := foot_of(f)+Vector3.LEFT*distance
		var c := await cast_pair(m,BOOK[ID],"wall",at)
		if windy_paid(c,ID,"wall"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("hung")),"a physical curtain rises"):
				var rail: StaticBody3D
				for body: StaticBody3D in c.line.rails:
					if not is_instance_valid(rail) or body.global_position.distance_to(at)<rail.global_position.distance_to(at):
						rail = body
				if t.check(is_instance_valid(rail) and not notes.has("pressure"),"the slinger is outside the standing curtain"):
					var q: Dictionary = c.line.rails[rail]
					var before: float = q.joints
					var pebble := m.court.solid.spawn({"mat":"stone_pebble","school":"earth","kind":"blunt","form":"bolt",
						"size_m":0.106,"mass_kg":0.48,"g":0.0,"pos":rail.global_position+Vector3.RIGHT*0.72,"vel":Vector3.LEFT*13.1,"caster":f})
					if t.check(await until(HZ,func():return notes.has("ring")),"a swept shot hit the middle rail"):
						t.check(pebble!=null and float(q.joints)<before,"the struck strut pays its own health")
						if distance<3.0:
							t.check(await until(HZ,func():return notes.get("answered")==f.get_instance_id()),"the wave reaches its attacker")
							t.check(notes.has("reeled") and f.stagger>0.0 and not RuneTrap.claim_control(f,0.1),"real stagger with shared immunity")
						else:
							await Kit.steps(self,HZ/2)
							t.check(not notes.has("answered") and not notes.has("reeled"),"the same shot from beyond reach stays safe")
		await Kit.close(self,m)


func test_air_hushes_only_the_sound_on_a_bone_spear() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"a travelling bone"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.thrown[0].pos)
		t.check(await until(2*HZ,func():return notes.get("bone_receipt")==f.get_instance_id()),"the bone still wounds the original foe")
		t.check(notes.has("quieted") and not notes.has("ring") and not notes.has("reeled"),"no sound after the gust")
	await Kit.close(self,m)


func test_nova_silence_has_an_air_release() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.83,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("silenced")),"the hands rang"):
			t.check(RuneTrap.has_status(f,"silenced") and not notes.has("reeled"),"silence replaces stagger")
			pairs_of(m).touch("air","bolt",f.torso.global_position)
			t.check(not RuneTrap.has_status(f,"silenced") and notes.has("quieted"),"a gust restores casting")
	await Kit.close(self,m)


func test_a_walkers_own_blow_is_plain_bone_and_life_dusts_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)+Vector3.LEFT*3.12
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var stock := cold_arm(m,at+Vector3.BACK*0.92)
		var notes: Dictionary = c.told
		if t.check(await until(3*HZ,func():return notes.has("raked")),"a summoned wrist reaches a living wizard"):
			var g: Node3D = c.guards[0]
			t.check(stock.has_meta(&"ossuary_spent") and notes.raked.fighter==f and not notes.has("ring"),"no free boom on the skeleton's own punch")
			pairs_of(m).touch("life","bolt",g.global_position+UP)
			t.check(c.guards.is_empty() and not g.has_meta(&"raised_by") and notes.has("dust"),"Life releases the summon slot")
	await Kit.close(self,m)


func test_a_toad_does_not_ring_until_the_bone_takes_cells() -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var id := beast.get_instance_id()
	var before: int = beast.visual.cell_count()
	var c := await cast_at(d,beast,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("bone_receipt")==id),"a real beast trial paid"):
			t.check(notes.has("ring") and beast.visual.cell_count()<before,"only lost cells bought a wave")
	await shut(d)
