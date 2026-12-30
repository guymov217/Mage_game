extends "res://tests/dark_floor_kit.gd"
const ID := "red_hedge"
const ORDER := "nature+blood"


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


func _precut(f: Fighter,n: int) -> Array:
	var out := []
	for p: VoxelPart in f.parts:
		if out.size()>=n:
			break
		if is_instance_valid(p) and not p.severed and not p.missing and p!=f.head and p!=f.torso:
			p.bleed = 0.81
			p.open_wound(Vector3.BACK*p.half_ext.z,Vector3.BACK,false)
			out.append(p)
	return out


func test_only_preexisting_wounds_turn_a_low_row_into_actual_cover_for_both_sides() -> void:
	for n: int in [0,3]:
		var m := await duel()
		await lane(m,6.71,5.0)
		var f := m.wizard(1).f
		var cuts := _precut(f,n)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("wood")),"real posts rooted on a valid floor"):
				await Kit.steps(self,HZ)
				t.check(c.consumed==n and cuts.size()==n and hits.size()==1,"each original wound donated only once")
				t.check(notes.get("drank",0)==n and notes.thorn in RuneTrap.shins_of(f) and RuneTrap.claim_control(f,0.1),"the new shin mark never feeds itself or takes control")
				var s: Dictionary = c.stand.trees[c.stand.trees.size()/2]
				var a: Vector3 = s.at+UP*1.21
				var side: Vector3 = c.flat_aim().cross(UP)*0.67
				for sign_: int in [-1,1]:
					var ray := SpellPhysics.beam_contact(a+side*sign_,a-side*sign_,f)
					t.check((ray.get("collider")==s.body)==(n>0),"the grown wall stops either side's shot, a clean row lets it through")
				t.check((float(s.tall)>1.7)==(n>0) and not c.stand.cover.done,"height matches the actual colliders in one wall slot")
				for p: VoxelPart in cuts:
					t.check(not p.has_meta(&"ord_red_hedge"),"all extra flow ended")
		await Kit.close(self,m)


func test_drink_is_capped_across_wounds_and_spares_the_friend_entirely() -> void:
	for ally: bool in [false,true]:
		var m := await duel()
		await lane(m,5.96,5.0)
		var f := m.wizard(1).f
		if ally:
			for body: Fighter in [f,m.wizard(0).f]:
				body.set_meta(&"duel_side",0)
				body.set_meta(&"duel_players",4)
		var cuts := _precut(f,7)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if ally:
				await Kit.steps(self,HZ)
				t.check(not notes.has("drank") and not notes.has("seed") and hits.is_empty(),"a bleeding ally never pays for cover")
			elif t.check(await until(HZ,func():return notes.has("drank")),"existing flow reached the hedge"):
				var total := 0.0
				for q: Dictionary in c.sips.values():
					if q.counted:
						total += float(q.rate)
				t.check(total>0.0 and total<=Tuning.f("blades.wound_bleed_cap")+0.0001 and c.consumed==cuts.size(),"shared cap over every live wound")
				t.check(f.blood<100.0,"the actual blood pool drains")
		await Kit.close(self,m)


func test_sealed_wounds_feed_nothing_even_when_the_shin_is_tagged() -> void:
	var m := await duel()
	await lane(m,6.09,5.0)
	var f := m.wizard(1).f
	var cuts := _precut(f,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		for p: VoxelPart in cuts:
			t.check(preload("res://scripts/duel/pairs/life_suture.gd").close(p),"a real stitch before the root arrives")
		t.check(await until(HZ,func():return notes.has("wood")),"an ordinary hedge survives")
		await Kit.steps(self,HZ/3)
		t.check(notes.has("clean") and not notes.has("drank") and c.full_height<0.56,"no growth credit for healed cuts")
	await Kit.close(self,m)


func test_a_wet_post_resists_a_spark_but_a_blade_opens_a_real_gap() -> void:
	var m := await duel()
	await lane(m,6.84,5.0)
	var f := m.wizard(1).f
	_precut(f,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("wood")),"a wet hedge grew"):
			await Kit.steps(self,HZ/2)
			var count: int = c.stand.trees.size()
			var s: Dictionary = c.stand.trees[count/2]
			var at: Vector3 = s.at+UP*0.88
			pairs_of(m).touch("fire","bolt",at)
			t.check(notes.has("steamed") and not s.body.broken,"the wet wood resists first contact")
			pairs_of(m).touch("blades","cut",at)
			t.check(notes.has("felled") and s.body.broken and c.stand.trees.size()==count-1,"the blade knocks away one physical post")
	await Kit.close(self,m)


func test_a_blocked_shin_cannot_open_a_drink_on_another_part() -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var cuts := _precut(f,3)
	var blocked := []
	var offered := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,p: VoxelPart,res: Dictionary):
		if target==f and h.get_meta(&"pair","")==ORDER and p in RuneTrap.shins_of(f):
			blocked.append(res.get("blocked",false)))
	pairs_of(m).said.connect(func(cast: Node,event: String):
		if event=="thorn" and cast.spec.subject=="nature" and cast.spec.payload=="blood":
			offered.append(cast.told.has("offered"))
			f.untouchable = true)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return not blocked.is_empty()),"a real queued shin impact reached the guard")
		f.untouchable = false
		t.check(blocked==[true] and offered==[false],"neither an enqueued hit nor a blocked one authorises a drink")
		await Kit.steps(self,HZ/3)
		t.check(not notes.has("offered") and not notes.has("drank"),"the guard cannot leave a delayed drain")
		for p: VoxelPart in cuts:
			t.check(not p.has_meta(&"ord_red_hedge"),"no residual lease on an unrelated cut")
	f.untouchable = false
	await Kit.close(self,m)


func test_departing_opponent_cannot_fund_a_future_tick() -> void:
	var m := await duel()
	await lane(m,5.96,5.0)
	var f := m.wizard(1).f
	var cuts := _precut(f,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("drank")),"one real blood interval started"):
			for body: Fighter in [m.wizard(0).f,f]:
				body.set_meta(&"duel_side",0)
				body.set_meta(&"duel_players",4)
			for p: VoxelPart in cuts:
				t.check(c.sap_flow(p,1.0/HZ)==0.0 and not p.has_meta(&"ord_red_hedge"),"the new teammate is released immediately")
			await Kit.steps(self,3)
			t.check(c.sips.is_empty(),"no dormant lease can reactivate")
	await Kit.close(self,m)
