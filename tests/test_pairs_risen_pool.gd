extends "res://tests/clutter_kit.gd"
const ID := "risen_pool"
const ORDER := "animation+blood"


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


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		foe.facing = PI*0.5
		foe.open_cut = true
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		foe.open_cut = false
		t.eq(offer.call(),"","save it without a visible wound")
		foe.open_cut = true
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","ground crossing")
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


const BloodShelf := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
const SupplyTest := preload("res://scripts/duel/pairs/risen_supply.gd")


func _pool_here(m: DuelMatch) -> Dictionary:
	var self_f := m.wizard(0).f
	var bank: Node = BloodShelf.ensure(pairs_of(m))
	var arm: VoxelPart = self_f.arm.L.fore
	arm.artery = 0.96
	t.check(await until(HZ,func():return not bank.pool_marks.is_empty()),"real blood loss left a ledger pool")
	Stitch.close(arm)
	await Kit.steps(self,HZ/4)
	return SupplyTest.nearest(pairs_of(m),self_f.torso.global_position)


func test_spilled_blood_beats_a_bench_before_a_real_paid_dart_opens_old_stitches() -> void:
	var m := await duel()
	await lane(m,5.98,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var pen: Caster = m.casters[0]
	var stock := _bench(m,foot_of(m.wizard(0).f)+Vector3.FORWARD*0.93)
	var mark := await _pool_here(m)
	var arm: VoxelPart = f.arm.L.fore
	arm.bleed = 1.82
	t.check(Stitch.close(arm) and not mark.is_empty(),"a fresh stitch and a separate supply")
	var debt := pen.pool.blood_debt_total
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and not mark.is_empty():
		var notes: Dictionary = c.told
		t.check(notes.get("pool",0)==1 and notes.lifted==mark.at and is_instance_valid(stock) and not stock.broken,"the nearest red mark won over real furniture")
		var bank: Node = BloodShelf.ensure(pairs_of(m))
		t.check(not bank.pool_marks.any(func(q):return is_same(q,mark.ord_red_pool)),"one real, unshared debit")
		if t.check(await until(HZ*2,func():return notes.has("reopened")),"a paid dart cracked the stitch"):
			t.check(arm.bleed>0.0 and arm.bleed<=Tuning.f("blades.wound_bleed_cap") and pen.pool.blood_debt_total==debt,"no Blood caster fee, one capped reopened cut")
			pairs_of(m).touch("life","bolt",arm.global_position)
			t.check(arm.bleed==0.0 and arm.artery==0.0,"a Life counter closes the wound")
	await Kit.close(self,m)


func test_all_open_cuts_bleed_harder_with_no_chairs_and_friendly_cuts_stay_closed() -> void:
	var m := await duel()
	await lane(m,5.41,5.0)
	var mine := m.wizard(0).f
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	await _no_chairs(m,mine.torso.global_position)
	await _pool_here(m)
	var a: VoxelPart = f.arm.L.fore
	var b: VoxelPart = f.arm.R.fore
	a.artery = 1.43
	b.artery = 1.16
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("torn",0)==2),"both pre-existing cuts and no entry wound multiplier"):
			t.check(a.bleed>0.0 and b.bleed>0.0 and mine.arm.L.fore.bleed==0.0,"both cuts ran faster, donor unaffected")
			t.check(a.artery+a.bleed<=Tuning.f("blades.wound_bleed_cap") and b.artery+b.bleed<=Tuning.f("blades.wound_bleed_cap"),"each wound bounded")
	await Kit.close(self,m)


func test_on_a_clean_floor_only_the_bench_strikes_an_old_scar() -> void:
	var m := await duel()
	await lane(m,6.09,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var p: VoxelPart = f.arm.L.fore
	p.bleed = 1.54
	Stitch.close(p)
	await Kit.steps(self,ceili(HZ*Tuning.f("combo.reopen_window_s"))+3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return hits.size()==1),"one blunt bench hit"):
			t.check(notes.has("lifted") and not notes.has("pool") and not notes.has("torn") and not notes.has("reopened") and p.bleed==0.0,"a stale scar and the new entry never feed the spell")
	await Kit.close(self,m)


func test_a_real_necromancy_intercept_steals_the_paid_red_dart() -> void:
	var m := await duel()
	await lane(m,8.49,5.0)
	var f := m.wizard(1).f
	await _pool_here(m)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return is_instance_valid(c) and not c.thrown.is_empty()),"red dart in flight"):
			pairs_of(m).touch("necromancy","bolt",c.thrown[0].pos)
			await Kit.steps(self,HZ)
			t.check(notes.has("seized") and hits.is_empty() and not notes.has("pressure"),"seized material cannot land a delayed hit")
	await Kit.close(self,m)


func test_only_the_living_implement_needs_a_slot_and_the_dart_can_use_visible_blood() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,7.04,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"the bot has both directions"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false,"open_cut":true}
		var offers := func() -> Array:
			var a := []
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair in [ORDER,"blood+animation"] and row.form=="bolt":
					a.append(row.pair)
			return a
		t.check(ORDER in offers.call() and "blood+animation" in offers.call(),"open cut and a visible bench")
		for i: int in Tuning.i("duel.max_summons"):
			var seat := Node.new()
			seat.set_meta(&"raised_by",m.wizard(1).f.get_instance_id())
			m.court.add_child(seat)
		t.check(ORDER in offers.call() and "blood+animation" not in offers.call(),"the dart needs no summon seat")
		await _no_chairs(m,me.pos)
		t.check(offers.call().is_empty(),"without an item or a pool both are absent")
		var table := pairs_of(m)
		var bank: Node = table.get_node_or_null("PairedBlood")
		if t.check(is_instance_valid(bank),"the T and drop book attached the ledger before the first cast"):
			var at := foot_of(m.wizard(1).f)+Vector3.BACK*1.61
			var donor := m.wizard(0).f.get_instance_id()
			bank._pool({"at":at+UP*0.41,"donor":donor,"v":0.51})
			var seen := SupplyTest.nearest(table,me.pos)
			if t.check(not seen.is_empty(),"a settled visible drop on a supported floor"):
				t.check(ORDER in offers.call() and "blood+animation" not in offers.call(),"a pool only replaces dart ammunition")
				foe.open_cut = false
				t.check(offers.call().is_empty(),"decline a dart without a wound")
				foe.open_cut = true
				t.check(is_same(SupplyTest.nearest(table,me.pos).get("ord_red_pool"),seen.ord_red_pool),"reading the opportunity never spends the pool")
				var cast := await cast_pair(m,BOOK["bloodstone"],"bolt",seen.at,0.23,1)
				if windy_paid(cast,"bloodstone","bolt"):
					var notes: Dictionary = cast.told
					if t.check(await until(HZ*2,func():return notes.has("bed")),"a real opposing bead crystallised the lane"):
						t.check(bank.sealed_spill(seen.at) and SupplyTest.nearest(table,me.pos).is_empty(),"the spent deposit cannot become a pool again")
						t.check(offers.call().is_empty(),"no stale offer from crystal grit")
	await Kit.close(self,m)


func test_an_animated_pool_uses_stored_loss_without_replacing_a_summon_on_raise() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.71,5.0)
	var f := m.wizard(1).f
	var existing := []
	for i: int in Tuning.i("duel.max_summons"):
		var post := preload("res://scripts/duel/pairs/prop_drive.gd").Post.new()
		post.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
		m.court.add_child(post)
		existing.append(post)
	var mark := await _pool_here(m)
	if t.check(not mark.is_empty(),"an actual prior loss to animate"):
		var bank: Node = BloodShelf.ensure(pairs_of(m))
		var hits := gravity_hits(m,f,ORDER)
		var pen: Caster = m.casters[0]
		var before: int = pen.events.size()
		var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f)+Vector3.LEFT*1.57)
		if windy_paid(c,ID,"raise") and t.check(pen.events.size()==before+1 and c.ev==pen.last_event and _story_receipt(c,ID,"raise"),"one paid Raise with every seat held"):
			var notes: Dictionary = c.told
			t.check(notes.has("post") and notes.get("pool",0)==1 and not is_instance_valid(c.post),"the single raised pool uses no new seat")
			t.check(not bank.pool_marks.any(func(q):return is_same(q,mark.ord_red_pool)),"one existing deposit was spent")
			t.check(await until(HZ*2,func():return not hits.is_empty()),"an actual dart reached the target")
			for post: Node in existing:
				t.check(is_instance_valid(post) and not post.is_queued_for_deletion() and post.has_meta(&"raised_by"),"previous summon still present")
			t.check(_slots(m,0)==existing.size(),"no seat consumed")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
