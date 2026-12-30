extends "res://tests/force_draw_kit.gd"
const ID := "high_draw"
const ORDER := "chaos+arcane"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await force_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_actual_moving_target() -> void:
	var m := await duel({"seed":force_seed(ORDER,"metal")})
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
			t.check(hits.size()==1 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await _gripping_sleeve()
	if "--diag-cases-only" in OS.get_cmdline_user_args() and OS.get_environment("ORDAN_EL_REPAIR")=="1":
		print("EL_ONLY high_draw/wizard/grip")
		return
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func _gripping_sleeve() -> void:
	# Impale answers a gripping forearm. An Earth projectile is not a grip.
	var m := await lab_match(BOOK[ID],{"foe":"still","seed":force_seed(ORDER,"ice","imbue")})
	await lane(m,5.2,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		force_paid(c,ORDER)
		var notes: Dictionary = c.told
		var bodies := []
		c.body_affected.connect(func(who: Fighter):bodies.append(who.get_instance_id()))
		if t.check(c.settled=="ice+arcane" and c.coat>0.0 and hits.is_empty() and not notes.has("returned"),"a live rolled grip waits without a preemptive hit"):
			f.teleport(foot_of(me)+Vector3.RIGHT*0.94,true)
			var social := Social.new(m.court)
			var joint := social.hand_joint(f,"R",me.torso)
			f.holding = {"target":{"f":me},"side":"R","part":me.torso,"limb":null,"joint":joint,"extra":null}
			me.grabbed_by = f
			t.check(is_instance_valid(joint) and bodies.is_empty(),"the grip precedes its deferred reply")
			if t.check(await until(HZ/3,func():return notes.has("pinned")),"the native spell pinned the actual holding arm"):
				var nail: Dictionary = c.actor.marks[f.get_instance_id()].links[0]
				t.check(c.coat<=0.0 and nail.p==f.arm.R.fore and nail.base==me.torso and notes.get("caught")==nail.p,"only the real gripping arm was answered")
			social.let_go(f)
			await Kit.steps(self,10)
			t.check(hits.size()==1 and bodies==[f.get_instance_id()] and notes.get("returned")==f.get_instance_id() and notes.get("pressure")==f.get_instance_id(),"one paid response on the same attacker")
	await Kit.close(self,m)


func test_only_available_native_cards_and_a_readable_hint() -> void:
	force_audit(ORDER)


func test_time_and_space_must_reach_the_flight() -> void:
	await force_stop(ID,ORDER)


func test_both_cards_can_repeat_tie_or_outbid_each_other() -> void:
	var pool := ForceCards.pool(Pairs.table(),"bolt",true,true)
	var cfg: Dictionary = Tuning.value(Pairs.table()[ORDER].tuning)
	var repeats := 0
	var ties := 0
	var dearer := 0
	for i in range(1,1001):
		var card := ForceCards.draw(pool,cfg,35,i,true)
		var a := float(Grammar.school(card.a).base_cost)
		var b := float(Grammar.school(card.b).base_cost)
		if card.a==card.b:
			repeats += 1
		elif a==b:
			ties += 1
		if b>a:
			dearer += 1
		if not t.check(card.id==(card.b if b>a else card.a),"base price decides before Arcane or tier"):
			return
	t.check(repeats>0 and ties>0 and dearer>300,"replacement, tie to first, and second wins")
	var m := await lab_match(BOOK[ID],{"seed":force_seed(ORDER,"metal")})
	await lane(m,7.7,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.plays.size()==1,"only a winner can strike"):
		force_paid(c,ORDER)
		var card: Dictionary = c.ticket.tickets[0]
		var out := []
		c._marks(out)
		t.check(c.told.two_tells==[card.first_hint,card.second_hint] and out.size()>=14,"both strands at departure")
		t.check(c.settled=="metal+arcane" and c.thrown.size()==1 and c.thrown[0].school=="chaos","a real iron body retains Chaos flight identity")
	await Kit.close(self,m)


func test_burst_three_independent_contests_share_one_impact_allowance() -> void:
	var m := await lab_match(BOOK[ID],{"seed":force_seed(ORDER,"metal","burst")})
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"burst") and t.check(c.plays.size()==3 and c.ticket.tickets.size()==3,"exactly three native lines"):
		force_paid(c,ORDER)
		var paid := 0.0
		for i in 3:
			var card: Dictionary = c.ticket.tickets[i]
			var child: Node = c.plays[i]
			t.check(card.id==ForceCards.winner(card.a,card.b) and child.spec.subject==card.id and child.spec.form=="bolt" and child.spec.copies==1,"the winner of this line alone")
			paid = maxf(paid,float(ForceCards.Price.tariff(card.order).total))
		t.check(is_equal_approx(paid,float(c.ticket.price.total)),"one highest winning price")
		t.check(c.plays[0].ev.aim_dir.is_equal_approx(c.ev.aim_dir) and c.plays[1].ev.aim_dir.dot(c.plays[2].ev.aim_dir)<0.96,"central aim with separated lateral lines")
		var owners: Dictionary = c.claimants
		var who := f.get_instance_id()
		t.check(await until(HZ*2,func():return not hits.is_empty()),"a paid line lands on the opponent")
		await Kit.steps(self,HZ/2)
		t.check(owners.has(who) and hits.size()==1,"one victim belongs to one impact")
	await Kit.close(self,m)


func test_a_winning_blood_draw_opens_a_real_cut_and_pays_the_rest_in_mana() -> void:
	var m := await lab_match(BOOK[ID],{"seed":force_seed(ORDER,"blood")})
	await lane(m,6.52,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.ticket.blood and c.settled=="blood+arcane","a real winning Blood card"):
		force_paid(c,ORDER)
		var extras := Grammar.extras(c.spec)
		var charge := float(extras.blood_price)/Tuning.f("blood.debt_rate")
		t.check(c.ev.blood_debt>0.0 and c.ev.open_cut>0.0 and c.actor.ev.open_cut==c.ev.open_cut and c.spec.mana_cost>0.0,"one wound and the rest in mana")
		t.check(is_equal_approx(charge/(charge+c.spec.mana_cost),float(Grammar.school("blood").base_cost)/float(c.ticket.price.base)),"the winning blood base determines the split")
	await Kit.close(self,m)


func test_original_bolt_facing_stops_even_a_gravity_winner() -> void:
	await force_ward(ID,ORDER,"gravity")
