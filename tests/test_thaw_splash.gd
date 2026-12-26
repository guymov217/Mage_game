extends "res://tests/pair_wave_kit.gd"
const BATCH := ["thaw_splash"]
const ClothKit := preload("res://tests/cloth_kit.gd")


func test_every_thaw_splash_form_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_every_thaw_splash_form_on_a_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_uses_thaw_splash_too() -> void:
	await from_the_other_seat(BATCH)


func test_ward_keeps_the_target_dry() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,20)
	var c := await rival_casts(m,BOOK.thaw_splash)
	if t.check(c != null,"a paid Thaw from the other seat"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(told.has("ward") and not told.has("paid_off") and not told.has("puddle"),"the pane stops the missile and the water")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_thaw_splash_bolt_takes_matter_off_a_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.thaw_splash)
	if t.check(c != null,"a paid Thaw"):
		var told: Dictionary = c.told
		t.check(await until(HZ*2,func(): return told.has("scalded")),"material reaches the toad")
		t.check(await until(HZ*2,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"real creature damage through the director")
	await shut(d)


func _chill(f: Fighter,p: VoxelPart) -> void:
	var h := ClothKit.ev("stab","ice",p.global_position,Vector3.RIGHT,1.0)
	h.heat = -1.0
	SpellHits.element_side(h,f,p,h.point)
	t.check(p.frozen_until > VoxelPart.clock(),"the ordinary ice fixture actually freezes the part")


func test_the_ball_unlocks_high_and_low_without_fire_or_fog() -> void:
	var m := await plain()
	await lane(m,5.6)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.thaw_splash,"bolt",f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1,"an orange shell in flight"):
		var told: Dictionary = c.told
		t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after,"the correct drawing was paid for")
		var foot: VoxelPart = RuneTrap.shins_of(f)[0]
		_chill(f,f.head)
		_chill(f,foot)
		if t.check(await until(HZ,func(): return told.has("scalded")),"the shell splashes on him"):
			for p: VoxelPart in [f.head,f.torso,foot]:
				t.check(p.frozen_until <= VoxelPart.clock() and float(Matter.current.read(p).wet) > 0.4,"wet and free "+p.part_name)
			var out := []
			c.paint(out)
			t.check(out.size() > 60 and not c.obscures(f.head.global_position,m.wizard(0).f.head.global_position),"drops with a clear line of sight")
			t.check(told.has("puddle") and not Fire.is_burning(f) and not ClothLayer.on_fire(f),"water on the floor, no fire")
			var at: Vector3 = told.puddle
			t.check(pairs_of(m).soaked(at),"the spring leaves shared water")
			pairs_of(m).touch("ice","stab",at)
			t.check(told.has("refrozen") and c.ice != null and not c.ice.cells.is_empty(),"ice grows back in the actual puddle")
			f.teleport(foot_of(f)+Vector3(0,0,3.6),true)
			t.check(await until(2*HZ,func(): return told.has("dry") and float(Matter.current.read(f.torso).wet) < 0.01),"dry ground removes just the splash")
	await Kit.close(self,m)


func test_water_deflects_the_whole_shell() -> void:
	var m := await plain()
	await lane(m,7.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.thaw_splash,"bolt",f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1,"one flying shell"):
		var p: SolidPieces.Piece = c.thrown.front()
		var told: Dictionary = c.told
		var before := p.vel
		pairs_of(m).touch("water","blunt",p.pos)
		t.check(told.has("deflected") and p.vel.angle_to(before) > 0.3,"a visible change of direction")
		await Kit.steps(self,HZ)
		t.check(not told.has("paid_off") and float(Matter.current.read(f.torso).wet) == 0.0,"the original mark is dry")
	await Kit.close(self,m)
