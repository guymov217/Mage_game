extends "res://tests/root_floor_kit.gd"
const ID := "wound_spark"
const ORDER := "blood+lightning"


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


func _price(c: Node,pen: Caster,before: float) -> void:
	var ex := Grammar.extras(c.spec)
	var price := 1.0
	for factor: float in ex.cost_parts.values():
		price *= float(factor)
	var health := price*12.0/13.0*Tuning.f("blood.debt_rate")
	t.check(ex.get("vein_spark_price",false) and is_equal_approx(c.ev.blood_debt,health),"one adjusted health share")
	t.check(is_equal_approx(c.spec.mana_cost,price/13.0),"only the higher school premium is mana")
	t.check(is_equal_approx(pen.pool.blood_debt_total-before,health),"no second health bill")


func _circuit(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	f.set_armor_pieces([])
	var pen: Caster = m.casters[0]
	var cost := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		_price(c,pen,cost)
		var notes: Dictionary = c.told
		var cuts: Array = [f.by_name.shinR,f.by_name.forearmL]
		if case_=="cap":
			cuts += [f.by_name.shinL,f.by_name.forearmR,f.head,f.torso]
		if case_!="dry":
			for p: VoxelPart in cuts:
				p.bleed = 2.17
		if case_=="heal":
			for p: VoxelPart in cuts:
				p.bleed = 0.0
		elif case_=="earth" and t.check(not c.thrown.is_empty(),"a flying wet carrier"):
			var p: SolidPieces.Piece = c.thrown.front()
			c.felt("earth",p.pos,0.46,1.0,c.ev.tip)
		elif case_=="life":
			var fore: VoxelPart = c.casting_arm()
			if t.check(is_instance_valid(fore),"a real caster wound"):
				c.felt("life",fore.global_position,0.52,1.0,c.ev.tip)
		if case_=="life":
			await Kit.steps(self,HZ)
			t.check(notes.has("sealed") and hits.is_empty(),"seal the casting arm before contact")
		elif case_=="earth":
			await Kit.steps(self,HZ)
			t.check(notes.has("grounded") and hits.size()==1 and not notes.has("gain"),"earth stops only the payload")
		elif t.check(await until(HZ,func():return notes.has("gain")),"actual tissue accepted the dart"):
			var count := 0 if case_ in ["dry","heal"] else cuts.size()
			var expected := minf(Tuning.f("combo.blood_lightning.cap"),1.0+count*Tuning.f("combo.blood_lightning.per_wound"))
			t.check(int(notes.cuts)==count and is_equal_approx(float(notes.gain),expected),"only prior open cuts contribute")
			t.check(is_equal_approx(float(notes.get("limp",0.0)),float(c.cfg.limp_s)*expected),"one scaled control")
			t.check(notes.has("energised") and float(notes.charge)<=float(c.cfg.max_charge),"bounded real electrical charge")
			t.check(float(Matter.current.read(me.torso).charge)<0.01 and hits.size()==1,"no jump and no extra blow")
	await Kit.close(self,m)


func test_a_clean_body_takes_the_base_jolt() -> void:
	await _circuit("dry")


func test_two_open_wounds_lift_the_same_charge() -> void:
	await _circuit("cuts")


func test_many_open_wounds_have_a_ceiling() -> void:
	await _circuit("cap")


func test_sealing_cuts_before_entry_stops_the_bonus() -> void:
	await _circuit("heal")


func test_earth_grounds_the_current() -> void:
	await _circuit("earth")


func test_life_closes_the_casting_arm() -> void:
	await _circuit("life")


func test_story_draws_require_both_price_shares_and_the_casting_wound() -> void:
	for tag: String in ["wound_spark","thorn_crown","wound_briar"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var c := await cast_at(d,a,BOOK[tag],"bolt")
		if t.check(_story_receipt(c,tag,"bolt"),tag+" real paid story cast"):
			var original: CastEvent = c.ev
			var probe := CastEvent.new()
			probe.mana_before = original.mana_before
			probe.mana_after = original.mana_after
			probe.blood_debt = original.blood_debt
			probe.wound_bleed = original.wound_bleed
			t.check(probe.mana_after<probe.mana_before and probe.blood_debt>0.0 and _split_receipt(c.spec,probe),tag+" both exact shares")
			probe.mana_after = probe.mana_before
			t.check(not _split_receipt(c.spec,probe),tag+" missing premium rejected")
			probe.mana_after = original.mana_after
			probe.blood_debt *= 2.0
			t.check(not _split_receipt(c.spec,probe),tag+" doubled health cost rejected")
			probe.blood_debt = original.blood_debt
			probe.wound_bleed = 0.0
			t.check(not _split_receipt(c.spec,probe) and _story_receipt(c,tag,"bolt"),tag+" the actual wound is required and untouched")
		await shut(d)


func _rune_allies(tag: String) -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[tag],"rune",foot)
	if windy_paid(c,tag,"rune") and t.check(not c.trap.is_empty(),tag+" planted a real rune"):
		var notes: Dictionary = c.told
		for body: Fighter in [f,me]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		await Kit.steps(self,HZ/3)
		var waiting: bool = is_instance_valid(c) and not c.trap.is_empty()
		if t.check(waiting and not notes.has("sprung") and c.struck.is_empty(),tag+" waits with no friendly receipt"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),tag+" teammate actually inside")
			for body: Fighter in [f,me]:
				body.remove_meta(&"duel_side")
				body.remove_meta(&"duel_players")
			t.check(await until(HZ,func():return notes.get("sprung")==f),tag+" same paid rune elects a hostile entrant")
			t.check(await until(HZ,func():return notes.has("pressure")),tag+" actual hostile contact")
	await Kit.close(self,m)


func _familiar_allies(tag: String,gate: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[tag],"bolt")
	if windy_paid(c,tag,"bolt"):
		var me: Fighter = c.source
		var slots := a.memory.duplicate()
		var can_target := func() -> bool: return bool(c.call(gate,a))
		me.set_meta(&"duel_side",0)
		me.set_meta(&"duel_players",4)
		var ally := 1 if me.slot==0 else 0
		t.check(SpellHits.teammate(ally,me),tag+" team referee")
		a.memory["summoner"] = ally
		t.check(not can_target.call(),tag+" allied summon")
		a.memory["summoner"] = me.slot
		t.check(not can_target.call(),tag+" own summon")
		a.memory["summoner"] = 3
		t.check(can_target.call(),tag+" hostile summon")
		me.remove_meta(&"duel_side")
		me.remove_meta(&"duel_players")
		if slots.has("summoner"):
			a.memory["summoner"] = slots.summoner
		else:
			a.memory.erase("summoner")
	await shut(d)


func test_wound_spark_spares_a_teammate_and_checks_the_real_summoner() -> void:
	await _rune_allies("wound_spark")
	await _familiar_allies("wound_spark","eligible")


func test_crimson_chain_spares_a_teammate_and_checks_the_real_summoner() -> void:
	await _rune_allies("crimson_chain")
	await _familiar_allies("crimson_chain","eligible")


func test_thorn_crown_spares_a_teammate_and_checks_the_real_summoner() -> void:
	await _rune_allies("thorn_crown")
	await _familiar_allies("thorn_crown","eligible")


func test_blood_thread_spares_a_teammate_and_checks_the_real_summoner() -> void:
	await _rune_allies("blood_thread")
	await _familiar_allies("blood_thread","eligible")


func test_wound_briar_spares_a_teammate_and_checks_the_real_summoner() -> void:
	await _rune_allies("wound_briar")
	await _familiar_allies("wound_briar","eligible")


func test_red_hedge_spares_a_teammate_and_checks_the_real_summoner() -> void:
	await _rune_allies("red_hedge")
	await _familiar_allies("red_hedge","valid")
