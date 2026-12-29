extends "res://tests/dark_floor_kit.gd"
const ID := "fogbank"
const ORDER := "sound+water"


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
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_the_screen_moves_over_a_wet_victim_and_leaves_dry_stone() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.34,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var pools: int = pairs_of(m).water_floor.pools.size()
		var d: Vector3 = c.flat_aim()
		if t.check(await until(2*HZ,func():return notes.has("dim") and not hits.is_empty()),"the same rolling bank crossed and dimmed a real victim"):
			var p: VoxelPart = notes.soaked
			t.check(hits[0].part==p and p.fighter==f and float(Matter.current.read(p).wet)>0.01,"the contacted cloth got wet")
			var a := f.torso.global_position
			t.check(c.obscures(a-d*1.42,a+d*1.42) and pairs_of(m).blinded(f),"the live volume blocks sight")
			await Kit.steps(self,HZ/2)
			t.check(not pairs_of(m).blinded(f) and not f.has_meta(&"mist_owner"),"vision returns when the bank passes")
			t.check(hits.size()==1 and pairs_of(m).water_floor.pools.size()==pools,"one shove and no puddle")
	await Kit.close(self,m)


func test_air_breaks_the_real_pressure_and_the_moving_cover_together() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.72,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.waves.is_empty(),"incoming moving front"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.waves[0].at
		pairs_of(m).touch("air","bolt",at)
		t.check(c.waves.is_empty() and c.clouds.is_empty() and notes.has("scattered"),"both pressure and mist were removed")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("soaked") and not notes.has("dim"),"no phantom control crossed the cleared space")
	await Kit.close(self,m)


func test_ice_turns_the_incoming_bank_into_dry_falling_rime() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.11,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.waves.is_empty(),"a visible bank"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("ice","cold",c.waves[0].at)
		t.check(not c.rime.is_empty() and c.waves.is_empty() and notes.has("frozen"),"only falling rime remains")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("soaked"),"the frozen bank never drenched him")
	await Kit.close(self,m)


func test_the_wall_advances_away_from_the_caster_and_releases_a_viewer() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.02,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"wall",foot_of(f)+Vector3.LEFT*2.16)
	if windy_paid(c,ID,"wall") and t.check(c.waves.size()==1,"one rolling curtain"):
		var q: Dictionary = c.waves[0]
		var origin: Vector3 = q.at
		await Kit.steps(self,HZ/2)
		t.check((q.at as Vector3).distance_to(origin)>0.41 and (q.at as Vector3).distance_to(origin)<0.64,"the wall drifts at its tuned metre per second")
		f.teleport(c.ground(q.at),true)
		if t.check(await until(HZ/2,func():return c.veils.has(f.get_instance_id())),"the caster's screen obscured an entrant"):
			pairs_of(m).touch("air","bolt",q.at)
			t.check(not f.has_meta(&"mist_owner") and not pairs_of(m).blinded(f),"a dispersed wall released its own viewer immediately")
	await Kit.close(self,m)
