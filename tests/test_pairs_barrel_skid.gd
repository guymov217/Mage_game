extends "res://tests/freight_kit.gd"
const ID := "barrel_skid"
const ORDER := "water+animation"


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
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _rolled(m: DuelMatch,dist := 6.84) -> Node:
	await lane(m,dist,5.0)
	_bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.08)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		return c
	return null


func test_skid_keeps_its_heading_and_lays_a_real_track() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _rolled(m)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var hit := m.wizard(1).f
		var hits := gravity_hits(m,hit,ORDER)
		t.check(is_equal_approx(marks.wet_mass,c.prop.kg*Tuning.f("combo.water_animation.mass_mult")),"wet material carries extra mass")
		if t.check(await until(HZ,func():return marks.has("skate") and marks.has("trail")),"a sliding body and wet track"):
			t.check(c.thrown[0].vel.normalized().dot(marks.aim)>0.98 and pairs_of(m).water_floor.pools.has(marks.trail),"straight line and ordinary water")
			if t.check(await until(HZ,func():return marks.has("pressure") and not hits.is_empty()),"real contact"):
				t.check(hits.size()==1 and hits[0].h.wet>0.0 and marks.soaked.fighter==hit,"one wet wound")
	await Kit.close(self,m)


func test_ice_bends_the_jet_before_the_slide() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _rolled(m)
	if is_instance_valid(c) and t.check(not c.wake.is_empty(),"a short jet before launch"):
		var d: Vector3 = c.wake.dir
		c.cold(c.wake.from,0.18)
		t.check(c.told.has("bent") and c.wake.dir.dot(d)<0.89,"the unopened heading can be bent")
	await Kit.close(self,m)


func test_ice_speeds_a_live_slide_without_turning_it() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _rolled(m,8.21)
	if is_instance_valid(c) and t.check(await until(HZ,func():return c.told.has("skate")),"barrel in play"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		c.cold(p.pos,0.31)
		await Kit.steps(self,2)
		t.check(c.told.get("fast")==p.id and p.vel.length()>before.length() and p.vel.normalized().dot(before.normalized())>0.99,"ice after release lengthens the slide")
	await Kit.close(self,m)


func test_no_stock_no_ghost_projectile() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.61,5.0)
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(marks.has("no_prop") and not marks.has("trail") and hits.is_empty(),"an empty floor cannot supply a barrel")
	await Kit.close(self,m)


func test_a_seizure_at_the_visible_jet_ends_the_pending_slide() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _rolled(m,7.41)
	if is_instance_valid(c) and t.check(not c.wake.is_empty(),"a charge is being wetted"):
		var marks: Dictionary = c.told
		var hits := gravity_hits(m,m.wizard(1).f,ORDER)
		var at: Vector3 = c.ev.tip
		c.felt("necromancy",at,0.06,1.0,at)
		t.check(c.retired and marks.has("seized") and not is_instance_valid(c.post),"jet and slot both released")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not marks.has("skate") and not marks.has("trail"),"no body or water appears later")
	await Kit.close(self,m)
