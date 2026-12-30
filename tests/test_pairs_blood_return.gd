extends "res://tests/root_floor_kit.gd"
const ID := "blood_return"
const ORDER := "blood+space"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _spill(m: DuelMatch,f: Fighter,p: Vector3) -> void:
	# Move the standing targets along with the rig, so the normal stance
	# controller cannot walk the donor off the tile before the first drip.
	_arc_stance(f,p)
	await Kit.steps(self,11)
	var before := f.blood
	f.torso.bleed = 0.74
	await Kit.steps(self,HZ/3)
	f.torso.bleed = 0.0
	await Kit.steps(self,HZ/5)
	t.check(f.blood<before,"old mark is paid by a real bleeding body")


func _passage(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var source := m.wizard(0).f
	var foot := foot_of(f)
	var earlier := foot+Vector3.LEFT*3.16
	f.set_armor_pieces([])
	var pen: Caster = m.casters[0]
	if case_ in ["old","shared"]:
		var home_spot := foot_of(source)
		await _spill(m,source,earlier if case_=="shared" else home_spot)
		if case_=="shared":
			_arc_stance(source,home_spot)
		await _spill(m,f,earlier)
		await _spill(m,f,foot+Vector3.LEFT*1.71)
		_arc_stance(f,foot)
		await Kit.steps(self,12)
	elif case_=="other":
		await _spill(m,source,foot_of(source))
	var crossing := {}
	pairs_of(m).said.connect(func(owner: Node,tag: String):
		if tag=="passed" and owner.source==source and owner.told[tag]==f:
			crossing.actor=owner.get_instance_id()
			crossing.at=f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var debt := pen.pool.blood_debt_total
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var ex := Grammar.extras(c.spec)
		var price := 1.0
		for x: float in ex.cost_parts.values():
			price *= float(x)
		var health := price*12.0/18.0*Tuning.f("blood.debt_rate")
		t.check(ex.get("return_price",false) and is_equal_approx(c.ev.blood_debt,health) and is_equal_approx(c.spec.mana_cost,price*6.0/18.0),"one adjusted price in the correct shares")
		t.check(is_equal_approx(pen.pool.blood_debt_total-debt,health),"charge the arm only once")
		var notes: Dictionary = c.told
		if case_=="shared":
			var donors := {}
			for mark: Dictionary in c.ledger.pool_marks:
				if (mark.at-earlier).slide(UP).length()<0.27 and float(mark.v)>0.0 and float(mark.end)>float(c.ledger.age):
					donors[mark.donor] = true
			t.check(donors.has(f.get_instance_id()) and donors.has(source.get_instance_id()),"coincident marks retain separate owners")
		var reason := "returning" if case_ in ["old","shared"] else "local_drop"
		if t.check(await until(HZ*2,func():return notes.has(reason)),"real tissue loss precedes the doorway"):
			var to: Vector3 = notes[reason]
			t.check((to-(earlier if case_ in ["old","shared"] else foot)).slide(Vector3.UP).length()<0.45,"only the victim's oldest reachable spill qualifies")
			t.check(hits.size()==1 and hits[0].h.kind=="cut" and hits[0].h.wet>0.0,"one wet dart before the drop")
			if case_=="cancel":
				c.arcane(to+Vector3.UP*Tuning.f("space.drop_height_m"),0.37)
			elif case_=="step":
				f.teleport(foot+Vector3.LEFT*1.87,true)
			if case_ in ["cancel","step"]:
				await Kit.steps(self,HZ)
				t.check(not notes.has("passed") and hits.size()==1 and notes.has("collapse" if case_=="cancel" else "escaped"),"avoid the fall but keep the original wound")
			else:
				if t.check(await until(HZ,func():return notes.has("returned_to")),"crossed the announced threshold"):
					# An unmarked drop crosses vertically at the victim's current
					# foot after recoil. The first warning stays at the old foot.
					var exit_at: Vector3 = notes.returned_to
					var rig: Vector3 = crossing.get("at",Vector3.INF)
					var routed := case_ in ["old","shared"]
					var dx := (exit_at-to).slide(UP).length()
					t.check(dx<0.01 if routed else dx<=float(c.cfg.mouth_m),"marked exit fixed or local drop inside the warned mouth")
					t.check(crossing.get("actor")==c.get_instance_id() and rig.is_finite() and (rig-exit_at).slide(UP).length()<0.41 and rig.y-exit_at.y>2.05,"the real rig moved")
					t.check(await until(HZ*2,func():return notes.has("landing") and hits.size()==2),"one landing from a real fall")
					t.check(hits[1].h.school=="space" and hits[1].h.velocity.y<0.0,"downward landing uses no blood multiplier")
			t.check(not f.has_meta(&"floor_door_cast"),"the door no longer owns the target")
	await Kit.close(self,m)


func test_earliest_personal_spill_wins() -> void:
	await _passage("old")


func test_another_donors_spill_never_claims_the_victim() -> void:
	await _passage("other")


func test_without_a_pool_drop_in_place() -> void:
	await _passage("local")


func test_arcane_collapses_the_return() -> void:
	await _passage("cancel")


func test_flee_the_opening() -> void:
	await _passage("step")


func test_held_beam_pays_the_same_split() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var pen: Caster = m.casters[0]
	var c := await cast_pair(m,BOOK[ID],"beam",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var ex := Grammar.extras(c.spec)
		var debt := pen.pool.blood_debt_total
		var mana := pen.pool.mana
		var ratio := float(ex.beam_blood_per_s)/maxf(0.00001,float(ex.beam_mana_per_s))
		await Kit.steps(self,17)
		t.check(pen.pool.mana<mana and pen.pool.blood_debt_total>debt,"held ray consumes both shares")
		t.check(absf(pen.pool.blood_debt_total-debt-(mana-pen.pool.mana)*ratio)<0.008,"periodic shares retain the quote")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_two_donors_on_one_tile_keep_independent_routing_rights() -> void:
	await _passage("shared")


func test_the_bot_protects_its_arm_on_split_blood_orders_only() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"bot book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offers := func() -> Array:
			var found := []
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair in [ORDER,"space+blood"] and row.form=="bolt":
					found.append(row.pair)
			return found
		t.check(offers.call().size()==2,"both gates are available to a healthy caster")
		var f := m.wizard(1).f
		var full := f.blood
		f.blood = float(Tuning.value("pairs.blood_bot").reserve)-1.0
		t.eq(offers.call(),["space+blood"],"an injured caster can still use a mana gate")
		f.blood = full
		for row: Dictionary in Pairs.table()[ORDER].bot:
			t.check("healthy_arm" in row["when"],"all paid health choices require an intact arm")
	await Kit.close(self,m)
