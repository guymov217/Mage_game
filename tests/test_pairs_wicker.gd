extends "res://tests/clutter_kit.gd"
const ID := "wicker"
const ORDER := "life+animation"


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
		t.eq(offer.call(),"wall","ground crossing")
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


func _mallet(m: DuelMatch,body: Node3D) -> void:
	m.court.solid.spawn({"mat":"stone_pebble","cast":914506,"school":"earth","form":"bolt","caster":m.wizard(1).f,
		"pos":body.global_position+Vector3.UP*0.77,"vel":Vector3.DOWN*27.1,"mass_kg":0.69,"size_m":0.094,"g":0.0,"draw":false})


func test_one_real_walk_and_grounded_hold_ends_at_the_root_cut() -> void:
	var m := await duel()
	await lane(m,5.89,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*3,func():return notes.has("gripped")),"a real paid tool reached the target"):
			t.check(notes.gripped==f and notes.woven==notes.root_attack and hits.size()>=2,"entry and tool paid from one cast")
			var g: Node = c.bonds.live[0]
			t.check(g.span<=Tuning.f("life.grip_s") and _slots(m,0)==1,"one claim and one summon")
			c.blade(g.anchor-Vector3.RIGHT,g.anchor+Vector3.RIGHT,0.27)
			t.check(g.done and notes.has("freed"),"a physical cut reaches the floor knot")
			await Kit.steps(self,HZ)
			t.check(not is_instance_valid(c) or c.bonds.live.is_empty(),"repeated taps did not renew the hold")
	await Kit.close(self,m)


func test_a_falling_rock_breaks_furniture_once_and_the_same_six_shards_reassemble() -> void:
	var m := await duel()
	await lane(m,9.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("woven")),"the caster spent nearby material"):
			var tool: Node3D = c.walkers[0]
			var origin: int = tool.origin_id
			_mallet(m,tool)
			if t.check(await until(HZ/2,func():return notes.has("broken")),"a projectile hit the real body"):
				var pieces: Array = tool.pieces.duplicate()
				await Kit.steps(self,HZ/4)
				t.check(pieces.size()==6 and pieces[0].global_position.distance_to(tool.global_position)>0.13 and _slots(m,0)==1,"one reserved slot for the visible scattered fragments")
				if t.check(await until(HZ*2,func():return notes.has("reknit")),"one successful return"):
					t.check(tool.origin_id==origin and notes.reknit==origin and is_equal_approx(float(notes.knit_hp)*2.0,float(notes.start_hp)),"identity survived at half health")
					await Kit.steps(self,2)
					t.check(not is_instance_valid(pieces[0]),"the physical shards were consumed")
					_mallet(m,tool)
					t.check(await until(HZ,func():return notes.has("spent") and _slots(m,0)==0),"the second break frees the one slot")
	await Kit.close(self,m)


func test_missing_or_burning_shards_and_necromancy_end_the_repair() -> void:
	for answer: String in ["scatter","fire","necromancy"]:
		var m := await duel()
		await lane(m,8.91,5.0)
		var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
		if windy_paid(c,ID,"nova"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("woven")),"the furniture woke"):
				var tool: Node3D = c.walkers[0]
				_mallet(m,tool)
				if t.check(await until(HZ/2,func():return notes.has("broken")),"a waiting tangle"):
					var first: Breakable.Piece = tool.pieces[0]
					var origin: int = tool.origin_id
					await Kit.steps(self,2) # let the physical fragments separate
					t.check(tool.pieces.size()==6 and first.get_meta(&"origin_piece",0)==origin and first.get_meta(&"ord_woken_prop")==tool,"real pieces of this broken walker")
					if answer=="scatter":
						var ray := PhysicsRayQueryParameters3D.create(first.global_position,first.global_position+Vector3.UP*(float(c.cfg.scatter_m)+0.25),VoxelPart.LAYER_WORLD)
						t.check(first.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"clear vertical throw beyond the gather radius")
						first.apply_central_impulse(Vector3.UP*first.mass*16.0)
					else:
						pairs_of(m).touch(answer,"bolt",first.global_position)
					await Kit.steps(self,HZ*2)
					var tell: String = {"scatter":"scattered","fire":"burnt","necromancy":"unbound"}[answer]
					t.check(notes.get(tell,-1)==origin and not notes.has("reknit") and _slots(m,0)==0,answer+" reached the real debris: "+str(notes.keys()))
		await Kit.close(self,m)


func test_a_full_roster_prevents_wicker_only_and_never_hits_an_ally() -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	for b: Fighter in [m.wizard(0).f,f]:
		b.set_meta(&"duel_players",4)
		b.set_meta(&"duel_side",0)
	for i: int in Tuning.i("duel.max_summons"):
		var seat := Node.new()
		seat.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
		m.court.add_child(seat)
	var hits := gravity_hits(m,f,ORDER)
	var before := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("full") and not notes.has("woven") and hits.is_empty() and before==_voxels(f),"one stock request, no displaced summon or friendly injury")
	await Kit.close(self,m)


func test_taken_physical_chip_outlives_its_old_repair() -> void:
	var m := await duel()
	await lane(m,8.91,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("woven")),"the paid gardener woke a real prop"):
			var tool: Node3D = c.walkers[0]
			_mallet(m,tool)
			if t.check(await until(HZ/2,func():return notes.has("broken")),"a projectile scattered the physical chips"):
				var first: Breakable.Piece = tool.pieces[0]
				var claimant := m.wizard(1).f
				first.set_meta(&"ord_tk_held",claimant)
				var prior := first.collision_layer
				if t.check(await until(HZ/2,func():return notes.has("scattered")),"a missing ingredient interrupts the repair"):
					await Kit.steps(self,4)
					t.check(is_instance_valid(first) and not first.is_queued_for_deletion() and first.get_meta(&"ord_tk_held",null)==claimant and first.collision_layer==prior,"the new holder retains the physical body")
					t.check(is_instance_valid(first) and not first.has_meta(&"ord_woken_prop") and not first.has_meta(&"origin_piece") and _slots(m,0)==0,"the walker released only its own ownership")
					if is_instance_valid(first):
						first.remove_meta(&"ord_tk_held")
				await Kit.steps(self,HZ*2)
				t.check(not notes.has("reknit"),"dropping it cannot duplicate the consumed furniture")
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
