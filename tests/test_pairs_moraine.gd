extends "res://tests/aperture_kit.gd"
const ID := "moraine"
const ORDER := "size+earth"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "wall", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_a_paid_stone_rolls_collects_and_remains_shared_cover() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.9,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func(): return notes.has("rolling")),"spent body starts a real roll"):
			var q: Dictionary = c.rolling[0]
			var p: Breakable.Piece = q.p
			var kg := p.mass
			var r := float(q.r)
			var stone := hour_stone(m,q.base+q.d*0.99+Vector3.UP*0.097)
			var separate := hour_stone(m,q.base+q.d.cross(Vector3.UP)*1.56+Vector3.UP*0.097)
			var held := hour_stone(m,q.base+q.d*0.94+q.d.cross(Vector3.UP)*0.67+Vector3.UP*0.097)
			held.set_meta(&"hour_debris",self)
			if t.check(await until(HZ,func():return notes.has("gathered")),"a reachable shard enters the moving core"):
				t.check(p.mass>kg and float(q.r)>r and float(q.r)<=Tuning.f("size.max_scale")*float(c.cfg.core_m),"both mass and collision grow")
				t.check(is_equal_approx(p.mass,kg+0.77),"one real donation")
				t.check(await until(2*HZ,func():return notes.has("resting")),"finite rolling pass")
				t.check(not is_instance_valid(stone) and is_instance_valid(separate) and is_instance_valid(held),"only the loose grain was spent")
				t.check(p in Breakable.pieces and p.freeze and p.is_in_group(&"ammo") and p.collision_layer==Breakable.LAYER_RUBBLE,"shared physical cover")
				t.check(float(notes.travelled)>0.11 and hits.size()==1,"a single paid hit then a clearing pass")
	await Kit.close(self,m)


func test_reverse_flight_gust_and_ground_disassembly() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.87,5.0)
	var f := m.wizard(1).f
	var c := await small_cast(m,ID,f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.reverse and c.thrown.size()==1,"drawn reverse pellet"):
		var p: SolidPieces.Piece = c.thrown[0]
		var r := p.radius
		var mass := p.mass_kg
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ/7)
		t.check(p.in_flight() and p.radius<r and p.mass_kg<mass,"flight mass and radius shrink")
		if t.check(await until(HZ,func():return notes.has("rolling")),"small roll"):
			var q: Dictionary = c.rolling[0]
			var body: Breakable.Piece = q.p
			var v: Vector3 = q.d
			pairs_of(m).touch("air","bolt",body.global_position)
			t.check(notes.has("veered") and q.d.angle_to(v)>0.89,"air changes the clearing lane")
			pairs_of(m).touch("size","bolt",body.global_position)
			await Kit.steps(self,2)
			t.check(not is_instance_valid(body) and notes.has("gravel"),"the active boulder gave way")
	await Kit.close(self,m)


func test_cover_growth_waits_for_headroom() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.0,5.0)
	var c := await cast_pair(m,BOOK[ID],"raise",Vector3(0,0,5.0))
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("placed")),"a real upright core"):
			var q: Dictionary = c.rolling[0]
			var r := float(q.r)
			var cap := hour_stone(m,q.base+Vector3.UP*(4.0*r+0.114))
			var loose := hour_stone(m,q.base+Vector3.UP*0.12+Vector3.RIGHT*0.94)
			await Kit.steps(self,HZ/5)
			t.check(notes.has("tight") and is_instance_valid(loose) and is_equal_approx(float(q.r),r),"occupied expansion consumes nothing")
			cap.queue_free()
			t.check(await until(HZ/2,func():return notes.has("gathered")),"resume after clearance")
	await Kit.close(self,m)


func test_coat_needs_real_material_for_an_extra_plate() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.5,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		var a := foot_of(m.wizard(0).f)
		var fuel := hour_stone(m,a+Vector3.UP*0.12+Vector3.BACK*0.44)
		t.check(await until(HZ/2,func(): return notes.has("acquired")),"picked up a nearby piece")
		await Kit.steps(self,3)
		t.check(not is_instance_valid(fuel) and c.plates==1,"one extra guard from one real piece")
	await Kit.close(self,m)


func test_the_raised_core_falls_when_its_actual_support_disappears() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 9.0, 5.0)
	var slab := StaticBody3D.new()
	slab.collision_layer = VoxelPart.LAYER_WORLD
	slab.collision_mask = 0
	var pad := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.3, 0.31, 3.3)
	pad.shape = box
	slab.add_child(pad)
	m.court.add_child(slab)
	slab.global_position = Vector3(0.0, 0.57, 5.0)
	await Kit.steps(self, 3)
	var c := await cast_pair(m, BOOK[ID], "raise", slab.global_position + Vector3.UP * 0.155)
	if windy_paid(c, ID, "raise"):
		var marks: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return marks.has("placed")), "a paid upright core"):
			var p: Breakable.Piece = marks.placed
			var before := p.global_position.y
			t.check(p.freeze and p.has_meta(&"ord_loose_measure") and c.rolling[0].base.y > 0.7, "the slab really supports the active piece")
			slab.queue_free()
			if t.check(await until(HZ / 3, func(): return is_instance_valid(p) and not p.freeze), "release the falling mass"):
				t.check(not p.has_meta(&"ord_loose_measure") and Breakable.pieces.count(p) == 1 and p.is_in_group(&"ammo"), "one unlocked rubble body")
				t.check(await until(HZ / 2, func(): return is_instance_valid(p) and p.global_position.y < before - 0.26), "gravity actually moved the core")
	await Kit.close(self, m)


func test_an_allied_summons_pebble_cannot_spend_a_rubble_plate() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d),d.caster,a,ID,"imbue")
	var c := await coat_in_room(d,a,BOOK[ID])
	if not t.check(not w.is_empty() and _story_receipt(c,ID,"imbue") and c.trial_id == w.trial and int(w.trial) > 0,"a paid Moraine mantle") or not _paid_sweep(w,d.caster,c,ID):
		await shut(d)
		return
	var me := d.wizard.f
	var grain := Breakable.Piece.new()
	grain.collision_layer = Breakable.LAYER_RUBBLE
	grain.mass = 0.77
	grain.freeze = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.12
	shape.shape = box
	grain.add_child(shape)
	grain.set_meta(&"kind","stone")
	d.yard.add_child(grain)
	grain.global_position = foot_of(me) + UP*0.12 + Vector3.BACK*0.44
	grain.add_to_group(&"ammo")
	Debris.count(grain)
	# Consumption frees the piece. Do not capture that object in a polling lambda.
	var consumed := false
	for tick in range(HZ/2+1):
		if not is_instance_valid(grain) and is_instance_valid(c) and c.plates == 1:
			consumed = true
			break
		if tick < HZ/2:
			await Kit.steps(self,1)
	if t.check(consumed,"one real piece was consumed for one plate"):
		# A single probe of the solid sweep. Only allegiance changes between checks.
		var centre := me.torso.global_position
		var pebble := d.yard.solid.spawn({"mat":"stone_pebble","school":"earth","form":"bolt","cls":"stone","kind":"blunt",
			"mass_kg":1.4,"size_m":0.14,"g":0.0,"pos":centre+Vector3.BACK*1.29,"vel":Vector3.FORWARD*8.0,"caster":a})
		var motion := pebble.vel*0.2
		var first: Dictionary = c.cross_piece(pebble,motion)
		if t.check(not first.is_empty(),"the incoming hostile sweep crosses the plate"):
			a.memory["summoner"] = me.slot
			t.check(c.cross_piece(pebble,motion).is_empty() and not c.intercept(pebble,first) and c.plates == 1
				and pebble.state == SolidPieces.FLY and pebble.contacts == 0,"neither a fresh nor a stale sweep spends a plate on an ally")
			a.memory.erase("summoner")
			t.check(d.yard.solid._intercept(pebble,motion) and c.plates == 0 and pebble.contacts == 1
				and pebble.outcome == "shatter" and c.told.get("plated") == pebble.id,"the same enemy pebble now shatters on the one plate")
	await shut(d)
