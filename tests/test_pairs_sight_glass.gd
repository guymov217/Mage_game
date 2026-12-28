extends "res://tests/etch_kit.gd"
const ID := "sight_glass"
const ORDER := "ice+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await transmute_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_one_glass_cell_or_reverse() -> void:
	await close_plate(ID, "undo")
	await close_plate(ID, "sound")


func test_the_same_clear_shape_blocks_a_second_shot_and_keeps_other_walls_opaque() -> void:
	const Sight := preload("res://scripts/duel/pairs/pane_light.gd")
	var m := await duel()
	await lane(m, 7.1, 5.0)
	var f := m.wizard(1).f
	var start := m.wizard(0).f.torso.global_position
	var end := f.torso.global_position
	var a := start.lerp(end, 0.5)
	var board := trial_board(m, a)
	await Kit.steps(self, 5)
	var world := m.court.get_world_3d().direct_space_state
	var ray := func() -> PhysicsRayQueryParameters3D: return PhysicsRayQueryParameters3D.create(start, end, VoxelPart.LAYER_WORLD)
	t.check(not Sight.visible(world, ray.call()), "opaque at rest")
	var c := await cast_pair(m, BOOK[ID], "bolt", a)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("clear")), "contacted a real panel"):
			t.check(is_instance_valid(board) and not board.broken and Sight.visible(world, ray.call()), "light crosses the clear cell")
			t.check(world.intersect_ray(ray.call()).get("collider") == board, "material still blocks")
			var behind := flue_cover(m.court, a.lerp(end, 0.41), Vector3(0.12, 0.85, 0.81))
			await Kit.steps(self, 3)
			t.check(not Sight.visible(world, ray.call()), "a second wall still conceals the rival")
			behind.queue_free()
			await Kit.steps(self, 3)
			var shot := stone_at(m, a)
			t.check(shot != null and await until(HZ, func(): return notes.has("shattered")), "a subsequent shot breaks through")
			await Kit.steps(self, 5)
			t.check(not is_instance_valid(board) and world.intersect_ray(ray.call()).is_empty(), "only the claimed panel was removed")
	await Kit.close(self, m)


func test_real_shard_melts_before_contact() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "physical shard"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		t.check(p.school == "ice" and is_equal_approx(p.mass_kg, 0.4) and p.heat < 0.0 and p.g == 0.0, "straight cold body")
		pairs_of(m).touch("fire", "bolt", p.pos)
		await Kit.steps(self, HZ)
		t.check(notes.has("melted") and not notes.has("pressure") and not p.in_flight(), "melted before impact")
	await Kit.close(self, m)


func test_paid_alchemy_respects_current_summoner_in_each_direction() -> void:
	for id: String in ["winnow", "plumage", "sight_glass", "glass_run", "birdlime", "resin_crust"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var me := d.wizard.f
		me.set_meta(&"duel_side", 0)
		me.set_meta(&"duel_players", 4)
		var cells: int = a.visual.cell_count()
		a.memory["summoner"] = 1
		var c := await cast_at(d, a, BOOK[id])
		if t.check(_story_receipt(c, id, "bolt"), id + " paid before its allied summon arrived"):
			var marks: Dictionary = c.told
			var strikes: Dictionary = c.struck
			t.check(not c.eligible(a), id + " shields the allied summon")
			a.memory["summoner"] = me.slot
			t.check(not c.eligible(a), id + " shields the personal summon")
			a.memory["summoner"] = 2
			t.check(c.eligible(a), id + " permits the rival summon")
			a.memory["summoner"] = 1
			await Kit.steps(self, HZ)
			t.check(a.visual.cell_count() == cells and not strikes.has(a.get_instance_id()) and not marks.has("paid_off"), id + " never spends a hit on an allied creature")
		await shut(d)
