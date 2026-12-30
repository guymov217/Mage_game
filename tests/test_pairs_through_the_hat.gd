extends "res://tests/mouth_draw_kit.gd"
const ID := "through_the_hat"
const ORDER := "chaos+space"


# Keep the ordinary first-stroke and hit witnesses. The column lane cannot
# demonstrate a paid opening. The room chooses the actual card before the draw.
var _sweep_form := ""
var _rival_hand := false


func _form(id: String, form: String) -> void:
	_sweep_form = "" if form=="imbue" else form
	await super(id,form)
	_sweep_form = ""


func lab_match(symbols: Array, o := {}) -> DuelMatch:
	if _sweep_form.is_empty() and not _rival_hand:
		return await super(symbols,o)
	var opts: Dictionary = o.duplicate()
	if not opts.has("seed"):
		var ending := "bolt" if _rival_hand else _sweep_form
		opts.seed = _seed_for(ORDER,"water","beside",ending)
	return await super(symbols,opts)


func lane(m: DuelMatch, gap := 10.0, z := 2.6) -> void:
	if _rival_hand:
		# The caster faces the other way and the same side roll flips with him.
		z = -5.0
	elif not _sweep_form.is_empty():
		z = 5.0
		if _sweep_form=="burst":
			gap = 9.0
	await super(m,gap,z)


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	_rival_hand = true
	await from_the_other_seat([ID])
	_rival_hand = false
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
		t.eq(offer.call(),"burst","ground crossing")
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


func test_all_installed_projectiles_and_the_ring_only_reveal() -> void:
	_audit_mouth_pool(ORDER)
	var m := await duel({"seed":_seed_for(ORDER,"water")})
	await lane(m,5.84,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.outlet.marks.size()==1,"one cold gate"):
		var q: Dictionary = c.outlet.marks[0]
		var notes: Dictionary = c.told
		t.check(c.hint=="chaos" and not q.revealed and c.plays.is_empty(),"nothing has been shipped in the magenta trace")
		if t.check(await until(HZ,func():return notes.has("reveal")),"the actual colour flashes before departure"):
			t.check(q.revealed and notes.reveal=="water" and q.gate.passes==0,"the tell precedes the physical pass")
		if t.check(await until(HZ,func():return notes.has("from_ring")),"a real outgoing card"):
			_paid_once(c)
			t.check(c.plays.size()==1 and c.settled=="water+space" and c.actor.ev.tip.is_equal_approx(q.exit) and q.gate.passes==1,"one native Water projectile from that side")
			t.check(await until(HZ*2,func():return notes.has("pressure") and not hits.is_empty()),"one paid native impact")
	await Kit.close(self,m)


func test_burst_splits_once_and_wall_falls_back_to_one_real_bolt() -> void:
	for form: String in ["burst","wall"]:
		var m := await lab_match(BOOK[ID],{"seed":_seed_for(ORDER,"water","beside",form)})
		# The rightmost Burst ray crosses the column at (3, 3.5) even
		# when all three landing sites have room. Keep its sightline open.
		await lane(m,10.0 if form=="burst" else 5.0,5.93 if form=="burst" else 5.0)
		var f := m.wizard(1).f
		# Place the wall on the floor, as in the paid wall sweep. The burst
		# should open over the three clear slots across the target's lane.
		var aim := foot_of(f)-Vector3.RIGHT if form=="wall" else foot_of(f)-Vector3.RIGHT*0.34
		var c := await cast_pair(m,BOOK[ID],form,aim)
		if windy_paid(c,ID,form):
			var n := 3 if form=="burst" else 1
			var seen := {}
			for card: Dictionary in c.ticket.tickets:
				seen[card.id] = true
			var slots := []
			for q: Dictionary in c.outlet.marks:
				slots.append([q.index,q.at,q.exit])
			print("HAT_SPLIT ",form," tip=",c.ev.tip," lock=",c.ev.lock_point," slots=",slots," notes=",c.told.keys())
			t.check(c.ticket.tickets.size()==n and seen.size()==n and c.outlet.marks.size()==n,form+" one distinct ticket per legal exit")
			if t.check(await until(HZ,func():return c.plays.size()==n),form+" each visible gate shipped once"):
				_paid_once(c)
				var shares := 0.0
				for child: Node in c.plays:
					shares += float(child.budget)
					t.eq(child.spec.form,"bolt","only a flight goes through")
				t.check(shares<=c.budget+0.001 and c.told.has("wall_to_bolt")==(form=="wall"),"the original budget and the wall rule")
		await Kit.close(self,m)


func test_seal_or_rewind_before_any_physical_departure() -> void:
	await _stop_mouth(ID,ORDER)


func test_blood_projectile_is_not_a_free_roll() -> void:
	var m := await lab_match(BOOK[ID],{"seed":_seed_for(ORDER,"blood")})
	await lane(m,5.69,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		_paid_once(c)
		t.check(c.ticket.blood and c.ev.open_cut>0.0 and c.ev.blood_debt>0.0 and is_zero_approx(c.spec.mana_cost),"one forearm price")
		if t.check(await until(HZ,func():return not c.plays.is_empty()),"the paid body left"):
			t.check(c.actor.ev.open_cut==c.ev.open_cut and c.actor.ev.blood_debt==c.ev.blood_debt and c.settled=="blood+space","the outgoing spell keeps the original cut")
	await Kit.close(self,m)


func test_incomplete_rows_cannot_supply_a_projectile_even_with_a_valid_wall() -> void:
	var limited: Dictionary = Pairs.table().duplicate(true)
	limited["space+space"] = limited["earth+space"].duplicate(true)
	limited["fire+space"].forms = ["wall"]
	limited["water+space"].erase("forms")
	limited["light+space"].script = ""
	limited["ice+space"] = null
	var options := MouthCards.pool(limited,"wall",true,true,true)
	t.check("earth" in options and "blood" in options,"registered Wall and Bolt are both present")
	for id: String in ["space","chaos","water","light","ice","fire"]:
		t.check(id not in options,"no recursion, missing registration or Wall without a launchable Bolt "+id)
	limited["chaos+space"].erase("forms")
	t.check(MouthCards.pool(limited,"wall",true,true,true).is_empty(),"the paid parent must itself support the ending")
	t.check("water" in MouthCards.pool(Pairs.table(),"wall",true,true,true),"the real registry is unchanged")
