extends "res://tests/measure_kit.gd"
const ID := "behemoth"
const ORDER := "size+necromancy"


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



func _cold_stock(m: DuelMatch, at: Vector3) -> SolidPieces.Piece:
	var p := m.court.solid.spawn({"mat":"bone_chunk","school":"necromancy","cls":"bone","form":"bolt",
		"size_m":0.19,"mass_kg":0.45,"pos":at + UP * 0.11,"vel":Vector3.ZERO,"clash":false})
	p.state = SolidPieces.REST
	p.ground = true
	return p


func test_without_spare_bones_the_hit_does_not_invent_a_summon() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.51,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func(): return notes.has("pressure")), "the bare shot still has paid recoil"):
			t.check(notes.has("bare") and not notes.has("rose"), "the spear is not a new corpse")
	await Kit.close(self,m)



func test_physical_femur_grows_one_frame_size_and_life_counter_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.05,5.0)
	var f := m.wizard(1).f
	var bone := _cold_stock(m,foot_of(f) + Vector3.BACK * 1.42)
	var spare := _cold_stock(m,foot_of(f) - Vector3.BACK * 1.89)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size() == 1, "one physical femur"):
		var p: SolidPieces.Piece = c.thrown[0]
		var kg := p.mass_kg
		var radius := p.radius
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ / 6)
		t.check(p.in_flight() and p.mass_kg > kg and p.radius > radius, "actual sweep changes mass and radius")
		if t.check(await until(HZ,func(): return notes.has("rose")), "one skeleton spent the nearest bone"):
			t.check(c.frames.size() == 1 and bone.state == SolidPieces.GONE and spare.state == SolidPieces.REST, "one real stock and one summon")
			var w: Node3D = c.frames[0].w
			if t.check(await until(HZ,func(): return is_instance_valid(w) and w.growth >= 1.0), "assembled"):
				t.check(w.shape.size.y > 3.0 and w.hp > Tuning.f("necromancy.skeleton_J") and w.get_meta(&"raised_by") == m.wizard(0).f.get_instance_id(), "large collision and real health in the shared slot")
				pairs_of(m).touch("size","bolt",w.global_position + UP)
				t.check(notes.has("doll") and w.shape.size.y < 1.0 and not c.frames[0].heavy, "opposite size cancels the heavy step")
				pairs_of(m).touch("life","bolt",w.global_position + UP * 0.4)
				t.check(c.frames.is_empty() and w.is_queued_for_deletion(), "life removes the physical frame")
	await Kit.close(self,m)


func test_blocked_bone_contact_cannot_consume_real_stock() -> void:
	for id: String in ["behemoth","bone_porter"]:
		var m := await lab_match(BOOK[id])
		await lane(m,7.21,5.0)
		var f := m.wizard(1).f
		var bone := _cold_stock(m,foot_of(f) + Vector3.BACK * 1.12)
		var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
		if windy_paid(c,id,"bolt") and t.check(c.thrown.size() == 1,id + " real projectile"):
			var piece: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			var waiting: Dictionary = c._receipts.waiting
			var contact := {}
			m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary) -> void:
				if p == piece and hit.get("fighter") == f and waiting.size() == 1:
					contact["h"] = waiting.keys()[0]
					f.untouchable = true)
			m.court.hits.landed.connect(func(h: HitEvent, receiver: Fighter, _part: VoxelPart, result: Dictionary) -> void:
				if receiver == f and contact.get("h") == h:
					contact["blocked"] = result.is_empty() or result.get("blocked",false))
			t.check(await until(HZ,func(): return contact.get("blocked",false)),id + " real hit denied after the sweep")
			f.untouchable = false
			await Kit.steps(self,5)
			t.check(waiting.is_empty() and bone.state == SolidPieces.REST and not notes.has("pressure") and not notes.has("rose") and not notes.has("measured"),id + " no recoil, walker, stock loss or resize")
		await Kit.close(self,m)


func test_a_telegraphed_stamp_checks_the_landing_again() -> void:
	for leave in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,7.51,5.0)
		var f := m.wizard(1).f
		var at := foot_of(f)
		_cold_stock(m,at + Vector3.BACK * 0.79)
		var c := await cast_pair(m,BOOK[ID],"raise",at)
		if windy_paid(c,ID,"raise"):
			var notes: Dictionary = c.told
			var paid: Dictionary = c._given
			var cap: float = c.budget
			if t.check(await until(HZ * 2,func(): return notes.has("stamping")), "a real foot rises"):
				t.check(not notes.has("stomp"), "the cue precedes injury")
				if leave:
					f.teleport(at + Vector3.RIGHT * 4.31,true)
				await Kit.steps(self,HZ * 2 / 3)
				if leave:
					t.check(not notes.has("stomp") and not notes.has("toppled"), "escaped before impact")
				else:
					t.check(notes.get("stomp") == f.get_instance_id() and notes.has("toppled"), "one close foot and one control")
					await Kit.steps(self,HZ)
					t.check(float(paid.get(f.get_instance_id(),INF)) <= cap + 0.01 and c.flattened.size() == 1, "later swings share the budget and cannot chain knockdowns")
		await Kit.close(self,m)


func test_protected_stomp_leaves_one_topple_for_the_same_walker() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.51,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var at := foot_of(f)
	var bone := _cold_stock(m,at + Vector3.BACK * 0.79)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise") and t.check(RuneTrap.claim_control(f,0.05),"prior control starts immunity"):
		var expiry := float(RuneTrap._cc_until[id])
		var stomps := []
		var topples := []
		pairs_of(m).said.connect(func(cast: Node,event: String):
			if cast == c and event in ["stomp","toppled"] and cast.told[event] == id:
				if event == "stomp":
					stomps.append(RuneTrap.clock())
				else:
					topples.append(stomps.size()))
		if t.check(await until(HZ * 2,func(): return stomps.size() == 1),"first stomp landed"):
			var w: Node3D = c.frames[0].w
			t.check(bone.state == SolidPieces.GONE and c.frames.size() == 1,"one walker from real stock")
			t.check(stomps[0] < expiry and topples.is_empty() and f.state == "stand","protected victim stays upright")
			t.check(not c.flattened.has(id),"denied control leaves the topple available")
			f.teleport(at,true)
			if t.check(await until(HZ * 2,func(): return stomps.size() == 2),"second stomp landed"):
				t.check(stomps[1] >= expiry and c.frames[0].w == w,"same walker after immunity")
				t.check(topples == [2] and c.flattened.has(id),"second stomp earns the topple")
				# Leave reach until the successful claim's immunity has also elapsed.
				f.teleport(at + Vector3.RIGHT * 5.5,true)
				await Kit.steps(self,HZ * 2)
				f.teleport(w.global_position + Vector3.FORWARD * 0.85,true)
				if t.check(await until(HZ,func(): return stomps.size() == 3),"third stomp landed"):
					t.check(stomps[2] >= float(RuneTrap._cc_until[id]) and c.frames[0].w == w,"third contact outside immunity")
					print("Behemoth immunity ends ",expiry,", stomps ",stomps,", toppled on ",topples)
					t.eq(topples,[2],"only the second stomp topples")
	await Kit.close(self,m)


func test_rising_shin_needs_an_exposed_live_cell_and_clear_path() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.51,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	_cold_stock(m,at + Vector3.BACK * 0.79)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise") and t.check(await until(HZ*2,func(): return c.told.has("stamping")), "real walker winds up"):
		var w: Node3D = c.frames[0].w
		var p: VoxelPart = c.leg(f)
		var centre := p.global_position
		var low := Vector3(centre.x,w.global_position.y - p.vf * 0.15,centre.z)
		p.global_position = low
		var exposed: Vector3 = c._shin_point(w,p)
		t.check(not w.clear_to(low) and exposed.is_finite() and exposed.y > w.global_position.y, "floor hides centre but a real shin cell is above ground")
		if exposed.is_finite():
			t.check(not p.voxels_within(p.to_local(exposed),p.vf * 0.5,1).is_empty(), "contact belongs to the struck shin")
		p.global_position = low - UP * p.half_ext.length()
		t.check(not c._shin_point(w,p).is_finite(), "buried shin cannot be struck")
		p.global_position = centre
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.4,2.6,0.09)
		shape.shape = box
		wall.add_child(shape)
		m.court.add_child(wall)
		wall.global_position = w.global_position.lerp(low,0.5) + UP * 1.3
		wall.look_at(Vector3(low.x,wall.global_position.y,low.z),UP)
		await Kit.steps(self,2)
		centre = p.global_position
		p.global_position = low
		t.check(not c._shin_point(w,p).is_finite(), "solid cover still shields the exposed part")
		p.global_position = centre
		await Kit.steps(self,HZ * 2 / 3)
		t.check(not c.told.has("stomp") and not c.told.has("toppled"), "no damage or fall through cover")
	await Kit.close(self,m)
