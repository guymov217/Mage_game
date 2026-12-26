extends "res://tests/pair_wave_kit.gd"
## Opposite impulses, one fall. A wall is a physical counter both in
## front of the target and close behind his shoulders.
const BATCH := ["whiplash"]


func test_every_whiplash_form_on_a_man() -> void:
	await forms_on_a_man(BATCH)


func test_every_whiplash_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_a_rival_can_turn_me() -> void:
	await from_the_other_seat(BATCH)


func _wall(m: DuelMatch, foot: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(0.18,2.9,3.2)
	cs.shape = wall
	b.add_child(cs)
	m.court.add_child(b)
	b.global_position = foot+UP*1.45
	await Kit.steps(self,3)


func test_paid_air_turns_the_body_and_cracks_just_the_held_joint() -> void:
	var m := await plain()
	await lane(m,5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.whiplash,"bolt",f.torso.global_position)
	if t.check(c != null,"spelled with the real wand"):
		t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after,"mana and drawing")
		var told: Dictionary = c.told
		if t.check(await until(HZ,func(): return told.has("held")),"one limb caught"):
			var g: Node = c.grips[0]
			var p: VoxelPart = g.limb
			var at := f.torso.global_position
			var cap := float(c.cfg.max_m)
			t.check(p != f.torso and p.fracture == 0 and f.state == "stand","the near limb is whole until the wrench")
			t.check(not RuneTrap.claim_control(f,0.1),"the grip and fall share a single control window")
			var art := []
			c.paint(art)
			t.check(art.size() > 95,"a hand and a white front are visible even without ambient particles")
			if t.check(await until(HZ,func(): return told.has("turned")),"the wrench put him down"):
				t.eq(f.state,"down","a real physical fall")
				t.check(p.fracture == 1 and not p.severed and told.get("cracked") == String(p.part_name),"a stage one crack, no cut")
				var yaw := 0.0
				var travel := 0.0
				for i in HZ/2:
					await get_tree().physics_frame
					yaw = maxf(yaw,absf(f.torso.angular_velocity.y))
					travel = maxf(travel,(f.torso.global_position-at).slide(UP).length())
				t.check(yaw > 0.2 and travel <= cap,"real turn in place %.2f rad/s, %.2f m" % [yaw,travel])
				t.check(f.alive and p.fracture == 1,"settling does not repeat the crack")
	await Kit.close(self,m)


func test_a_backstop_braces_him_and_a_front_wall_blocks_the_pressure() -> void:
	for behind: bool in [true,false]:
		var m := await plain()
		await lane(m,6.0)
		var f := m.wizard(1).f
		var foot := foot_of(f)
		await _wall(m,foot+Vector3.RIGHT*(0.60 if behind else -1.36))
		var c := await cast_pair(m,BOOK.whiplash,"bolt",f.torso.global_position)
		if t.check(c != null,"a real cast against stone"):
			var told: Dictionary = c.told
			await Kit.steps(self,HZ)
			t.eq(told.has("struck"),behind,"only the open lane allows a hit")
			t.eq(told.has("braced"),behind,"only solid contact behind him is a brace")
			t.check(not told.has("held") and not told.has("turned") and not told.has("cracked"),"no false spin or joint damage")
			t.check(f.state == "stand" and (foot_of(f)-foot).length() < 0.48,"no passage through a backstop")
			t.check(RuneTrap.claim_control(f,0.1),"no unnecessary control spent")
		await Kit.close(self,m)


func test_arcane_during_the_windup_releases_the_limb() -> void:
	var m := await plain()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.whiplash,"bolt",f.torso.global_position)
	if t.check(c != null,"cast the cone"):
		var told: Dictionary = c.told
		if t.check(await until(HZ,func(): return told.has("held")),"the violet hand arrived"):
			var part: VoxelPart = c.grips[0].limb
			pairs_of(m).touch("arcane","blunt",part.global_position)
			await Kit.steps(self,HZ)
			t.check(told.has("unbound") and not told.has("turned") and not told.has("cracked"),"pressure stays but the twist was cancelled")
			t.check(part.fracture == 0 and f.state == "stand","a whole limb, still upright")
	await Kit.close(self,m)


func test_the_ward_is_checked_before_the_grip() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,20)
	var c := await rival_casts(m,BOOK.whiplash)
	if t.check(c != null,"the rival sends Whiplash"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(told.has("ward") and not told.has("held") and not told.has("struck"),"a raised pane consumes the gust")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_the_toad_loses_real_matter_without_a_wizard_fracture() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.whiplash)
	if t.check(c != null,"the charged pair in a creature room"):
		var told: Dictionary = c.told
		t.check(await until(2*HZ,func(): return told.has("paid_off")),"the gust reaches its skin")
		t.check(await until(2*HZ,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"real creature material is lost")
		t.check(not told.has("cracked") and not told.has("turned"),"a creature does not use the humanoid ragdoll")
	await shut(d)
