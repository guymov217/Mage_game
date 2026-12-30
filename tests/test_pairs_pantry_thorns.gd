extends "res://tests/dark_floor_kit.gd"
const ID := "pantry_thorns"
const ORDER := "space+nature"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await mouth_ward(ID,ORDER)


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


func _crate(m: DuelMatch,f: Fighter) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(2.19,1.69,0.21)
	var b := Breakable.make(m.court,"hub_crate","wood",foot_of(f)+Vector3.BACK*0.913,0.0,box,Vector3.UP*0.847,[],{},false,0.32)
	b.has_chunk_model = false
	return b


func test_one_actual_cover_face_takes_the_nearest_limb_and_holds_it() -> void:
	var m := await duel()
	await lane(m,5.74,5.93)
	var f := m.wizard(1).f
	var b := _crate(m,f)
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1 and c.marks[0].binds,"a gate anchored to the crate"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks[0]
		t.check(q.socket.body==b and q.socket.point.distance_to(q.at+Vector3.UP*0.97)<1.32,"one actual crate supplied the socket")
		if t.check(await until(HZ,func():return notes.has("pinned")),"the covering face caught a limb"):
			var link: Dictionary = c.tethers[f.get_instance_id()]
			var knot: Node = link.knot
			await Kit.steps(self,4)
			t.check(knot.limbs==[notes.limb] and link.part.fighter==f and knot.anchor.is_equal_approx(q.socket.tip),"the touched part stays tied to this face")
			t.check(f.slow_timer>0.0 and hits.size()==1 and q.gate.passes==1,"real movement penalty after one side impact")
			t.check(not notes.has("passed") and not notes.has("landing"),"no vertical passage in this order")
			await Kit.steps(self,HZ)
			t.check(not is_instance_valid(knot) or knot.done,"the same grip released")
	await Kit.close(self,m)


func test_open_floor_keeps_one_contact_without_a_fake_pin() -> void:
	var m := await duel()
	await lane(m,5.83,5.93)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1 and not c.marks[0].binds,"an exposed lane"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("open_floor") and notes.has("pressure") and hits.size()==1 and not notes.has("pinned"),"a sharp floor root without a wall grip")
	await Kit.close(self,m)


func test_departure_from_cover_and_a_broken_crate_defeat_the_warning() -> void:
	for counter: String in ["step","destroy","seal"]:
		var m := await duel()
		await lane(m,5.68,5.93)
		var f := m.wizard(1).f
		var b := _crate(m,f)
		await Kit.steps(self,3)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1 and c.marks[0].binds,"a visible cover threat"):
			var notes: Dictionary = c.told
			var q: Dictionary = c.marks[0]
			if counter=="step":
				f.teleport(foot_of(f)+Vector3.FORWARD*0.91,true)
			elif counter=="destroy":
				b.away()
			else:
				pairs_of(m).touch("arcane","blunt",q.exit)
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("pinned"),"no phantom replacement on "+counter)
		await Kit.close(self,m)


func test_live_anchor_burns_or_vanishes_and_releases_early() -> void:
	for counter: String in ["fire","destroy"]:
		var m := await duel()
		await lane(m,5.86,5.93)
		var f := m.wizard(1).f
		var b := _crate(m,f)
		await Kit.steps(self,3)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("pinned")),"a physical grip to remove"):
				var q: Dictionary = c.tethers[f.get_instance_id()]
				var knot: Node = q.knot
				if counter=="fire":
					pairs_of(m).touch("fire","blunt",q.socket.tip)
				else:
					b.away()
				await Kit.steps(self,3)
				t.check(not is_instance_valid(knot) or knot.done,"early release after "+counter)
				t.check(notes.has("burnt" if counter=="fire" else "loose"),"the right release cause")
		await Kit.close(self,m)


func test_a_screen_shields_the_active_portal_without_replacing_the_crate() -> void:
	var m := await duel()
	await lane(m,5.86,5.93)
	var f := m.wizard(1).f
	var crate := _crate(m,f)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pinned")),"a real portal pin"):
			var tether: Dictionary = c.tethers[f.get_instance_id()]
			var exit: Vector3 = tether.exit
			var top := exit+UP*0.61
			var screen := BoxShape3D.new()
			screen.size = Vector3(0.74,0.084,0.74)
			Breakable.make(m.court,"ac_low_wall","stone",exit+UP*0.32,0.0,screen,Vector3.ZERO,[],{},false,0.28)
			await Kit.steps(self,2)
			t.check(not c.sees(top,exit) and tether.socket.body==crate,"the panel only covers the aperture")
			c.arcane(top,0.19)
			t.check(not tether.knot.done and c.tethers.has(f.get_instance_id()),"a counter cannot cut the hold through stone")
			c.arcane(exit,0.19)
			t.check(tether.knot.done and not c.tethers.has(f.get_instance_id()),"the exposed lip is still a working counter")
	await Kit.close(self,m)
