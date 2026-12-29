extends "res://tests/dark_floor_kit.gd"
const ID := "size_thief"
const ORDER := "beasts+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_nova_on_a_wizard() -> void:
	await _form(ID,"nova")


func test_nova_on_a_moving_toad() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player()-a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x,d.player().y-d.wizard.f.torso.global_position.y,a.pos().z)+way*2.4,true)
	await Kit.steps(self,20)
	var witness := _watch_sweep(pairs_in(d),d.caster,a,ID,"nova")
	var c := await cast_at(d,a,BOOK[ID],"nova")
	if t.check(not witness.is_empty(),"track this Nova") and _paid_sweep(witness,d.caster,c,ID+" nova"):
		var marks: Dictionary = c.told
		var landed := await _await_sweep_loss(witness,5*HZ)
		t.check(landed and marks.get("pressure")==witness.target and marks.has("bite"),"a paid hunter removes cells from this toad")
		print("BEAST-FORM %-12s %-6s cells %d, %s" % [ID,"nova",witness.lost,marks.keys()])
	await shut(d)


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
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_bite_reaches_real_creature_skin() -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var who := beast.get_instance_id()
	var cells: int = beast.visual.cell_count()
	var c := await cast_at(d,beast,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("receipt")==who),"an actual bite on moving creature skin"):
			t.check(beast.visual.cell_count()<cells and notes.bite.fighter==beast and notes.get("push",0.0)>0.0,"real cells, part and push")
	await shut(d)


func test_a_real_bite_moves_size_and_mass_in_opposite_directions() -> void:
	for back: bool in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.13,5.0)
		var f := m.wizard(1).f
		var mass := Knockback.body_mass(f)
		var point := f.torso.global_position
		var c := await small_cast(m,ID,point) if back else await cast_pair(m,BOOK[ID],"bolt",point)
		if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1 and c.reverse==back,"a real directed stroke"):
			var pet: Node3D = c.pets[0]
			var width: float = pet.hull.shape.size.x
			var base: float = pet.mass_kg
			var hp: float = pet.max_hp
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("take")),"a wound transferred one step"):
				var factor := Tuning.f("size.payload_step_up" if back else "size.payload_step_down")
				t.check(is_equal_approx(f.torso.get_meta(&"measure_bulk",0.0),factor) and notes.receipt==f.get_instance_id(),"the actual receiver changed volume")
				t.check(Knockback.body_mass(f)>mass if back else Knockback.body_mass(f)<mass,"the real target mass changed")
				t.check(pet.hull.shape.size.x<width if back else pet.hull.shape.size.x>width,"collision follows body size")
				t.check(pet.max_hp<hp if back else pet.max_hp>hp,"larger means harder to kill")
				t.check(pet.mass_kg<base if back else pet.mass_kg>base,"the next bite carries the new mass")
				pairs_of(m).touch("size","bolt",f.torso.global_position)
				t.check(not f.has_meta(&"measure_owner") and is_equal_approx(pet.mass_kg,base) and is_equal_approx(Knockback.body_mass(f),mass),"counter restores both ends without waiting")
		await Kit.close(self,m)


func test_the_same_thief_can_take_another_step_but_never_extend_the_clock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,3.14,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f))
	if windy_paid(c,ID,"raise") and t.check(c.pets.size()==1,"one live guarding thief"):
		var pet: Node3D = c.pets[0]
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("take")),"a real first transfer"):
			var end: float = notes.expiry
			var first: float = pet.mass_kg
			f.teleport(pet.global_position+Vector3.RIGHT*0.8,true)
			if t.check(await until(HZ*2,func():return notes.steps>=2),"the next actual bite stole again"):
				t.check(is_equal_approx(notes.expiry,end) and pet.mass_kg>first,"a heavier second body on the original clock")
				t.check(pet.amount<=Tuning.f("size.max_scale") and notes.measured>=Tuning.f("size.min_scale"),"both size caps")
				t.check(await until(HZ*3,func():return not f.has_meta(&"measure_owner")),"the lease ends while the raise remains")
				t.check(is_instance_valid(pet) and is_equal_approx(pet.amount,1.0),"the guarding body returned to its original dimensions")
	await Kit.close(self,m)


func test_two_small_thieves_share_one_receipt() -> void:
	# Use the same settled lane as the paid Nova sweep with two open flanks.
	var m := await duel()
	await lane(m,1.5,2.6)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.pets.size()==2,"two real slots"):
		var notes: Dictionary = c.told
		var a: Node3D = c.pets[0]
		var b: Node3D = c.pets[1]
		var baseline: float = a.amount*b.amount
		# Both hunters share a bite cooldown. A robe can absorb the first
		# cut. Require contact in one second, then observe the first
		# paid wound in the same window used by the Nova sweep.
		var start := Engine.get_physics_frames()
		t.check(await until(HZ,func():return notes.has("bite")),"one first bite")
		var first := Engine.get_physics_frames()-start
		var took := await until(roundi(2.5*HZ)-first,func():return notes.has("take"))
		print("THIEF_SPLIT first=",first," elapsed=",Engine.get_physics_frames()-start," events=",notes.keys()," state=",f.state," guarded=",Knockback.guarded(f))
		if t.check(took,"one first paid size transfer") and t.check(is_instance_valid(a) and is_instance_valid(b),"both thieves remained in play"):
			t.check(notes.get("receipt")==f.get_instance_id() and notes.get("pressure")==f.get_instance_id(),"the size came from the bitten fighter")
			print("THIEF_SHARE reverse=",c.reverse," pets=",c.pets.size()," baseline=",baseline," amounts=",[a.amount,b.amount]," positions=",[a.global_position,b.global_position]," parts=",c.gains," k=",notes.measured)
			for pet: Node3D in [a,b]:
				var size_: Vector3 = pet.hull.shape.size*sqrt(Tuning.f("size.payload_step_up")) if is_equal_approx(float(pet.amount),0.72) else pet.hull.shape.size
				var box := BoxShape3D.new()
				box.size = size_
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = box
				q.transform = Transform3D(Basis.IDENTITY,pet.global_position+UP*(0.061+size_.y*0.5))
				q.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
				q.exclude = pet.ignored()
				for hit: Dictionary in pet.get_world_3d().direct_space_state.intersect_shape(q,4):
					print("THIEF_SPACE id=",pet.get_instance_id()," blocked_by=",hit.collider," sibling=",hit.collider==a or hit.collider==b)
			t.check(is_equal_approx(a.amount,b.amount) and is_equal_approx(a.amount*b.amount/baseline,Tuning.f("size.payload_step_up")),"two equal shares without duplicating the prize")
			t.eq(notes.steps,1,"one mark for this body")
	await Kit.close(self,m)


func test_psychic_removal_returns_the_stolen_step() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.27,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("take")),"a living animal is carrying a real step"):
			var pet: Node3D = c.pets[0]
			pairs_of(m).touch("psychic","bolt",pet.global_position+pet.hull.position)
			t.check(not pet.has_meta(&"raised_by") and c.pets.is_empty(),"one real banishment")
			await Kit.steps(self,2)
			t.check(not f.has_meta(&"measure_owner") and not f.torso.has_meta(&"measure_bulk") and notes.get("returned_size")==f.get_instance_id(),"no lingering body change")
	await Kit.close(self,m)
