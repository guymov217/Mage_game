extends "res://tests/pair_wave_kit.gd"
## Earth + Telekinesis. The delayed shot is swept through the real arena.
const BATCH := ["ricochet_volley"]


func test_every_ricochet_form_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_every_ricochet_form_on_a_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_uses_the_same_volley() -> void:
	await from_the_other_seat(BATCH)


func test_a_paid_stone_aims_once_and_the_warm_hand_can_miss() -> void:
	var m := await plain()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.ricochet_volley,"bolt",f.torso.global_position)
	if t.check(c != null,"paid stone first"):
		t.check(c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before,"two real drawn glyphs spend mana")
		var told: Dictionary = c.told
		if t.check(await until(HZ,func(): return told.has("caught")),"the hand catches the fragments after impact"):
			t.check(told.has("struck") and not told.has("flung"),"rock, grip, then volley")
			var aim: Vector3 = told.fixed_aim
			var art := []
			c.paint(art)
			t.check(art.size() > 90,"a visible hand closes round each shard")
			f.teleport(foot_of(f)+Vector3(0,0,2.3),true)
			await Kit.steps(self,roundi(HZ*float(c.cfg.warm_s)*0.6))
			t.check(not told.has("flung"),"the lift gives him time to step aside")
			if t.check(await until(HZ,func(): return told.has("flung")),"a thrown chunk"):
				var p: SolidPieces.Piece = c.thrown.back()
				t.check(p.has_meta(&"ricochet") and p.vel.normalized().dot(p.pos.direction_to(aim)) > 0.99,"straight at his old position")
				t.check(p.vel.normalized().dot(p.pos.direction_to(f.torso.global_position)) < 0.95,"not retargeted")
				t.check(await until(HZ,func(): return told.flung == told.caught),"one flight per solid fragment")
				if is_instance_valid(c):
					t.check(float(c.spent)+float(c._given.get(f.get_instance_id(),0.0)) <= float(c.budget)+0.001,"carrier, crater and chunks share one budget")
				await Kit.steps(self,HZ)
				t.check(not told.has("second"),"a sidestep beats the volley")
	await Kit.close(self,m)


func _rubble(m: DuelMatch, at: Vector3, cover := false) -> Breakable.Piece:
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.freeze = true
	p.mass = 1.25
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE*0.16
	shape.shape = box
	p.add_child(shape)
	m.court.add_child(p)
	p.global_position = at
	p.set_meta("kind","stone")
	if cover:
		p.set_meta("cover",true)
	p.add_to_group("ammo")
	Debris.count(p)
	return p


func test_only_loose_stones_lift_and_arcane_returns_them() -> void:
	var m := await plain()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var loose := _rubble(m,foot_of(f)+Vector3(-0.47,0.14,0.63))
	var cover := _rubble(m,foot_of(f)+Vector3(-0.47,0.14,-0.63),true)
	var c := await cast_pair(m,BOOK.ricochet_volley,"bolt",f.torso.global_position)
	if t.check(c != null,"throw near loose stone"):
		var told: Dictionary = c.told
		if t.check(await until(HZ,func(): return told.has("caught")),"catch from the floor"):
			t.check(told.caught >= 3 and told.caught <= c.cfg.pieces,"rubble increases the volley within its cap")
			t.check(loose.has_meta(&"volley") and not cover.has_meta(&"volley"),"real ammunition, never a piece of cover")
			pairs_of(m).touch("arcane","blunt",told.impact)
			t.check(told.has("cancelled") and c.held_stones.is_empty(),"Arcane opens the grip immediately")
			t.check(loose.is_in_group("ammo") and loose.collision_layer == Breakable.LAYER_RUBBLE and not loose.has_meta(&"volley"),"the original stone is back")
			await Kit.steps(self,HZ)
			t.check(not told.has("flung"),"a broken grip launches nothing")
	await Kit.close(self,m)


func test_new_cover_stops_a_volley_in_flight() -> void:
	for cover: bool in [false,true]:
		var m := await plain()
		await lane(m,6.0)
		var f := m.wizard(1).f
		var foot := foot_of(f)
		var c := await cast_pair(m,BOOK.ricochet_volley,"bolt",foot-Vector3.RIGHT*1.65)
		if t.check(c != null,"the carrier was aimed at stone"):
			var told: Dictionary = c.told
			if t.check(await until(HZ,func(): return told.has("caught")),"catch after a floor hit"):
				t.check(not told.has("struck"),"the rock itself missed")
				if cover:
					var b := StaticBody3D.new()
					var box := BoxShape3D.new()
					box.size = Vector3(0.18,3.0,3.2)
					b.collision_layer = VoxelPart.LAYER_WORLD
					var cs := CollisionShape3D.new()
					cs.shape = box
					b.add_child(cs)
					m.court.add_child(b)
					b.global_position = foot+Vector3(-0.76,1.5,0)
				t.check(await until(HZ,func(): return told.has("flung")),"the grip warms and throws")
				await Kit.steps(self,HZ)
				t.eq(told.has("second"),not cover,"a fresh wall blocks the returning pieces")
				if cover:
					t.check(told.has("stone_stop") and not told.has("paid_off"),"the actual body hit the screen")
		await Kit.close(self,m)


func test_air_deflects_the_rock_before_the_grip_and_ward_blocks_it() -> void:
	var m := await plain()
	await lane(m,7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.ricochet_volley,"bolt",f.torso.global_position)
	if t.check(c != null and not c.thrown.is_empty(),"a flying rock"):
		var p: SolidPieces.Piece = c.thrown.front()
		var v := p.vel
		pairs_of(m).touch("air","blunt",p.pos)
		t.check(v.angle_to(p.vel) > 0.5 and p.vel.length() < v.length(),"wind bends the physical body away")
	await Kit.close(self,m)
	m = await plain({"book":wide()})
	await lane(m,6.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,20)
	c = await rival_casts(m,BOOK.ricochet_volley)
	if t.check(c != null,"the rival fires"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(told.has("ward") and not told.has("caught") and not told.has("paid_off"),"a Ward consumes the carrier")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_the_creature_receives_real_stone() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.ricochet_volley)
	if t.check(c != null,"a drawn rock in the creature room"):
		var told: Dictionary = c.told
		t.check(await until(HZ*2,func(): return told.has("paid_off")),"the rock strikes the creature")
		t.check(await until(HZ*2,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"its skin loses actual material")
	await shut(d)
