extends "res://tests/dark_floor_kit.gd"
const ID := "arc_cage"
const ORDER := "time+lightning"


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


func test_the_entry_blow_and_live_shocks_share_one_budget_and_one_slow() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","greaves"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("time_slow") and hits.size()>0),"the Time carrier landed"):
			var claims: Dictionary = c.clockwork._claims
			var cutoff: float = claims[f.get_instance_id()]
			t.check(await until(HZ,func():return hits.size()>=3),"at least two live shocks on metal")
			if t.check(claims.size()==1 and float(claims[f.get_instance_id()])==cutoff,"no refreshed control"):
				await Kit.steps(self,HZ*2)
				var total := 0.0
				var shocks := 0
				for row: Dictionary in hits:
					total += row.h.momentum()
					if row.h.get_meta(&"amber_charge",false):
						shocks += 1
						t.check(row.h.charge_e>0.0 and row.h.kind=="burn","real electrical burns")
				t.check(total<=cap+0.001 and shocks>=2 and shocks<=4 and not notes.has("replay"),"bounded electrical share, never a delayed full strike")
	await Kit.close(self,m)


func test_a_dry_bare_rival_can_become_conductive_after_the_hit() -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("time_slow") and hits.size()==1),"one bare impact"):
			await Kit.steps(self,HZ/3)
			t.check(not notes.has("shock") and hits.size()==1,"no empty-air tick")
			Matter.current.wet_part(f.torso,1.0)
			t.check(await until(HZ/2,func():return hits.size()>=2 and notes.has("shock")),"a real fresh conductor activates the next arc")
	await Kit.close(self,m)


func test_grounding_kills_the_arc_but_chaos_breaks_the_clock_too() -> void:
	for school: String in ["earth","chaos"]:
		var m := await duel()
		await lane(m,6.11,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["lorica"])
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("time_slow")),"a live slow"):
				pairs_of(m).touch(school,"blunt",f.torso.global_position)
				t.eq(f.has_meta(&"hour_grip"),school=="earth","Earth stops charge while Chaos stops both")
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and not notes.has("shock") and notes.has("grounded" if school=="earth" else "popped"),"the counter landed before the first tick")
		await Kit.close(self,m)


func test_removing_a_real_plate_between_ticks_stops_the_next_one() -> void:
	var m := await duel()
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return hits.size()==2 and notes.has("shock")),"a live charged breastplate"):
			f.set_armor_pieces([])
			await Kit.steps(self,HZ)
			t.check(hits.size()==2 and notes.shock==1,"the clock never electrifies a plate that was removed")
	await Kit.close(self,m)


func test_wet_rubber_cannot_route_an_arc_into_a_dry_chest() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("time_slow")),"paid clock reached the dry rival"):
			var p: VoxelPart = f.arm.L.fore
			var cuff := preload("res://scripts/duel/pairs/rubber_plate.gd").put(c,p,1.0)
			if t.check(not cuff.is_empty() and p.has_meta(&"ord_rubber_carom"),"one real insulating sleeve"):
				Matter.current.wet_part(p,1.0)
				t.check(c._conductor(f)==null,"the remaining dry body cannot conduct for an insulated arm")
				await Kit.steps(self,HZ/3)
				t.check(not notes.has("shock"),"no false burn at the chest")
				preload("res://scripts/duel/pairs/rubber_plate.gd").lift(c,cuff)
				t.check(c._conductor(f)==p,"the exposed wet arm conducts again")
				t.check(await until(HZ/2,func():return notes.has("shock")),"a live tick followed the actual conductor")
	await Kit.close(self,m)
