extends "res://tests/clutter_kit.gd"
const ID := "heavy_walk"
const ORDER := "animation+gravity"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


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
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func _march(case_: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var gate: Breakable
	if case_=="deck":
		var centre := foot_of(me)
		var layer := BoxShape3D.new()
		layer.size = Vector3(3.24,0.11,1.48)
		gate = Breakable.make(m.court,"","wood",centre+UP*0.29,0.0,layer,Vector3.ZERO,[],{},false)
		gate.family = "board"
		gate.set_meta(&"through",true)
		gate.hp = 0.1
		me.teleport(centre+UP*0.345,true)
		await Kit.steps(self,29)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("awake")),"a paid seat wakes a real body"):
			var b: Variant = c.walker
			var axis: Vector3 = b.axis
			var initial: float = b.initial
			t.check(_slots(m,0)==1,"one chair, one seat")
			if case_=="melt":
				c.felt("necromancy",b.global_position,0.63,1.0,c.ev.tip)
				await Kit.steps(self,8)
				t.check(_slots(m,0)==0 and hits.is_empty(),"the released chair cannot finish its charge")
			elif case_=="deck":
				if t.check(await until(HZ*2,func():return notes.has("through")),"furniture actually failed a marked panel"):
					t.check(hits.is_empty() and _slots(m,0)==0,"the prop falls before reaching the rival")
			else:
				if case_=="escape":
					f.teleport(foot_of(f)+axis.cross(UP)*2.38,true)
				if t.check(await until(HZ,func():return is_instance_valid(b) and b.prints>=3),"a visible cadence"):
					t.check(b.kg>initial and b.kg<=initial*Tuning.f("combo.heavy_walk.max_mass_mult")+0.001,"bounded physical weight")
					t.check(axis.dot(b.axis)>0.999,"heading locked")
				await Kit.steps(self,HZ*2)
				if case_=="escape":
					t.check(hits.is_empty(),"a sidestep beats the straight walk")
				elif t.check(hits.size()==1,"one direct encounter"):
					t.check(hits[0].h.mass_kg>initial and hits[0].h.get_meta(&"origin_piece",0)==notes.awake,"step mass and identity reach the opponent")
	await Kit.close(self,m)


func test_footfalls_reach_the_real_impact() -> void:
	await _march("hit")


func test_the_original_heading_never_homes() -> void:
	await _march("escape")


func test_necromancy_does_not_leave_a_ghost_charge() -> void:
	await _march("melt")


func test_only_a_real_failure_swallows_the_prop() -> void:
	await _march("deck")


func test_full_seats_leave_the_nearest_item_untouched() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var item := _bench(m,foot_of(me)+Vector3.BACK*0.79)
	var hits := gravity_hits(m,f,ORDER)
	for i: int in Tuning.i("duel.max_summons"):
		var occupied := Node.new()
		occupied.set_meta(&"raised_by",me.get_instance_id())
		m.court.add_child(occupied)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("full") and not notes.has("awake") and hits.is_empty(),"no replacement attack on a full roster")
		t.check(is_instance_valid(item) and not item.broken and _slots(m,0)==Tuning.i("duel.max_summons"),"stock and slots survive")
	await Kit.close(self,m)


func test_no_stock_means_no_press_or_impact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("no_prop") and not notes.has("weight") and hits.is_empty(),"animation needs matter")
		t.eq(_slots(m,0),0,"empty room cannot cost a seat")
	await Kit.close(self,m)


func test_another_spells_frozen_shard_cannot_hide_or_replace_a_free_bench() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var caster := m.wizard(0).f
	var chip := Breakable.Piece.new()
	chip.collision_layer = Breakable.LAYER_RUBBLE
	chip.collision_mask = VoxelPart.LAYER_WORLD
	chip.mass = 0.21
	chip.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	chip.freeze = true
	chip.set_meta(&"kind","wood")
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.08,0.08,0.08)
	col.shape = box
	chip.add_child(col)
	m.court.add_child(chip)
	# A held kinematic shard must not enter the loose-debris sleep conversion.
	# It remains a real frozen collider with its own ammo entry.
	chip.set_physics_process(false)
	if not chip.is_in_group(&"ammo"):
		chip.add_to_group(&"ammo")
	chip.global_position = caster.torso.global_position+Vector3.FORWARD*0.49
	var id := chip.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("awake")),"an available bench beyond the frozen shard"):
			t.check(notes.offered==notes.awake and notes.awake!=id and _slots(m,0)==1,"one real alternative walked")
			t.check(is_instance_valid(chip) and chip.freeze and chip.freeze_mode==RigidBody3D.FREEZE_MODE_KINEMATIC and chip.collision_layer!=0 and not chip.is_queued_for_deletion(),"no borrowed fragment consumed")
	await Kit.close(self,m)
