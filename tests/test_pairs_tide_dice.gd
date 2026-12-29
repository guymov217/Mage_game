extends "res://tests/tide_roll_kit.gd"
const ID := "tide_dice"
const ORDER := "water+chaos"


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


func test_deterministic_wet_weight_and_trace_confidence() -> void:
	tide_pool(false)


func test_a_paid_flood_uses_the_larger_multiplier_only_and_leaves_the_tint() -> void:
	var m := await lab_match(BOOK[ID],{"seed":tide_seed(false,"water")})
	await lane(m,6.44,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		tide_check(c,ORDER)
		var marks: Dictionary = c.told
		var gain := maxf(Tuning.f("chaos.power"),Tuning.f("combo.double_power"))
		t.check(c.settled=="water+water" and is_equal_approx(c.boost,gain) and is_equal_approx(c.actor.spec.power,minf(2.25,gain*c.spec.power)),"one Torrent multiplier")
		if t.check(await until(HZ*2,func():return marks.has("puddle") and not hits.is_empty()),"a paid water contact"):
			var patch: Dictionary = marks.puddle
			t.check(pairs_of(m).water_floor.pools.has(patch) and patch.ord_tint.is_equal_approx(Caster.school_color("water")),"the floor retained the actual result")
			t.check(hits.size()==1 and hits[0].h.wet>0.0,"one real wet impact")
	await Kit.close(self,m)


func test_time_locks_a_misleading_colour_without_a_reroll() -> void:
	var m := await lab_match(BOOK[ID],{"seed":tide_seed(false,"water",true)})
	await lane(m,7.91,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one moving jet"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var trace: WandTrace = m.inputs[0].last_trace
		t.check(c.hint!="water" and is_instance_valid(trace) and trace.part_count()>=2 and trace.part_color(1).is_equal_approx(Caster.school_color(c.hint)),"a false early trace")
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(marks.get("fixed")=="water" and c.hint=="water" and c.settled=="water+water" and p.in_flight(),"the jet survives the lock")
		t.check(await until(HZ*2,func():return marks.has("pressure") and marks.has("puddle")),"the locked water jet reached the rival")
	await Kit.close(self,m)


func test_the_roll_dispatches_the_actual_non_double_actor() -> void:
	var m := await lab_match(BOOK[ID],{"seed":tide_seed(false,"sound")})
	await lane(m,6.61,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		tide_check(c,ORDER)
		var marks: Dictionary = c.told
		t.check(c.settled=="water+sound" and c.actor.get_script().resource_path==Pairs.table()[c.settled].script,"the installed water hammer")
		if t.check(await until(HZ*2,func():return marks.has("puddle")),"the reaction left a real patch"):
			t.check(marks.puddle.ord_tint.is_equal_approx(Caster.school_color("sound")),"the true payload coloured the pool")
	await Kit.close(self,m)


func test_the_double_tints_its_native_pool_without_spending_a_second_floor_slot() -> void:
	var m := await lab_match(BOOK[ID],{"seed":tide_seed(false,"water")})
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	const TideFloor := preload("res://scripts/duel/pairs/room_water.gd")
	var floor_: TideFloor = pairs_of(m).water_floor
	var before: int = floor_.pools.size()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("flood") and marks.has("puddle")),"the flood and tint are both present"):
			t.check(is_same(marks.flood,marks.puddle) and floor_.pools.size()==before+1,"only one native water surface")
			t.check(marks.flood.r>1.4 and marks.flood.has("ord_tint"),"the wider pool carries the tell")
	await Kit.close(self,m)
