extends "res://tests/dark_floor_kit.gd"
const ID := "water_flash"
const ORDER := "sound+light"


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
		t.eq(offer.call(),"","no charge on a dry target")
		_lay_water(m,me.pos)
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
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


func _lay_water(m: DuelMatch,origin: Vector3) -> void:
	for dist: float in [8.6,5.0,2.13]:
		var at := (origin+Vector3.LEFT*dist).slide(UP)
		t.check(not pairs_of(m).water_floor.lay(at,0.76,12.0).is_empty(),"a real wet bot opportunity")


func test_dry_and_soaked_robes_take_the_same_body_but_only_water_can_flash() -> void:
	for wet: bool in [false,true]:
		var m := await duel()
		await lane(m,6.07,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		if wet:
			Matter.current.wet_part(f.torso,2.7)
			ClothLayer.soak(f,f.torso,f.torso.global_position,2.0)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("pressure") and not hits.is_empty()),"sound reached the moving robe"):
				t.check(hits.size()==1 and hits[0].h.school=="sound" and notes.has("paid_off"),"both take one real concussion")
				t.check(notes.has("blink")==wet and pairs_of(m).blinded(f)==wet and not notes.has("silenced"),"a flash only in water")
				t.check(RuneTrap.claim_control(f,0.1)==(not wet),"one claim on wet and none on dry")
		await Kit.close(self,m)


func test_a_pool_beside_a_dry_rival_can_trigger_and_shadow_snuffs_the_light() -> void:
	for shade: bool in [false,true]:
		var m := await duel()
		await lane(m,5.89,5.0)
		var f := m.wizard(1).f
		var at := foot_of(f)-Vector3.RIGHT*1.08
		var pool: Dictionary = pairs_of(m).water_floor.lay(at,0.43,9.0)
		t.check(not pool.is_empty() and not pairs_of(m).soaked(foot_of(f)),"the target is beside water, not standing in it")
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if shade:
				pairs_of(m).touch("shadow","bolt",at+UP*0.13)
			t.check(await until(HZ,func():return notes.has("pressure")),"body power survives shadow")
			t.check(notes.has("bubble")==(not shade) and notes.has("blink")==(not shade),"nearby real water emits only outside shadow")
		await Kit.close(self,m)


func test_even_a_live_pool_cannot_flash_after_air_dispels_the_front() -> void:
	var m := await duel()
	await lane(m,7.11,5.0)
	var f := m.wizard(1).f
	var pool: Dictionary = pairs_of(m).water_floor.lay(foot_of(f),0.73,8.0)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not pool.is_empty() and not c.fronts.is_empty(),"a live wave facing a real puddle"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.fronts[0].at)
		await Kit.steps(self,HZ)
		t.check(notes.has("dispersed") and hits.is_empty() and not notes.has("blink"),"air scattered the travelling pressure")
	await Kit.close(self,m)


func test_sustained_ripples_cannot_stack_or_reopen_the_flash() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	pairs_of(m).water_floor.lay(foot_of(f),1.47,9.0)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("blink")),"lit water under the held front"):
			var stop := float(f.get_meta(&"pair_blind"))
			var deadline: float = RuneTrap._cc_until[f.get_instance_id()]
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and not pairs_of(m).blinded(f) and is_equal_approx(float(f.get_meta(&"pair_blind")),stop),"one fracture-free pressure hit, one finite flash")
			t.check(RuneTrap._cc_until[f.get_instance_id()]==deadline,"no second control from another bubble")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_delayed_bot_reads_the_same_wet_foot_as_the_paid_return() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	if not t.check(await until(HZ,func():return m.bot._pairs!=null),"opponent has a pair reader"):
		await Kit.close(self,m)
		return
	# Stop autonomous pen input as soon as the reader is available.
	# The right seat will draw its own predicted shot after the stance settles.
	m.bot.set_physics_process(false)
	await lane(m,8.1,5.0)
	var f := m.wizard(0).f
	aim_at(m,f.torso.global_position,1)
	var me := BotEyes.self_state(m.wizard(1),m.casters[1])
	var eyes := BotEyes.new(0.0)
	t.check(eyes.see(m.court,m.inputs[1],10.0).is_empty(),"the first snapshot is not yet visible")
	var seen: Dictionary = eyes.see(m.court,m.inputs[1],10.0+eyes.reaction_s).get("foe",{})
	var feet := RuneTrap.feet_of(f)
	if not t.check(seen.get("slot",-1)==f.slot and feet.size()==2 and not seen.airborne,"the same visible grounded body and both soles"):
		await Kit.close(self,m)
		return
	var choices := func() -> String:
		for row: Dictionary in m.bot._pairs.reasons(me,seen):
			if row.pair==ORDER:
				return row.form
		return ""
	var room_ := pairs_of(m)
	t.eq(choices.call(),"","dry defender, no wet opportunity")
	var foot: Vector3 = feet[1]
	var pool: Dictionary = room_.water_floor.lay(foot,0.92,12.0)
	t.check(not pool.is_empty() and room_.soaked(foot) and room_.soaked((seen.pos as Vector3).slide(UP)),"pool reaches the right sole and the reported floor")
	t.eq(choices.call(),"bolt","one paid far option from the original snapshot")
	var previous: CastEvent = m.casters[1].last_event
	var c := await rival_casts(m,BOOK[ID])
	var paid: CastEvent = m.casters[1].last_event
	print("WET_RIVAL fresh=",paid!=null and paid!=previous," form=",paid.spec.form if paid!=null and paid.spec!=null else "none"," live=",is_instance_valid(c))
	t.check(paid!=null and paid!=previous and is_instance_valid(c) and c.ev==paid,"the rival's fresh paid prediction")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(2*HZ,func():return notes.has("pressure") and notes.has("blink")),"pressure and flash reach the visible wet target")
		t.check(c.source==m.wizard(1).f and notes.get("blink",-1)==f.get_instance_id() and notes.get("paid_off")==f,"the reader's own paid spell reached the predicted seat")
	await Kit.close(self,m)
