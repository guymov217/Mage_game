extends "res://tests/smoke_kit.gd"
const ID := "heavy_smoke"
const ORDER := "gravity+shadow"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await smoke_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_live_intercept() -> void:
	await gravity_warning(ID,ORDER)


func test_only_low_lines_are_hidden_and_air_clears_them() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("poured")),"a paid dropping marker"):
			var foot: Vector3 = notes.poured
			var at := foot+UP*0.14
			t.check(c.obscures(at-Vector3.RIGHT*0.19,at+Vector3.RIGHT*0.19),"hides a low stroke")
			t.check(not c.obscures(at+UP*1.32,at+UP*1.38+Vector3.LEFT) and not f.has_meta(&"pair_blind"),"a standing rival can see and cast high")
			pairs_of(m).touch("air","bolt",at)
			t.check(notes.has("scattered") and not c.obscures(at-Vector3.RIGHT*0.19,at+Vector3.RIGHT*0.19),"air clears a local hole")
	await Kit.close(self,m)


func test_real_step_pours_down_without_climbing_back_up() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var at := m.wizard(1).f.torso.global_position
	var step := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = Vector3(0.78,0.55,0.78)
	col.shape = block
	step.add_child(col)
	step.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(step)
	var point := Vector3(at.x,0.275,at.z)+Vector3.FORWARD*1.38
	step.global_position = point
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",at)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("poured")),"a live cloud has landed"):
			var top: Vector3 = c.ground(point+UP*0.37)
			var bottom: Vector3 = c._step_to(top,Vector3.RIGHT)
			if t.check(bottom.is_finite() and top.y-bottom.y>0.43,"a continuous drop to real lower ground"):
				t.check(not c._step_to(bottom,Vector3.LEFT).is_finite(),"no climbing back through the riser")
				var before: int = c.banks.size()
				c._pour(top,Vector3.RIGHT,1.0,2,c.age+1.0)
				await Kit.steps(self,HZ/3)
				t.check(notes.has("downhill") and c.banks.size()>before,"actual floor cells receive the falling ink")
	await Kit.close(self,m)


func test_cross_the_actual_low_bank_from_above_and_below() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("poured")),"paid smoke reaches the floor"):
			var base: Vector3 = notes.poured
			var a := base-UP*0.28
			var b := base+UP*1.84
			t.check(c.obscures(a,b) and c.obscures(b,a),"both directions intersect the visible depth")
			t.check(not c.obscures(base+UP*1.45,b),"clear air over the cloud")
			var inside := base+UP*0.12
			t.check(preload("res://scripts/duel/pairs/cloud_circuit.gd")._inside(c,[c],[],inside),"the cloud carries a spark")
			t.check(preload("res://scripts/duel/pairs/dark_plot.gd")._screened(c,inside,inside+UP*0.04),"the cloud screens a real ray")
			pairs_of(m).touch("air","bolt",inside)
			t.check(not c.obscures(a,b) and not preload("res://scripts/duel/pairs/cloud_circuit.gd")._inside(c,[c],[],inside),"an opening clears both paths")
	await Kit.close(self,m)
