extends "res://tests/pair_wave_kit.gd"
const Glass := preload("res://scripts/duel/pairs/glass_cut.gd")
const BATCH := ["glass_cut"]
const ClothKit := preload("res://tests/cloth_kit.gd")


func test_every_glass_cut_form_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_every_glass_cut_form_on_a_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_uses_glass_cut_too() -> void:
	await from_the_other_seat(BATCH)


func test_ward_keeps_the_edge_off_the_body() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,20)
	var c := await rival_casts(m,BOOK.glass_cut)
	if t.check(c != null,"a paid glass cutter from the other seat"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(told.has("ward") and not told.has("paid_off") and not told.has("line"),"the pane stops the missile and its score")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_glass_cut_bolt_takes_matter_off_a_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.glass_cut)
	if t.check(c != null,"a paid glass cutter"):
		var told: Dictionary = c.told
		t.check(await until(HZ*2,func(): return told.has("line")),"material reaches the toad")
		t.check(await until(HZ*2,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"real creature damage through the director")
	await shut(d)


func _chill(f: Fighter,p: VoxelPart) -> void:
	var h := ClothKit.ev("stab","ice",p.global_position,Vector3.RIGHT,1.0)
	h.heat = -1.0
	SpellHits.element_side(h,f,p,h.point)
	t.check(p.frozen_until > VoxelPart.clock(),"the ordinary ice fixture actually freezes the part")


func _aim_shin(m: DuelMatch, size: float) -> Node:
	var f := m.wizard(1).f
	var shin: VoxelPart = RuneTrap.shins_of(f)[0]
	return await cast_pair(m,BOOK.glass_cut,"bolt",shin.global_position,size)


func _cold_legs(f: Fighter) -> void:
	for p: VoxelPart in f.parts:
		if p.part_name.begins_with("thigh") or p.part_name.begins_with("shin"):
			_chill(f,p)


func test_a_warm_target_takes_a_real_cut_without_a_lock_or_snap() -> void:
	var m := await plain()
	await lane(m,5.5)
	var f := m.wizard(1).f
	var before := _voxels(f)
	var c := await cast_pair(m,BOOK.glass_cut,"bolt",f.torso.global_position,0.42)
	if t.check(c != null,"a large glass cutter"):
		var told: Dictionary = c.told
		t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after and c.spec.size_class == 2,"actually paid for a large drawing")
		if t.check(await until(HZ,func(): return told.has("line")),"a physical score"):
			var s: Dictionary = c.scores.front()
			var p: VoxelPart = s.p
			await Kit.steps(self,36)
			t.check(f.alive and not p.severed and _voxels(f) < before,"a thin cut on a living target")
			t.check(not told.has("warning") and not told.has("snapped") and p.frozen_until <= VoxelPart.clock(),"the blade creates no freeze")
			t.check(RuneTrap.claim_control(f,0.1),"no invisible control lock")
	await Kit.close(self,m)


func test_the_measured_shard_size_decides_whether_a_frozen_leg_breaks() -> void:
	for big: bool in [false,true]:
		var m := await plain()
		await lane(m,5.5,5.93)  # (clear of the low bell before the shin)
		var f := m.wizard(1).f
		var c := await _aim_shin(m,0.42 if big else 0.21)
		if t.check(c != null and c.thrown.size() == 1,"a paid edge in flight"):
			var told: Dictionary = c.told
			t.eq(c.spec.size_class == 2,big,"real drawing size")
			_cold_legs(f)
			if t.check(await until(HZ,func(): return told.has("line")),"a cut on the frozen leg"):
				var s: Dictionary = c.scores.front()
				var p: VoxelPart = s.p
				t.check(s.cold and not p.severed,"the line precedes any break")
				t.eq(told.has("warning"),big,"only a large score can break")
				await Kit.steps(self,36)
				t.eq(p.severed,big,"the frozen part breaks only under a large edge")
				t.eq(told.has("snapped"),big,"one second-stage event")
				t.check(f.alive and not f.torso.severed,"the trunk stays whole")
				if big:
					t.check(SpellHits.severed_once(s.h) and p.alive_count > 0,"the sever record and the loose part both survive")
		await Kit.close(self,m)


func test_fire_and_earth_offer_different_saves() -> void:
	for answer: String in ["fire","earth","thaw"]:
		var m := await plain()
		await lane(m,5.5,5.93)  # (clear of the low bell before the shin)
		var f := m.wizard(1).f
		var c := await _aim_shin(m,0.42)
		if t.check(c != null and c.thrown.size() == 1,"one large shard"):
			var told: Dictionary = c.told
			var missile: SolidPieces.Piece = c.thrown.front()
			_cold_legs(f)
			if answer != "thaw":
				pairs_of(m).touch(answer,"blunt",missile.pos)
			if answer == "fire":
				t.check(told.has("melted") and not missile.in_flight(),"fire removes the whole shard")
			elif t.check(await until(HZ,func(): return told.has("line")),"a real score reached the leg"):
				var s: Dictionary = c.scores.front()
				if answer == "earth":
					t.check(told.has("blunted") and not s.snap,"earth blunts the point without removing it")
				else:
					t.check(s.snap and not s.p.severed,"a visible interval to thaw the part")
					pairs_of(m).touch("fire","burn",s.on.at())
					t.check(told.has("spared") and s.p.frozen_until <= VoxelPart.clock(),"a thaw during the warning")
			await Kit.steps(self,HZ)
			t.check(not told.has("snapped") and not f.leg_off(),"no delayed break after the answer")
		await Kit.close(self,m)


func test_the_trunk_and_passive_forms_can_never_finish_a_frozen_part() -> void:
	var m := await plain()
	await lane(m,5.0)
	var f := m.wizard(1).f
	_chill(f,f.torso)
	_chill(f,f.head)
	t.check(not Glass.qualifies(f.torso,2,"bolt",true),"frozen torso is excluded")
	t.check(Glass.qualifies(f.head,2,"bolt",true) and not Glass.qualifies(f.head,1,"bolt",true),"only a large active shard qualifies on a frozen head")
	for form: String in ["burst","beam","rune","wall","raise","imbue"]:
		t.check(not Glass.qualifies(f.head,2,form,true),"no second stage from "+form)
	await Kit.close(self,m)


func test_the_wall_has_real_alternating_glass_teeth_and_a_gap_after_thaw() -> void:
	var m := await plain()
	await lane(m,7.0)
	var at := foot_of(m.wizard(1).f).lerp(foot_of(m.wizard(0).f),0.5)
	var c := await cast_pair(m,BOOK.glass_cut,"wall",at)
	if t.check(c != null,"a paid wall"):
		await Kit.steps(self,HZ/2)
		if t.check(c.teeth.size() >= 5,"an extended wall"):
			var count: int = c.teeth.size()
			var s: Dictionary = c.teeth[count >> 1]
			t.check(c.teeth[0].height > c.teeth[1].height and is_instance_valid(s.body),"physically distinct tooth heights")
			var out := []
			c.paint(out)
			t.check(out.size() > 120,"a visible jagged wall")
			pairs_of(m).touch("fire","burn",s.at+UP*0.5)
			await Kit.steps(self,2)
			t.check(not is_instance_valid(s.body) and c.teeth.size() < count and not c.teeth.is_empty(),"a local gap leaves both flanks")
	await Kit.close(self,m)
