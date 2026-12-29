extends "res://tests/dark_floor_kit.gd"
const ID := "root_gate"
const ORDER := "nature+telekinesis"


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
	var id := ID
	var order := ORDER
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"a real Bolt is waiting"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"actual motion at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(4*HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			var own := true
			for entry: Dictionary in hits:
				own = own and entry.part.fighter==f
			t.check(notes.has("pressure") and own and hits.size()>=1 and hits.size()<=3,"only the lead blow and at most one thorn sweep on this runner")
	await Kit.close(self,m)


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


func test_sideways_trip_and_detached_wood() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		# The root starts under the caster, not at the offset wand tip.
		if not t.check(c.races.size()==1 and c.races[0].road.size()>=1,"one advancing root"):
			await Kit.close(self,m)
			return
		var start: Vector3 = c.races[0].road[0]
		var line: Vector3 = (c.ev.lock_point-start).slide(UP).normalized()
		t.check(not line.is_zero_approx() and line.dot(c.races[0].d)>0.999,"the leg of the root runs to the lock")
		var budget: float = c.budget
		var serial: int = c.cast_id
		if t.check(await until(HZ*2,func():return notes.has("tripped") and notes.has("debris") and hits.size()>=2),"root turns into a club and leaves wood"):
			t.check(notes.tripped==f.get_instance_id() and notes.scratched.fighter==f and absf(notes.sideways.dot(line))<0.01,"a scratch on the intended shin and a perpendicular trip")
			var prop: Breakable.Piece = notes.debris
			t.check(is_instance_valid(prop) and prop.get_meta(&"kind")=="wood" and prop.get_meta(&"torn_root")==serial and prop.is_in_group(&"ammo"),"same cast leaves real reusable debris")
			var spent := 0.0
			for item: Dictionary in hits:
				spent += item.h.momentum()
			t.check(spent>0.0 and spent<=budget+0.001,"thrust, sweep and thorns share the cap")
	await Kit.close(self,m)


func test_blades_cut_the_live_trail_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.races.is_empty() and c.races[0].road.size()>4),"a growing line"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.races[0].road[2]+UP*0.06
		var edge: Vector3 = c.flat_aim().cross(UP)
		c.blade(at-edge,at+edge,0.023)
		await Kit.steps(self,2*HZ)
		t.check(notes.has("cut") and not notes.has("ripped") and hits.is_empty(),"a cut severs the route before it lifts")
	await Kit.close(self,m)


func test_fire_reaches_the_actual_trail_only() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.46,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.races.is_empty() and c.races[0].road.size()>4),"root crossed floor"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.races[0].road[3]+UP*0.06
		c.flame(at+UP*2.0,0.08)
		t.check(not c.races.is_empty(),"fire above the trail misses")
		pairs_of(m).touch("fire","bolt",at)
		await Kit.steps(self,HZ)
		t.check(notes.has("burnt") and hits.is_empty(),"on-line fire stops all later hits")
	await Kit.close(self,m)


func test_arcane_drops_the_root_before_the_side_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.45,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.swings.is_empty()),"wood ripped from the floor"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("arcane","bolt",c.swings[0].at)
		t.check(notes.has("dropped") and c.swings.is_empty(),"Arcane breaks the moving grip")
		await Kit.steps(self,HZ)
		t.check(not notes.has("tripped"),"no later trip after release")
	await Kit.close(self,m)
