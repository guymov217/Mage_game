extends "res://tests/dark_floor_kit.gd"
const ID := "sunstrip"
const ORDER := "nature+light"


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
		foe.facing = PI*0.5
		foe.open_cut = true
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		foe.facing = -PI*0.5
		t.eq(offer.call(),"","avoid spending on an averted face")
		foe.facing = PI*0.5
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


const LitBody := preload("res://scripts/duel/pairs/flare_reveal.gd")


func test_tip_hits_a_shin_once_and_returning_to_the_bloom_cannot_blind_twice() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("flash") and notes.has("bloom") and not hits.is_empty()),"actual flower path and facing contact"):
			var deadline: float = RuneTrap._cc_until[f.get_instance_id()]
			t.check(hits.size()==1 and hits[0].part==notes.thorn and hits[0].h.kind=="blunt" and c.lanes.size()>=5,"one physical strike and a line of flowers")
			t.check(pairs_of(m).blinded(f) and LitBody.marked(f) and not notes.has("sprout"),"blind and reveal, no ankle grip")
			var mid: Vector3 = c.lanes[c.lanes.size()/2].at
			f.teleport(mid,true)
			await Kit.steps(self,HZ)
			t.check(not pairs_of(m).blinded(f) and RuneTrap._cc_until[f.get_instance_id()]==deadline and hits.size()==1,"standing in light never buys another blind")
			c.retire()
			t.check(not LitBody.marked(f) and c.lanes.is_empty(),"no reveal after zone retirement")
	await Kit.close(self,m)


func test_stepping_over_a_missed_ground_line_can_expose_a_body_without_a_second_shin_hit() -> void:
	var m := await duel()
	await lane(m,6.66,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	# Miss on clear floor, leaving room before the south wall.
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position+Vector3.BACK*1.62)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bloom")),"the missed root left light"):
			var mid: Vector3 = c.lanes[c.lanes.size()/2].at
			f.teleport(mid+UP*1.71,true)
			await Kit.steps(self,HZ/5)
			t.check(f.in_air() and not LitBody.marked(f) and not notes.has("flash"),"airborne feet never trip it")
			f.teleport(mid,true)
			t.check(await until(HZ,func():return LitBody.marked(f)),"feet on a flower reveal the crossing")
			t.check(hits.is_empty() and not notes.has("thorn"),"no new injury from the light")
	await Kit.close(self,m)


func test_cut_breaks_the_line_at_the_actual_flower_and_shadow_snuffs_another() -> void:
	var m := await duel()
	await lane(m,7.31,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bloom") and c.lanes.size()>=8),"long living chain"):
			var middle: Dictionary = c.lanes[c.lanes.size()/2]
			var start: Dictionary = c.lanes[0]
			var last: Dictionary = c.lanes.back()
			pairs_of(m).touch("blades","cut",middle.at+UP*0.27)
			t.check(notes.has("cut") and not c.lanes.has(last) and c.lanes.has(start),"only the feed side survives")
			pairs_of(m).touch("shadow","bolt",start.at+UP*0.28)
			t.check(notes.has("shaded") and not c.lanes.has(start),"local shadow darkens the remaining flowers")
	await Kit.close(self,m)


func test_averted_gaze_preserves_sight_and_the_root_can_be_intercepted_on_the_way() -> void:
	for burn: bool in [false,true]:
		var m := await duel()
		await lane(m,7.08,5.0)
		var f := m.wizard(1).f
		_watch(m,m.wizard(0).f.torso.global_position,false)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if burn and t.check(await until(HZ/3,func():return not c.races.is_empty() and c.races[0].road.size()>=3),"visible travelling root"):
				pairs_of(m).touch("fire","bolt",c.races[0].road[-1]+UP*0.06)
			await Kit.steps(self,HZ/2)
			if burn:
				t.check(notes.has("burnt") and not notes.has("bloom") and hits.is_empty(),"burned in flight")
			else:
				t.check(hits.size()==1 and notes.has("revealed") and not notes.has("flash") and RuneTrap.claim_control(f,0.1),"turning away protects eyes but the body remains visible")
		await Kit.close(self,m)


func test_the_strip_releases_its_own_reveal_when_the_target_becomes_an_ally() -> void:
	var m := await duel()
	await lane(m,6.66,5.0)
	var f := m.wizard(1).f
	# Miss on clear floor, leaving room before the south wall.
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position+Vector3.BACK*1.62)
	var live: WeakRef = weakref(c) if is_instance_valid(c) else null
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return live.get_ref()!=null and live.get_ref().lanes.size()>=3),"active growing strip"):
		var middle: Vector3 = c.lanes[c.lanes.size()/2].at
		f.teleport(middle,true)
		if t.check(await until(HZ,func():return LitBody.marked(f)),"ordinary rival crossing"):
			var deadline := float(c.lit[f.get_instance_id()].end)
			for body: Fighter in [m.wizard(0).f,f]:
				body.set_meta(&"duel_players",4)
				body.set_meta(&"duel_side",0)
			await Kit.steps(self,4)
			t.check(c.age<deadline and not c.lit.has(f.get_instance_id()) and not LitBody.marked(f),"release before expiry")
			await Kit.steps(self,HZ/4)
			t.check(not c.lanes.is_empty() and not LitBody.marked(f),"a standing ally cannot renew it")
	await Kit.close(self,m)
