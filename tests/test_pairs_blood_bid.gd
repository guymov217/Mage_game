extends "res://tests/vein_draw_kit.gd"
const ID := "blood_bid"
const ORDER := "chaos+blood"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await vein_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_actual_moving_target() -> void:
	var m := await duel({"seed":vein_seed(ORDER,"metal")})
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
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_only_available_native_cards_and_a_readable_hint() -> void:
	vein_audit(ORDER)


func test_counter_must_reach_the_physical_cast() -> void:
	await vein_stop(ID,ORDER)


func test_price_bands_depend_on_available_blood() -> void:
	var cfg: Dictionary = Tuning.value(Pairs.table()[ORDER].tuning)
	var all := Veins.pool(Pairs.table(),"bolt",true,true)
	var levels := {}
	for i in range(1,501):
		var small := Veins.draw(all,cfg,21,i,true,0,17.0)
		var medium := Veins.draw(all,cfg,21,i,true,0,46.0)
		var full := Veins.draw(all,cfg,21,i,true,0,98.0)
		if not t.check(small.level==1 and medium.level<=2 and small.base_cut<=medium.base_cut,"low reserves cannot buy the expensive schools"):
			return
		var band: Dictionary = Tuning.value("combo.chaos.blood_price")[int(full.level)-1]
		var base := float(Grammar.school(full.id).base_cost)
		if not t.check(base>=float(band.low) and base<=float(band.high) and band.cut==full.base_cut,"the paid band determines the native body"):
			return
		levels[full.level] = true
	t.eq(levels.size(),3,"all legal cuts can occur")


func test_a_paid_cut_has_one_accepted_body_and_life_can_close_it() -> void:
	var m := await lab_match(BOOK[ID],{"seed":vein_seed(ORDER,"metal")})
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		vein_paid(c,ORDER)
		var notes: Dictionary = c.told
		var low: VoxelPart = f.by_name.shinL
		low.bleed = 0.89
		t.check(not low.has_meta(&"ord_red_bid"),"no surge in advance of contact")
		if t.check(await until(HZ,func():return notes.has("bid_flush")),"paid metal body reaches exposed flesh"):
			t.check(low.has_meta(&"ord_red_bid") and low.get_meta(&"ord_red_bid")==c and hits.size()==1,"one contact and the right owner")
			var b := low.bleed
			t.check(low.bleed_step(0.0,0.016,0.7,0.0,0.0)>b,"an actual increase in settled flow")
			low.bleed = 0.0
			low.artery = 0.0
			await Kit.steps(self,2)
			t.check(not low.has_meta(&"ord_red_bid"),"closing the original wound releases the effect")
	await Kit.close(self,m)


func test_idle_imbue_reserves_mana_without_cutting_the_arm() -> void:
	var m := await lab_match(BOOK[ID],{"seed":vein_seed(ORDER,"metal","imbue")})
	await lane(m,6.1,5.0)
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		t.check(c.ev.open_cut==0.0 and c.ev.mana_after<c.ev.mana_before,"the reserve has not opened a price wound")
		await Kit.steps(self,HZ)
		t.check(not notes.has("paid_answer") and is_equal_approx(pen.pool.blood_debt_total,debt),"no attacker means no health charge")
	await Kit.close(self,m)


func test_a_visible_pool_can_win_the_bid_without_buying_or_replacing_a_summon() -> void:
	const Bench := preload("res://scripts/duel/pairs/prop_stock.gd")
	const Shelf := preload("res://scripts/duel/pairs/blood_ledger.gd")
	const Droplet := preload("res://scripts/duel/pairs/risen_supply.gd")
	var deck := Veins.pool(Pairs.table(),"bolt",true,true,false)
	var cfg: Dictionary = Tuning.value(Pairs.table()[ORDER].tuning)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	var found := -1
	for trial in range(1,40001):
		if Veins.draw(deck,cfg,serial,trial,true).get("id","")=="animation":
			found = trial
			break
	if not t.check(found>0,"a real seed draws Animation while all seats are in use"):
		return
	var m := await duel({"seed":found})
	await lane(m,5.72,5.0)
	var f := m.wizard(0).f
	var existing := []
	for i: int in Tuning.i("duel.max_summons"):
		var post := Node.new()
		post.set_meta(&"raised_by",f.get_instance_id())
		m.court.add_child(post)
		existing.append(post)
	for i in 120:
		var item := Bench.nearest(m.court,f.torso.global_position,false)
		if item.is_empty():
			break
		Bench.take(item)
	await Kit.steps(self,3)
	var host := pairs_of(m)
	var bank: Node = Shelf.ensure(host)
	var spell := SpellSpec.new()
	spell.subject = "chaos"
	spell.payload = "blood"
	spell.form = "bolt"
	var aim := m.wizard(1).f.torso.global_position
	var dry := Veins.deal(host,spell,f,aim,serial)
	t.check(not dry.is_empty() and not bool(dry.stock) and not dry.slots and dry.tickets[0].id!="animation","neither an empty site nor a full roster supplies an item")
	bank._pool({"at":foot_of(f)+Vector3.BACK*1.61+UP*0.41,"donor":m.wizard(1).f.get_instance_id(),"v":0.51})
	var drop := Droplet.nearest(host,f.torso.global_position)
	if t.check(not drop.is_empty(),"visible and supported blood in reach"):
		var wet := Veins.deal(host,spell,f,aim,serial)
		t.check(bool(wet.stock) and not wet.slots and wet.tickets[0].id=="animation","this order can pay for an existing pool")
		t.check(is_same(Droplet.nearest(host,f.torso.global_position).get("ord_red_pool"),drop.ord_red_pool),"quoting never takes the mark")
		var c := await cast_pair(m,BOOK[ID],"bolt",aim,0.23,1)
		if windy_paid(c,ID,"bolt") and t.check(c.settled=="animation+blood" and is_instance_valid(c.actor),"the paid roll dispatched the chosen body"):
			t.check(c.actor.told.get("pool",0)==1 and not bank.pool_marks.any(func(q):return is_same(q,drop.ord_red_pool)),"one native dart consumes only its own supply")
			for post: Node in existing:
				t.check(is_instance_valid(post) and not post.is_queued_for_deletion() and post.has_meta(&"raised_by"),"a dart never takes a follower seat")
	await Kit.close(self,m)


func test_the_first_actual_return_collects_one_reserved_price() -> void:
	var m := await lab_match(BOOK[ID],{"seed":vein_seed(ORDER,"metal","imbue")})
	await lane(m,1.61,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var pen: Caster = m.casters[0]
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(_story_receipt(c,ID,"imbue"),"mana now and one exact reserved slice"):
		var notes: Dictionary = c.told
		var due := float(Grammar.extras(c.spec).bid_due)
		var start := pen.pool.blood_debt_total
		var event: CastEvent = c.ev
		for i in 2:
			var h := HitEvent.new()
			h.caster_id = f.slot
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3.LEFT*9.0
			h.mass_kg = 1.0
			HitQueue.current.push(h,me,me.torso,9.0,me.torso.global_position+Vector3.RIGHT*0.1,77+i,Vector3.LEFT)
		m.court.hits.drain()
		if t.check(await until(HZ,func():return notes.has("paid_answer")),"the stored bid answered a real attacker"):
			await Kit.steps(self,8)
			t.check(notes.paid_answer==f.get_instance_id() and is_equal_approx(event.blood_debt,due),"the true attacker earns just one reply")
			t.check(is_equal_approx(pen.pool.blood_debt_total-start,due) and is_equal_approx(event.wound_bleed,due*Tuning.f("blood.debt_bleed_per_mana")),"two incoming blows charge only one actual cut")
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
