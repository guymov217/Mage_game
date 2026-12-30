extends "res://tests/mind_draw_kit.gd"
const ID := "view_lot"
const ORDER := "chaos+psychic"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await mind_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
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
		t.eq(offer.call(),"rune","mark the runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	mind_seed(m,ORDER,"psychic")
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
			t.check(await until(HZ*2,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	mind_audit(ORDER)


const TurnCheck := preload("res://scripts/duel/pairs/mind_motion.gd")


func test_empty_view_has_one_private_double_brow_and_one_bounded_turn() -> void:
	var m := await duel()
	await lane(m,7.11,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		mind_paid(c,ORDER)
		t.check(c.ticket.deck==["psychic"] and c.roll_ids==["psychic+psychic"] and c.private_pages.is_empty(),"blank court has one native private response")
		t.check(is_equal_approx(c.actor.spec.power,minf(2.25,c.spec.power*c.boost)),"no double multiplier")
		if t.check(await until(HZ,func():return notes.has("reversed")),"accepted brow leads to a short turn"):
			var turn := TurnCheck.current(f)
			t.check(hits.size()==1 and hits[0].part==f.head and turn!=null and turn.drive(Vector3(1.0,0.0,-1.0))==Vector3(-1.0,0.0,1.0),"both horizontal axes, one actual head wound")
			c.lit_segment(f.head.global_position-UP*0.12,f.head.global_position+UP*0.19,0.17,f)
			t.check(TurnCheck.current(f)==null,"Light ends the response early")
	await Kit.close(self,m)


func test_turning_away_filters_a_real_flying_body_from_the_view() -> void:
	var m := await duel()
	await lane(m,6.74,5.0)
	var f := m.wizard(1).f
	var home := pairs_of(m)
	var cam: MagisterCam = m.inputs[1].cam
	var d := (m.wizard(0).f.torso.global_position-f.torso.global_position).slide(UP).normalized()
	cam.yaw = atan2(d.x,d.z)
	cam.pitch = 0.0
	var p: SolidPieces.Piece = m.court.solid.spawn({"mat":"stone_pebble","cast":848791,"school":"earth","kind":"blunt","form":"bolt","caster":m.wizard(0).f,
		"pos":f.head.global_position+d*2.1+d.cross(UP)*0.99,"vel":d.cross(UP)*1.6,"mass_kg":0.67,"size_m":0.083,"g":0.0})
	var sight := MindCards.viewed(home,f,21.5)
	t.check(p.in_flight() and sight.has("earth") and sight.earth.distance_to(p.pos)<0.1,"the native projectile, not an enemy list")
	var options := MindCards.pool(Pairs.table(),"bolt",true,true)
	t.eq(MindCards.narrow(options,sight.keys(),true),["earth"],"one visible source")
	cam.yaw += PI
	var back := MindCards.viewed(home,f,21.5)
	t.check(not back.has("earth"),"turning away removes its school")
	t.eq(MindCards.narrow(options,back.keys(),true),["psychic"],"blank view fallback")
	await Kit.close(self,m)


func test_time_rewinds_an_actual_moving_trace_before_any_mind_contact() -> void:
	var m := await duel()
	await lane(m,9.03,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"moving trace"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",c.thrown.front().pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("rewound") and hits.is_empty() and TurnCheck.current(f)==null,"Time leaves no invisible delayed turn")
	await Kit.close(self,m)


func test_view_can_choose_only_installed_and_payable_bodies() -> void:
	var table_: Dictionary = Pairs.table().duplicate(true)
	table_.erase("earth+psychic")
	var open := MindCards.pool(table_,"bolt",true,true,true,true)
	var limited := MindCards.pool(table_,"bolt",true,false,false,false)
	t.check("earth" not in open and "blood" in open and "blood" not in limited,"missing actor or wounded arm cannot enter the draw")
	t.eq(MindCards.narrow(limited,["animation","blood","chaos","earth"],true),["psychic"],"only safe fallback")
	t.check("psychic+psychic" not in table_ and MindCards.row(table_,"psychic+psychic").forms.size()==8,"not an extra book entry")


func test_one_visible_blood_projectile_pays_the_exact_native_split() -> void:
	var m := await duel()
	await lane(m,7.06,5.0)
	var f := m.wizard(1).f
	var home := pairs_of(m)
	var d := (m.wizard(0).f.torso.global_position-f.torso.global_position).slide(UP).normalized()
	m.inputs[1].cam.yaw = atan2(d.x,d.z)
	m.inputs[1].cam.pitch = 0.0
	var p: SolidPieces.Piece = m.court.solid.spawn({"mat":"stone_pebble","cast":848792,"school":"blood","kind":"blunt","form":"bolt","caster":m.wizard(0).f,
		"pos":f.head.global_position+d*2.62+d.cross(UP)*1.23,"vel":d.cross(UP)*0.29,"mass_kg":0.69,"size_m":0.083,"g":0.0})
	t.check(p.in_flight() and MindCards.viewed(home,f,22.0).has("blood"),"a real visible source")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		mind_paid(c,ORDER)
		t.check(c.ticket.blood and c.roll_ids==["blood+psychic"],"view selects one native Blood roll")
		t.check(c.ev.blood_debt>0.0 and c.ev.mana_before>c.ev.mana_after and _story_receipt(c,ID,"bolt"),"one paid wound plus only the premium")
		var duplicate: Dictionary = c.ticket.duplicate(true)
		duplicate.blood = false
		t.check(not MindCards.valid(c,duplicate,true),"dropping the Blood obligation invalidates the receipt")
	await Kit.close(self,m)
