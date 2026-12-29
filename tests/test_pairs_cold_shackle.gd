extends "res://tests/freight_kit.gd"
const ID := "cold_shackle"
const ORDER := "ice+animation"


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
	await _moving(ID,ORDER)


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
	_bench(m,foot_of(m.wizard(1).f)+Vector3.BACK*1.12)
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


func test_empty_lane_still_allows_an_ice_stab() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.53,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(2*HZ,func():return marks.has("empty") and not hits.is_empty()),"a real stab without an eligible prop"):
			t.check(hits[0].h.kind=="stab" and hits[0].h.heat<0.0 and not marks.has("latched"),"no free clamp")
	await Kit.close(self,m)


func _clipped(m: DuelMatch) -> Node:
	await lane(m,6.53,5.0)
	var f := m.wizard(1).f
	var b := _bench(m,foot_of(f)+Vector3.BACK*0.98)
	var who := b.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.clamps.is_empty()),"an object is attached"):
		t.check(c.told.latched==who and c.clamps[0].p==c.told.pierced,"the exact piece of stock and the actual struck limb")
		return c
	return null


func test_a_real_cuff_twitches_and_thaws_with_its_original_mass() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _clipped(m)
	if is_instance_valid(c):
		var q: Dictionary = c.clamps[0]
		var p: VoxelPart = q.p
		var prior := p.mass-float(q.mass)
		var marks: Dictionary = c.told
		t.check(q.mass>0.0 and q.slot.get_meta(&"raised_by")==c.source.get_instance_id(),"real load and one slot")
		if t.check(await until(2*HZ,func():return marks.has("jerked")),"the seeded impulse reached the limb"):
			t.check(q.body.global_position.distance_to(p.to_global(q.local))<0.34 and marks.jerked==p,"physical chair follows its limb")
			c.flame(q.pt,0.44)
			t.check(marks.has("thawed") and is_equal_approx(p.mass,prior) and c.clamps.is_empty(),"heat returned the exact added mass")
	await Kit.close(self,m)


func test_necromancy_takes_the_live_prop() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _clipped(m)
	if is_instance_valid(c):
		var q: Dictionary = c.clamps[0]
		var before: float = q.p.mass
		pairs_of(m).touch("necromancy","bolt",q.pt)
		t.check(c.told.has("seized") and q.p.mass<before and q.mass==0.0 and c.clamps.is_empty(),"the counter released the load")
	await Kit.close(self,m)


func test_fire_melts_the_travelling_shard() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.73,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one flying shard"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		c.flame(p.pos,0.47)
		t.check(marks.has("melted") and not p.in_flight(),"flame consumed the actual piece")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not marks.has("latched"),"no remote ice wound")
	await Kit.close(self,m)


func test_a_worn_clamp_is_not_a_second_ice_charge() -> void:
	const Freight := preload("res://scripts/duel/pairs/rime_freight.gd")
	var m := await lab_match(BOOK[ID])
	var c := await _clipped(m)
	if is_instance_valid(c):
		var q: Dictionary = c.clamps[0]
		var item := Freight.nearest(m.court,q.pt+Vector3.UP*0.37)
		t.check(item.is_empty() or item.body!=q.body,"a paid live cuff is never loose ice")
		var mounted: float = q.p.mass
		q.slot.retire()
		t.check(c.clamps.is_empty() and q.p.mass<mounted and q.mass==0.0,"summon eviction removed its exact load once")
	await Kit.close(self,m)
