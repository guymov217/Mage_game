extends "res://tests/brass_draw_kit.gd"
const ID := "volatile"
const ORDER := "alchemy+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await brass_ward(ID,ORDER)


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
		t.eq(offer.call(),"wall","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"water")})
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
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_paid_sleeve_returns_only_to_a_close_real_attacker() -> void:
	for near: bool in [false,true]:
		var m := await lab_match(BOOK[ID],{"foe":"still","seed":brass_seed(ORDER,"water","imbue"),"pairs_both_seats":true})
		await lane(m,5.54,5.0)
		var me := m.wizard(0).f
		var f := m.wizard(1).f
		t.check(_bare_loadout(me) and _bare_loadout(f),"two ordinary unarmored wizards")
		var hits := gravity_hits(m,f,ORDER)
		var own := gravity_hits(m,me,ORDER)
		var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
		if windy_paid(c,ID,"imbue"):
			var notes: Dictionary = c.told
			t.check(c.coat>0.0 and c.charges.is_empty() and c.hidden=="water" and c.ev.mana_after<c.ev.mana_before,"paid sealed roll without a live bomb")
			if near:
				_arc_stance(f,foot_of(me)+Vector3.RIGHT*1.86)
				await Kit.steps(self,9)
			var sender := await rival_casts(m,BOOK["clay"])
			t.check(is_instance_valid(sender) and sender!=c and sender.source==f and sender.ev.mana_after<sender.ev.mana_before,"the opponent actually draws and pays for a Bolt")
			t.check(await until(HZ*2,func():return notes.has("shed")),"the rival's real blow consumes this sleeve")
			if near:
				if t.check(await until(HZ,func():return notes.has("lit")) and is_instance_valid(c) and c.charges.size()==1,"return lit on accepted contact"):
					var q: Dictionary = c.charges[0]
					t.check(hits.size()==1 and q.owner==f and q.node.fighter==f and q.node.get_meta(&"ord_fuse")==c and notes.tagged_sender==f.get_instance_id(),"the attacking wizard alone wears the seal")
					t.check(await until(HZ*4,func():return notes.has("released_contact")),"original fuse released the native reaction")
					t.check(notes.get("released_contact")=="alchemy+water" and notes.get("lit")==1 and notes.get("returned")==f.get_instance_id(),"one paid return to the original attacker")
			else:
				await Kit.steps(self,HZ)
				t.check(hits.is_empty() and not notes.has("lit") and not notes.has("pressure"),"a distant blow spends the sleeve without arming a bomb")
			t.check(own.is_empty() and not notes.has("caught_self"),"the sleeve cannot burn its wearer")
		await Kit.close(self,m)


func test_registered_native_draws_and_their_tell() -> void:
	brass_audit(ORDER)


func test_a_real_sealed_bead_is_frozen_then_flame_releases_one_native_contact() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"water")})
	await lane(m,6.16,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("lit")),"bead lit a real garment"):
			var q: Dictionary = c.charges[0]
			var before: float = q.fuse
			t.check(c.ticket.tickets[0].hint=="chaos" and c.hidden=="water" and notes.timer>=0.5 and notes.timer<=3.0,"sealed trace and bounded fuse")
			pairs_of(m).touch("time","bolt",c._where(q))
			await Kit.steps(self,HZ/3)
			t.check(notes.has("paused") and is_equal_approx(before,q.fuse) and hits.size()==1,"the timer stops without another wound")
			pairs_of(m).touch("fire","bolt",c._where(q))
			t.check(not notes.has("blast"),"the frozen fuse holds the ignition")
			if t.check(await until(HZ*2,func():return notes.has("released_contact")),"thaw fires exactly once"):
				t.check(notes.released_contact=="alchemy+water" and c.plays.size()==1 and c.plays[0].has_meta(&"rolled_arrival"),"one native clay contact without another launch")
				t.check(c.plays[0].budget+float(c._given[f.get_instance_id()])<=c.budget+0.001,"one impulse ceiling")
	await Kit.close(self,m)


func test_telekinesis_detaches_a_live_fuse_then_reverse_alchemy_disarms_at_its_new_location() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"air")})
	await lane(m,7.17,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("lit")),"worn fuse"):
			var q: Dictionary = c.charges[0]
			var a: Vector3 = c._where(q)
			pairs_of(m).touch("time","bolt",a)
			pairs_of(m).touch("telekinesis","bolt",a,0.0,a-Vector3.BACK)
			await Kit.steps(self,HZ/5)
			var b: Vector3 = c._where(q)
			t.check(a.distance_to(b)>0.32 and q.node==null and notes.has("shed_charge"),"the detached charge flew freely")
			pairs_of(m).alchemy_contact(b)
			await Kit.steps(self,HZ*3)
			t.check(notes.has("inert") and not notes.has("blast") and not notes.has("released_contact"),"no delayed reaction")
	await Kit.close(self,m)


func test_counter_reaches_the_flying_bead_and_denies_a_later_charge() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"fire")})
	await lane(m,9.11,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"one physical bead"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		pairs_of(m).alchemy_contact(p.pos)
		await Kit.steps(self,HZ*2)
		t.check(notes.has("deflected") and not notes.has("lit") and hits.is_empty(),"reversal does not put a second fuse on the floor")
	await Kit.close(self,m)


func test_self_exposure_and_ally_safety_are_distinct() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"air","nova")})
	await lane(m,2.25,5.0)
	var f := m.wizard(1).f
	for b: Fighter in [f,m.wizard(0).f]:
		b.set_meta(&"duel_players",4)
		b.set_meta(&"duel_side",0)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*3,func():return notes.has("caught_self")),"caster in the blast ring takes a real impact")
		t.check(hits.is_empty() and not notes.has("released_contact"),"an ally never inherits a contact")
	await Kit.close(self,m)


func test_a_burning_fuse_lets_go_when_the_wearer_is_now_an_ally() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"water")})
	await lane(m,6.16,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("lit")),"paid, attached and still ticking"):
			var q: Dictionary = c.charges.front()
			var part: VoxelPart = q.node
			t.check(is_instance_valid(part) and q.owner==f and part.get_meta(&"ord_fuse",null)==c and hits.size()==1,"a real coat fuse before the change")
			for player: Fighter in [m.wizard(0).f,f]:
				player.set_meta(&"duel_players",4)
				player.set_meta(&"duel_side",0)
			await Kit.steps(self,HZ*4)
			t.check(not part.has_meta(&"ord_fuse") and hits.size()==1,"the carrier kept only the hostile first impact")
			t.check(not notes.has("blast") and not notes.has("released_contact"),"no stale contact after the change")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
