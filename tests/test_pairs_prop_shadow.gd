extends "res://tests/dark_floor_kit.gd"
const ID := "prop_shadow"
const ORDER := "animation+shadow"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("risen",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)


func test_sliding_shadow_spends_real_stock_only_when_it_rises() -> void:
	for reply: String in ["light","necromancy","rise"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,7.1,5.0)
		dim_hall(m.court)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(not c.prop.is_empty() and not c.tracks.is_empty(),"a real reserved piece and its projection"):
			var stock: Node3D = c.prop.body
			var notes: Dictionary = c.told
			t.check(stock.has_meta(&"ord_woken_prop") and not notes.has("crumbled") and float(notes.weight)>0.0,"the object has not been spent in flight")
			if reply=="rise":
				t.check(await until(HZ,func():return notes.has("risen")),"standing target meets the projection")
				t.check(notes.has("crumbled") and notes.get("risen")==f.get_instance_id(),"one prop consumed on its own contact")
			else:
				var point: Vector3 = c.prop.at if reply=="necromancy" else c.tracks.front().at+UP*0.074
				pairs_of(m).touch(reply,"bolt",point)
				await Kit.steps(self,HZ)
				t.check(not notes.has("pressure") and notes.has("seized" if reply=="necromancy" else "lit"),"both counters prevent the impact")
				t.check(is_instance_valid(stock) and not stock.has_meta(&"ord_woken_prop"),"the original stays unspent and available")
		await Kit.close(self,m)


func test_flat_charge_ignores_an_actual_wall_over_the_floor() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.0,5.0)
	dim_hall(m.court)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var mid := me.torso.global_position.lerp(f.torso.global_position,0.48)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.23,2.7,2.2)
	var b := Breakable.make(m.court,"","stone",mid,0.0,shape,Vector3.ZERO,[],{},false,60.0)
	b.has_chunk_model = false
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(not c.sees(me.torso.global_position,f.torso.global_position),"direct lane obstructed")
		t.check(await until(HZ,func():return marks.has("risen")) and not b.broken,"the floor shadow rises beyond intact cover")
	await Kit.close(self,m)


func test_no_prop_no_impact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.51,5.0)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	for i in 120:
		var q := stock.nearest(m.court,m.wizard(0).f.torso.global_position,false)
		if q.is_empty():
			break
		stock.take(q)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("no_prop") and c.tracks.is_empty() and c.struck.is_empty(),"no stock means no charge")
	await Kit.close(self,m)


func test_necromancy_can_take_the_projection_while_the_tablecloth_is_reserved() -> void:
	const Measure := preload("res://scripts/duel/pairs/loose_measure.gd")
	const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	const Cloth := preload("res://scripts/duel/pairs/cloth_stock.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m, 9.1, 5.0)
	dim_hall(m.court)
	var caster := m.wizard(0).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.73, 0.78, 0.41)
	var seat := Breakable.make(m.court, "tablecloth", "wood", foot_of(caster) + Vector3.BACK * 1.31, 0.0, shape, UP * 0.39, [], {}, false)
	seat.has_chunk_model = false
	await Kit.steps(self, 3)
	t.check(Measure.available(caster.torso, seat), "the free tablecloth can be resized")
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.prop.get("body") == seat and seat.has_meta(&"ord_woken_prop"), "the drawn hand reserved this tablecloth"):
		var notes: Dictionary = c.told
		t.check(not Cloth.stock(c, caster.torso.global_position).any(func(q): return q.owner == seat), "the cloth cannot be spent a second time")
		t.check(not Measure.available(caster.torso, seat) and not Stock.take({"body":seat}), "both resize and pickup must wait")
		if t.check(await until(HZ, func(): return is_instance_valid(c) and not c.tracks.is_empty() and (c.tracks[0].at as Vector3).distance_to(c.prop.at) > float(Tuning.value("lab.pairs").touch_m) + 1.1), "the projection has left its source"):
			var at: Vector3 = c.tracks[0].at + UP * 0.12
			pairs_of(m).touch("necromancy", "bolt", at)
			t.check(notes.has("seized") and not seat.has_meta(&"ord_woken_prop") and Measure.available(caster.torso, seat), "a counter at the moving shadow releases the tablecloth")
			t.check(Cloth.stock(c, caster.torso.global_position).any(func(q): return q.owner == seat), "the separate sheet search can recover the released material")
			await Kit.steps(self, HZ)
			t.check(hits.is_empty() and not notes.has("crumbled") and not seat.broken, "no delayed rise or lost object")
	await Kit.close(self, m)
