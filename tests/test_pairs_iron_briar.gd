extends "res://tests/dark_floor_kit.gd"
const ID := "iron_briar"
const ORDER := "nature+metal"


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


func test_a_greave_really_leaves_the_wearer_and_lures_lightning() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("laced")),"fingers under a surviving plate"):
			var gear: Dictionary = c.straps[0].gear
			t.check(gear.ad.alive>0 and gear.ad.has("forge_owner") and not notes.has("stripped"),"a real warning before the strip")
			if t.check(await until(HZ*2,func():return notes.has("conducting")),"the stolen metal travelled to the knot"):
				var wire := preload("res://scripts/duel/pairs/arc_path.gd")
				var points: Array = c.iron_knots()
				var options := wire.conductors(c,c.ev.tip)
				t.check(gear.ad.alive==0 and not gear.ad.has("forge_owner"),"no duplicate cells remain on the original wearer")
				t.check(not points.is_empty() and options.any(func(pt):return pt.kind=="metal" and pt.at in points),"the same physical plate enters Lightning's route")
				t.check(RuneTrap.claim_control(f,0.18),"the strip never spent a grip")
	await Kit.close(self,m)


func test_a_counter_during_the_lacing_window_preserves_gear() -> void:
	for school: String in ["blades","fire","lightning"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.23,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["greaves"])
		var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
		if windy_paid(c,ID,"rune"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ*2,func():return notes.has("laced")),"real lacing before "+school):
				var q: Dictionary = c.straps[0]
				pairs_of(m).touch(school,"cut" if school=="blades" else "burn",q.at)
				await Kit.steps(self,HZ)
				t.check(q.gear.ad.alive>0 and not q.gear.ad.has("forge_owner"),school+" released the surviving piece")
		await Kit.close(self,m)


func test_real_bare_shins_take_the_thorn_without_free_plates() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("thorn") and hits.size()==1),"an actual shin strike")
		t.check(not notes.has("laced") and not notes.has("stripped") and c.iron_knots().is_empty(),"no imaginary metal in cloth")
	await Kit.close(self,m)


func test_replacement_armour_cannot_become_the_marked_plate() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("laced")),"paid target has laced greaves"):
			var q: Dictionary = c.straps[0]
			f.set_armor_pieces([])
			f.set_armor_pieces(["greaves"])
			await Kit.steps(self,HZ)
			t.check(not notes.has("stripped") and not q.gear.ad.has("forge_owner"),"replaced gear cancels the lease")
	await Kit.close(self,m)


func test_new_greaves_in_the_same_tick_do_not_inherit_a_knot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*3,func():return notes.has("conducting")) and not c.iron_knots().is_empty(),"the actual plate reached its knot"):
			var old: Array = c.iron_knots()
			f.set_armor_pieces([])
			f.set_armor_pieces(["greaves"])
			t.check(c.iron_knots().is_empty(),"no stale conductor between equipment change and movement")
			var wire := preload("res://scripts/duel/pairs/arc_path.gd")
			var opts := wire.conductors(c,c.ev.tip)
			t.check(not opts.any(func(pt):return pt.kind=="metal" and pt.at in old),"a simultaneous bolt cannot route to the disowned plate")
	await Kit.close(self,m)


func _iron_chip(m: DuelMatch,at: Vector3) -> Breakable.Piece:
	var b := Breakable.Piece.new()
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD
	b.mass = 0.64
	b.gravity_scale = 0.0
	var block := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE*0.136
	block.shape = shape
	b.add_child(block)
	b.set_meta(&"kind","iron")
	m.court.add_child(b)
	b.global_position = at
	b.add_to_group(&"ammo")
	Debris.count(b)
	return b


func test_the_knot_sees_the_iron_scrap_but_never_through_cover() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.89,5.0)
	var a := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.48)
	var c := await cast_pair(m,BOOK[ID],"raise",a)
	if windy_paid(c,ID,"raise") and t.check(not c.roots.is_empty(),"the paid root has a gathering point"):
		var point: Vector3 = c.roots[0].at+UP*0.47
		var exposed := _iron_chip(m,point+Vector3.BACK*1.18)
		var shielded := _iron_chip(m,point+Vector3.FORWARD*1.18)
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var face := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.46,0.46,0.092)
		face.shape = box
		wall.add_child(face)
		m.court.add_child(wall)
		wall.global_position = point+Vector3.FORWARD*0.57
		if t.check(await until(HZ/2,func():return c.scraps.has(exposed.get_instance_id())),"an exposed chip is pulled before it settles"):
			await Kit.steps(self,3)
			t.check(exposed.linear_velocity.z < -0.38,"the metal physically moves toward the knot")
			t.check(not c.scraps.has(shielded.get_instance_id()) and shielded.linear_velocity.is_zero_approx(),"a separate solid blocker still stops the field")
	await Kit.close(self,m)
