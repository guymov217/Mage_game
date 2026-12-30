extends "res://tests/dark_floor_kit.gd"
const ID := "sniper_shatter"
const ORDER := "light+sound"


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


const FreezeFixture := preload("res://tests/cloth_kit.gd")


func _glass_target(m: DuelMatch,at: Vector3) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.119,2.53,0.92)
	var pane := Breakable.make(m.court,"ac_low_wall","glass",at,0.0,box,UP*1.22,[],{},false,0.73)
	pane.has_chunk_model = false
	return pane


func _freeze_shin(f: Fighter,p: VoxelPart) -> void:
	# One full cold strike on the shin under test. Leave the other
	# three leg joints free so the defender can stand as the ice thaws.
	var h := FreezeFixture.ev("stab","ice",p.global_position,Vector3.RIGHT,1.0)
	h.heat = -1.0
	SpellHits.element_side(h,f,p,h.point)
	t.check(p.frozen_until>VoxelPart.clock(),"real prior ice contact")


func _can_stagger(f: Fighter) -> bool:
	return f.alive and f.state=="stand" and not f.in_air() and not Knockback.guarded(f) and not is_instance_valid(f.grabbed_by) and float(RuneTrap._cc_until.get(f.get_instance_id(),-1.0))<=RuneTrap.clock()


func test_an_actual_ray_only_breaks_the_lit_pane_not_the_neighbour_or_another_in_line() -> void:
	var m := await duel()
	await lane(m,7.73,5.0)
	var f := m.wizard(1).f
	var a := foot_of(m.wizard(0).f).lerp(foot_of(f),0.57)
	var first := _glass_target(m,a)
	var beside := _glass_target(m,a+Vector3.BACK*1.24)
	var behind := _glass_target(m,a+Vector3.RIGHT*1.13)
	await Kit.steps(self,4)
	var who := first.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",a+UP*1.31)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.get("pane",-1)==who and c.spent.size()==1,"only the real first lit pane received the tone")
		t.check((not is_instance_valid(first) or first.broken) and is_instance_valid(beside) and not beside.broken and is_instance_valid(behind) and not behind.broken,"no area or through-glass secondary shatter")
	await Kit.close(self,m)


func test_a_frozen_shin_can_shatter_but_a_thawed_one_only_staggers() -> void:
	for thaw: bool in [false,true]:
		var m := await duel()
		await lane(m,5.54,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var shin: VoxelPart = RuneTrap.shins_of(f)[0]
		_freeze_shin(f,shin)
		if thaw:
			# Active frost spots renew the joint lock every physics step.
			# Wait for the measured endpoint, leaving the original ice intact.
			var limit := ceili((maxf(Tuning.f("matter.chill_s"),Tuning.f("matter.frost_spot_s"))+1.0)*HZ)
			if not t.check(await until(limit,func():return VoxelPart.clock()>shin.frozen_until+0.19),"physical frost has expired on this shin"):
				await Kit.close(self,m)
				return
			if not t.check(await until(3*HZ,func():return _can_stagger(f)),"standing and recovered after the actual thaw"):
				await Kit.close(self,m)
				return
		var hits := gravity_hits(m,f,ORDER)
		# Track the real joint through the draw. Reacquire after the long
		# thaw interval and the caster's final stance change.
		var ci: CasterInput = m.inputs[0]
		m.casters[0].pool.mana = Tuning.f("mana.max")
		aim_at(m,f.torso.global_position)
		await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(hand: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,hand))
		var c: Node
		if ci.charged():
			await Kit.steps(self,6)
			t.check((shin.frozen_until>VoxelPart.clock())!=thaw,"actual cold or thawed joint at release")
			if thaw:
				t.check(_can_stagger(f),"an unguarded live shin at release")
			aim_at(m,shin.global_position)
			await tap(m.court,ci.wand_hand())
			await Kit.steps(self,1)
			c = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,5)
			print("SHIN_SHOT thaw=",thaw," target=",shin.part_name," hits=",hits.size()," part=",hits[0].part.part_name if not hits.is_empty() else "none"," marks=",notes.keys()," state=",f.state," guarded=",Knockback.guarded(f)," recovery=",float(RuneTrap._cc_until.get(f.get_instance_id(),-1.0))-RuneTrap.clock())
			if t.check(hits.size()==1,"one optical pit"):
				var p: VoxelPart = hits[0].part
				t.check(p==shin and hits[0].h.school=="light","same shin received the paid optical hit")
				t.check((p.severed or p.missing)==(not thaw) and notes.has("snapped")==(not thaw),"only the contacted frozen part can shatter")
				t.check(SpellHits.severed_once(hits[0].h)==(not thaw) and notes.has("staggered")==thaw and not notes.has("silenced"),"no warm shatter or bolt silence")
		await Kit.close(self,m)


func test_point_on_plain_flesh_gives_a_short_stagger_and_no_other_control() -> void:
	var m := await duel()
	await lane(m,6.11,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("staggered") and not c.told.has("snapped") and f.stagger>0 and not RuneTrap.takes(f).has("draw"),"pressure without a freeze or a silence")
		await Kit.steps(self,4)
		t.check(hits.size()==1 and hits[0].h.school=="light" and not c.told.has("blinded") and not RuneTrap.claim_control(f,0.1),"one light hit and one control claim")
	await Kit.close(self,m)


func test_held_ray_can_sweep_to_a_different_pane_without_an_area_burst() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.43,5.0)
	var a := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.66)
	var b := a+Vector3.BACK*1.42
	var first := _glass_target(m,a)
	var next := _glass_target(m,b)
	await Kit.steps(self,4)
	var key := first.get_instance_id()
	var other := next.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"beam",a+UP*1.24)
	if windy_paid(c,ID,"beam"):
		if t.check(await until(HZ/2,func():return c.spent.has(key)),"the first pane burst on the beam"):
			t.check(not c.spent.has(other),"the neighbour stayed whole")
			aim_at(m,b+UP*1.24)
			t.check(await until(HZ,func():return c.spent.has(other)),"a deliberate sweep reached a second pane")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
