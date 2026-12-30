extends "res://tests/mouth_draw_kit.gd"
const ID := "lucky_exit"
const ORDER := "space+chaos"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await _mouth_ward(ID,ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	var m := await duel({"seed":_seed_for(ORDER,"water","beside")})
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=2 and notes.has("pressure"),"a real moving target took the rolled contact")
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


func test_distinct_native_payloads_and_seeded_side_contract() -> void:
	_audit_mouth_pool(ORDER)
	var m := await duel({"seed":_seed_for(ORDER,"water","beside")})
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.plays.size()==1 and c.actor.marks.size()==1,"one native Cascade"):
		_paid_once(c)
		var notes: Dictionary = c.told
		var q: Dictionary = c.actor.marks[0]
		var mouth: Vector3 = q.exit
		t.check(c.face=="beside" and q.gate.exit.is_equal_approx(mouth) and notes.exit.is_equal_approx(mouth) and c.settled=="space+water","the chime and the actual side agree")
		t.check(q.gate.passes==0 and q.due-q.born>=Tuning.f("combo.space_exit_telegraph_s")-0.001,"no early shot")
		if t.check(await until(HZ*2,func():return not hits.is_empty()),"actual side contact"):
			t.check(notes.has("pressure") and notes.has("soaked") and q.gate.passes==1,"the native contact wets the moving body")
	await Kit.close(self,m)


func test_same_payload_can_arrive_from_four_distinct_mouths() -> void:
	for face: String in ["above","behind","below","beside"]:
		var m := await duel({"seed":_seed_for(ORDER,"earth",face)})
		await lane(m,5.83,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.actor.marks.size()==1,"one stone mouth"):
			var q: Dictionary = c.actor.marks[0]
			var d: Vector3 = q.exit-q.at
			var notes: Dictionary = c.told
			t.check(c.face==face and c.settled=="space+earth" and q.exit.is_equal_approx(q.gate.exit),"native stone and actual opening")
			match face:
				"above":
					t.check(d.y>=2.0 and d.slide(Vector3.UP).length()<0.1,"overhead")
				"below":
					t.check(d.y>0.0 and d.y<0.39,"at the ground")
				"behind":
					t.check(d.dot(c.flat_aim())>2.0,"beyond the mark")
				"beside":
					t.check(absf(d.dot(c.flat_aim().cross(Vector3.UP)))>2.0 and d.y>0.91,"flank")
			t.check(await until(HZ*2,func():return notes.has("pressure") and not hits.is_empty()),"the same slab lands from "+face)
		await Kit.close(self,m)


func test_time_and_arcane_stop_the_native_exit() -> void:
	await _stop_mouth(ID,ORDER)


func test_ranked_multiplies_only_once_and_never_rolls_a_different_form() -> void:
	var m := await duel({"seed":_seed_for(ORDER,"water","beside"),"ranked":true})
	await lane(m,5.74,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		_paid_once(c)
		t.check(is_equal_approx(c.boost,Tuning.f("chaos.power_ranked")) and c.actor.spec.form=="bolt","ranked boost once and the same ending")
		var limited: Dictionary = Pairs.table().duplicate(true)
		limited["space+water"].forms = ["wall"]
		limited.erase("space+earth")
		var choices := MouthCards.pool(limited,"bolt",false,true)
		t.check(not "water" in choices and not "earth" in choices,"missing row and wrong form cannot be rolled")
	await Kit.close(self,m)


func test_pending_beast_and_furniture_need_their_own_registration_and_reserve() -> void:
	var table: Dictionary = Pairs.table().duplicate(true)
	table.erase("space+beasts")
	table["space+space"] = table["space+earth"].duplicate(true)
	var pending := MouthCards.pool(table,"bolt",false,true,true)
	t.check("animation" in pending and "beasts" not in pending and "space" not in pending and "chaos" not in pending,"stock and a free slot cannot invent a missing direction")
	# Simulate installation without registering a new spell or launching a dummy.
	table["space+beasts"] = table["space+earth"].duplicate(true)
	var dry := MouthCards.pool(table,"bolt",false,false,true)
	var busy := MouthCards.pool(table,"bolt",false,true,false)
	var full := MouthCards.pool(table,"bolt",false,true,true)
	t.check("beasts" in dry and "animation" not in dry,"only the furniture needs a real prop")
	t.check("animation" not in busy and "beasts" not in busy and "water" in busy,"a saturated summon cap removes both candidates only")
	t.check("beasts" in full and "animation" in full,"both physical requirements met")
	t.check(MouthCards.pool(table,"bogus",false,true,true).is_empty(),"unsupported parent form is never rolled")
