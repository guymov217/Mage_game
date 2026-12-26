extends "res://tests/pair_wave_kit.gd"
## Wave 1E. The hand has to reach real cloth. One drawing, one hold.
const BATCH := ["fire_grasp"]
const Patch := preload("res://scripts/duel/pairs/fire_grasp_cloth.gd")


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_it_too() -> void:
	await from_the_other_seat(BATCH)


func test_a_paid_grasp_tears_an_actual_hem_and_the_rag_can_be_doused() -> void:
	var m := await plain()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var start := f.torso.global_position
	var c := await cast_pair(m,BOOK.fire_grasp,"bolt",start)
	if t.check(c != null,"the paired glyphs were drawn"):
		var told: Dictionary = c.told
		t.check(c.ev.mana_before > c.ev.mana_after and pairs_of(m).room.paid(c.ev),"this is the paid live release")
		if t.check(await until(HZ,func(): return told.has("hem")),"the hand has found the hem"):
			var patch: Patch = c.catches[0].patch
			t.eq(ClothLayout.region(patch.cloth.lay.cl[patch.cell]),ClothLayout.R_HEM,"actual hem material")
			var was := patch.cell
			var surface := patch.cloth
			if t.check(await until(HZ,func(): return told.has("torn")),"dry cloth gives way"):
				t.check(surface.opened(was),"the seized cell is missing")
				t.check(told.has("reeled") and f.torso.global_position.x < start.x-0.22,"the body followed the cloth")
				t.check(c.catches.is_empty() and not c.rags.is_empty(),"the grip released before the rag flew back")
				t.check(float(c._given[f.get_instance_id()]) <= float(c.budget),"one impact budget")
				var old_foot: Vector3 = c.rags[0].to
				if t.check(await until(2*HZ,func(): return told.has("returned")),"the rag falls at the committed landing spot"):
					t.check((told.returned as Vector3).distance_to(old_foot) < 0.20,"the rag reaches the old footing")
					pairs_of(m).touch("water","splash",told.returned)
					t.check(told.has("doused") and c.rags.is_empty(),"water on the rag stops the return fire")
	await Kit.close(self,m)


func test_wet_cloth_stays_whole_and_arcane_releases_it() -> void:
	var m := await plain()
	await lane(m,6.5)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hem := Patch.new()
	hem.take(f,f.torso,f.torso.global_position,me.torso.global_position,"hem")
	if t.check(hem.cloth != null,"a physical hem"):
		# Both shins can swing to the front while the wand is drawing.
		for p: VoxelPart in f.parts:
			var lay := ClothLayout.of_part(p)
			if lay != null and lay.loose.has(ClothLayout.R_HEM):
				var cells: PackedInt32Array = lay.loose[ClothLayout.R_HEM].cells
				for i in range(0,cells.size(),maxi(1,cells.size()/6)):
					ClothLayer.soak(f,p,p.to_global(lay.pos[cells[i]]),2.0)
		var c := await cast_pair(m,BOOK.fire_grasp,"bolt",f.torso.global_position)
		if t.check(c != null,"paid cast at wet cloth"):
			var told: Dictionary = c.told
			if t.check(await until(HZ,func(): return told.has("wet")),"wet hem seized"):
				var g: Node = c.catches[0].grip
				await Kit.steps(self,ceili((float(c.cfg.tear_s)+0.07)*HZ))
				if t.check(is_instance_valid(c) and not c.catches.is_empty(),"the wet hem lasts beyond the dry tear"):
					pairs_of(m).touch("arcane","blunt",c.catches[0].at)
					t.check(g.done and told.has("arcane") and not told.has("torn"),"Arcane breaks the grasp without a tear")
	await Kit.close(self,m)


func test_a_beast_has_no_fake_robe_to_rip() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.fire_grasp)
	if t.check(c != null,"paid Bolt in the creature room"):
		var told: Dictionary = c.told
		t.check(await until(3*HZ,func(): return told.has("paid_off")),"its own body takes the blow")
		t.check(await until(2*HZ,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"flesh is struck")
		t.check(not told.has("hem") and not told.has("torn") and not told.has("returned"),"no cloth or returning hazard on a beast")
	await shut(d)
