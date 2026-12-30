extends "res://tests/dark_floor_kit.gd"
const ID := "calm"
const ORDER := "psychic+life"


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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func test_friendly_gaze_masks_casting_injuries_without_healing_or_a_friendly_hit() -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var w := m.wizard(1)
	var f := w.f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var ci: CasterInput = m.inputs[1]
	var pen: Caster = m.casters[1]
	var side := CastBody.side_of(ci.wand_hand())
	var p: VoxelPart = f.arm[side].fore
	p.bleed = 4.1
	p.open_wound(Vector3.BACK*p.half_ext.z,Vector3.BACK,false)
	w.cuts[p.part_name] = {"depth":0.82,"t":f.time}
	pen.head_hit_until = pen.clock+8.0
	var cells := _voxels(f)
	var hits := gravity_hits(m,f,ORDER)
	t.check(CastBody.injury_tremor(w,side)>0.0 and pen.head_hit(),"the attached wand arm and strict reading start injured")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("calmed")),"friendly eye contact"):
			t.check(CastBody.injury_tremor(w,side)==0.0 and not pen.head_hit(),"both casting penalties lift")
			t.check(CastBody.arm_cut(w,side) and p.bleed>0.0 and hits.is_empty() and cells==_voxels(f) and not notes.has("paid_off"),"real wound, no healing, snap or pit")
			c.retire()
			t.check(CastBody.injury_tremor(w,side)>0.0 and pen.head_hit() and not f.has_meta(&"ord_calm_hand"),"the original injury clocks resume on interruption")
	await Kit.close(self,m)


func test_facing_opponent_gets_a_brow_hit_and_one_ankle_not_the_friendly_calm() -> void:
	var m := await duel()
	await lane(m,5.73,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("ankle") and hits.size()==1),"one facing lens hit"):
			var g: Node = c.knots[f.get_instance_id()]
			t.check(hits[0].part==f.head and g.limbs.size()==1 and g.limbs[0] in RuneTrap.shins_of(f),"a brow impact and just one ankle")
			t.check(not f.has_meta(&"ord_calm_hand") and not RuneTrap.claim_control(f,0.1),"the bound enemy gets no steady hand or stacking control")
			var foot: VoxelPart = g.limbs[0]
			pairs_of(m).touch("fire","bolt",foot.global_position)
			t.check(notes.has("burnt") and await until(HZ/3,func():return not is_instance_valid(g) or g.done),"a real flame releases the living grip")
	await Kit.close(self,m)


func test_turned_away_bodies_neither_tangle_nor_receive_a_friendly_benefit() -> void:
	for ally: bool in [false,true]:
		var m := await duel()
		await lane(m,5.87,5.0)
		var f := m.wizard(1).f
		if ally:
			for body: Fighter in [f,m.wizard(0).f]:
				body.set_meta(&"duel_side",0)
				body.set_meta(&"duel_players",4)
		_watch(m,m.wizard(0).f.torso.global_position,false)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("ankle") and not notes.has("calmed") and not f.has_meta(&"ord_calm_hand"),"no gaze through the back of a head")
		await Kit.close(self,m)


func test_light_deflects_the_flying_lens_before_either_part_of_the_contact() -> void:
	var m := await duel()
	await lane(m,7.52,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(not c.thrown.is_empty() and c.thrown[0].in_flight(),"a real lens is travelling"):
			var p: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch("light","bolt",p.pos)
			await Kit.steps(self,HZ)
			t.check(notes.has("deflected") and hits.is_empty() and not notes.has("ankle"),"a deflected lens cannot claim a joint")
	await Kit.close(self,m)


func test_changing_team_releases_the_gripped_ankle_without_granting_calm() -> void:
	var m := await duel()
	await lane(m,5.73,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("ankle") and hits.size()==1),"one real hostile ankle grip"):
			var g: Node = c.knots[f.get_instance_id()]
			for body: Fighter in [m.wizard(0).f,f]:
				body.set_meta(&"duel_side",0)
				body.set_meta(&"duel_players",4)
			t.check(await until(6,func():return not is_instance_valid(g) or g.done),"the new teammate walks free")
			t.check(not f.has_meta(&"ord_calm_hand") and not notes.has("calmed") and hits.size()==1,"no double payment on the same lens")
	await Kit.close(self,m)
