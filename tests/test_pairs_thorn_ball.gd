extends "res://tests/dark_floor_kit.gd"
const ID := "thorn_ball"
const ORDER := "nature+beasts"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return (notes.has("sprout") or notes.has("bite")) and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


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
		t.eq(offer.call(),"wall","spined hedge")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_the_running_root_can_be_cut_or_burnt_before_the_pod() -> void:
	for cut: bool in [true,false]:
		var m := await lab_match(BOOK[ID])
		await lane(m,8.17,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(not c.roots.is_empty(),"the seed must travel first"):
			var notes: Dictionary = c.told
			await Kit.steps(self,7)
			var front: Vector3 = c.roots[0].a+UP*0.105
			pairs_of(m).touch("blades" if cut else "fire","cut" if cut else "flame",front)
			t.check(notes.has("severed" if cut else "burned") and c.roots.is_empty(),"the live runner was interrupted")
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("hatch"),"the dead tip cannot materialize behind the cut")
		await Kit.close(self,m)


func test_prong_and_rolling_bite_share_one_real_ankle_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.75,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ*2,func():return hits.size()>=2),"a live sprout and bite"):
			t.check(hits[0].h.kind=="blunt" and hits[0].part==notes.sprout and hits[0].h.velocity.y>0.0,"the original tip lifts the shin")
			t.check(hits[1].h.kind=="cut" and hits[1].part==notes.bite and notes.bite.fighter==f,"the released beast cuts a leg")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=budget+0.001,"the paired impacts share one allowance")
	await Kit.close(self,m)


func test_thorns_protect_the_live_hull_but_not_against_fire() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.91,5.0)
	var c := await cast_pair(m,BOOK[ID],"raise",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"raise") and t.check(c.pets.size()==1,"one guard for one slot"):
		var guard: Node3D = c.pets[0]
		var a := guard.global_position+UP*0.32
		pairs_of(m).touch("blades","cut",a)
		var deadline: float = guard.timer
		await Kit.steps(self,5)
		pairs_of(m).touch("blades","cut",a)
		t.check(guard.timer>c.age and guard.timer==deadline and guard.has_meta(&"raised_by"),"a second slash cannot renew the curl")
		pairs_of(m).touch("fire","flame",a)
		t.check(c.told.has("burned") and c.pets.is_empty() and not guard.has_meta(&"raised_by"),"fire works with the spines up")
	await Kit.close(self,m)


func test_a_curled_guard_only_grazes_the_crossing_foe_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.73,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"raise",f.torso.global_position)
	if windy_paid(c,ID,"raise") and t.check(c.pets.size()==1,"paid thorn guard"):
		var guard: Node3D = c.pets[0]
		var a := guard.global_position+UP*0.32
		pairs_of(m).touch("blades","cut",a)
		f.teleport(guard.global_position+Vector3.RIGHT*0.56,true)
		if t.check(await until(HZ/3,func():return not hits.is_empty()),"a crossing grazed the actual foe"):
			await Kit.steps(self,9)
			t.check(hits.size()==1 and hits[0].part==c.told.thorn and hits[0].h.kind=="cut","no repeated damage every tick of a curl")
			pairs_of(m).touch("psychic","bolt",a)
			t.check(c.pets.is_empty() and c.told.has("scared"),"counter the live guard")
	await Kit.close(self,m)
