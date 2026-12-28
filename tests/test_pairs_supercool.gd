extends "res://tests/frost_dial_kit.gd"
const ID := "supercool"


func test_a_delayed_freeze_in_each_form() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "time then ice")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await frost_story_coat(ID)


func test_rival_ward_and_friend() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await frost_friends(ID)


func test_bot_alternatives() -> void:
	await frost_bot(false)


func _drench(f: Fighter, p: VoxelPart) -> ClothSurface:
	Matter.current.wet_part(p, 0.98)
	var cloth := ClothLayer.surface(p)
	if cloth != null:
		for i in cloth.n:
			if cloth.is_cloth(i) and not cloth.opened(i):
				cloth.set_wet(i, 1.0)
	return cloth


func _stiff(cloth: ClothSurface) -> int:
	var count := 0
	for cell: int in cloth.damp_cells:
		if cloth.has(cell, ClothSurface.FROZEN):
			count += 1
	return count


func test_wait_for_one_crack_then_freeze_material_without_a_joint_lock() -> void:
	var m := await duel()
	await lane(m, 5.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(await until(HZ, func(): return c.told.has("hit")), "a direct impact"):
		var mark: Dictionary = c.told
		var at: Vector3 = mark.bubble
		var foot := foot_of(f)
		var cloth := _drench(f, f.torso)
		var pool: Dictionary = pairs_of(m).water_floor.lay(foot, 1.4, 3.84)
		var until_ := f.torso.frozen_until
		if t.check(cloth != null and cloth.damp and not pool.is_empty(), "real wet robe and floor"):
			await Kit.steps(self, HZ / 2)
			t.check(not mark.has("snap") and _stiff(cloth) == 0 and c.ice == null and c.clockwork.speed(f) < 1.0, "the water is still liquid")
			f.teleport(foot, true)
			if t.check(await until(HZ, func(): return mark.has("snap")), "one shared deadline"):
				t.check(mark.has("brittle") and _stiff(cloth) > 0 and mark.has("sheet") and c.ice.has(foot), "cloth and puddle together")
				t.check(f.torso.frozen_until <= until_ and not f.has_meta(&"hour_grip") and not RuneTrap.claim_control(f, 0.1), "no joint freeze and the original immunity remains")
				pairs_of(m).touch("fire", "burn", at)
				pairs_of(m).touch("fire", "burn", foot)
				t.check(mark.has("thawed") and mark.has("melted") and not c.ice.has(foot), "fresh fire cuts the local ice and thaws the robe")
	await Kit.close(self, m)


func test_leaving_before_the_snap_keeps_the_robe_flexible() -> void:
	var m := await duel()
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(await until(HZ, func(): return c.told.has("hit")), "body contact"):
		var events: Dictionary = c.told
		var cloth := _drench(f, f.torso)
		f.teleport(foot_of(f) + Vector3.FORWARD * 3.1, true)
		await Kit.steps(self, HZ * 3 / 2)
		t.check(cloth != null and _stiff(cloth) == 0 and events.has("snap") and not events.has("brittle") and not events.has("sheet"), "no historic wet target or invented puddle")
	await Kit.close(self, m)


func test_chaos_brings_a_small_early_freeze_and_real_loose_hail() -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.4)
	if winter_paid(c, ID, "wall") and t.check(await until(HZ, func(): return c.pockets.size() >= 3), "the amber pane"):
		var centre: Vector3 = c.pockets[c.pockets.size() >> 1].a
		var p: SolidPieces.Piece = m.court.solid.spawn({"mat":"water", "school":"water", "pos":centre, "vel":UP * 0.2, "cast":416610})
		p.state = SolidPieces.LOOSE
		var outer: SolidPieces.Piece = m.court.solid.spawn({"mat":"water", "school":"water", "pos":centre + UP * 1.09, "vel":UP, "cast":416611})
		outer.state = SolidPieces.LOOSE
		t.check(c.holds_water(outer.pos), "the ordinary radius contains the upper drop")
		pairs_of(m).touch("chaos", "blunt", centre)
		t.check(c.told.has("popped") and c.told.snap < 1.0 and c.age < c.deadline and c.pockets.is_empty(), "Chaos closes it early")
		if t.check(c.told.has("hail"), "one falling pellet"):
			var ice: SolidPieces.Piece = c.told.hail
			t.check(ice.mat == "ice_shard" and ice.hits == 1 and not ice.can_sever and ice.vel.y < 0.0, "a harmless real ice pellet")
			t.check(p.state == SolidPieces.GONE and outer.state == SolidPieces.LOOSE, "the outer drop stayed liquid")
	await Kit.close(self, m)


func test_the_coat_only_freezes_the_actual_wet_gripping_sleeve() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 5.2, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue"):
		f.teleport(foot_of(me) + Vector3.RIGHT * 0.94, true)
		var social := Social.new(m.court)
		var joint := social.hand_joint(f, "R", me.torso)
		f.holding = {"target":{"f":me}, "side":"R", "part":me.torso, "limb":null, "joint":joint, "extra":null}
		me.grabbed_by = f
		if t.check(await until(HZ / 3, func(): return c.told.has("seized")), "an actual grab"):
			var right := _drench(f, f.arm.R.fore)
			var left := _drench(f, f.arm.L.fore)
			t.check(c.coat <= 0.0 and c.told.seized == f.arm.R.fore, "only that gripping arm")
			var pos := foot_of(f)
			await Kit.steps(self, HZ / 3)
			social.let_go(f)
			f.teleport(pos, true)
			t.check(await until(HZ, func(): return c.told.has("snap")), "the chill ended")
			t.check(right != null and left != null and _stiff(right) > 0 and _stiff(left) == 0, "only the wet gripping sleeve became brittle")
		else:
			social.let_go(f)
	await Kit.close(self, m)
