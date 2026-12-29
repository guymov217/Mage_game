extends "res://tests/ember_bones_kit.gd"
const BATCH := ["pyre"]


func test_pyre_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.pyre), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+necromancy")
	await forms_on_a_man(BATCH)


func test_pyre_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("pyre")


func test_pyre_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await ward_bones("pyre")


func test_pyre_bot_choice() -> void:
	await bone_decision("fire+necromancy", false)


func test_pyre_bare_ground_still_splashes() -> void:
	var m := await duel()
	await lane(m, 5.7, 5.0)
	var c := await cast_pair(m, BOOK.pyre, "bolt", m.wizard(1).f.torso.global_position)
	if bone_paid(c, "pyre", "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("bare") and marks.has("paid_off") and not marks.has("raised"), "splash without conjuring bones")
	await Kit.close(self, m)


func test_pyre_walks_on_real_bones_and_shards_have_a_budget() -> void:
	var m := await lab_match(BOOK.pyre)
	await lane(m, 5.3, 5.0)
	var f := m.wizard(1).f
	var c := await bone_raised(m, "pyre")
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var ledger: Dictionary = c._given
		var cap: float = c.budget
		var flakes: Dictionary = c.flakes
		var cast_id: int = c.cast_id
		var limit := int(c.cfg.shard_cap)
		var flight_s := float(c.cfg.shard_s)
		t.check(c.walker.hp <= Tuning.f("necromancy.skeleton_J") * Tuning.f("combo.payload_share") + 0.01, "payload health ceiling")
		if t.check(await until(4 * HZ, func(): return marks.has("scattered")), "a marching fuse reaches contact"):
			t.check(marks.has("march") and marks.has("winding") and marks.has("detonated"), "walk, wind up and burst")
			t.check(not is_instance_valid(c.walker) and not c.shards.is_empty(), "the spent body cannot detonate twice")
			var solid := m.court.solid
			var pins := func(): return solid.lodged_on(f).filter(func(p): return p.mat == "bone_splinter" and p.cast == cast_id)
			if t.check(await until(HZ, func(): return not pins.call().is_empty()), "a real swept bone stays in this wizard"):
				var chip: SolidPieces.Piece = pins.call()[0]
				var limb := chip.part
				var before := solid.world_xform(chip)
				var blows := solid.blows.size()
				var hp := limb.hp
				t.check(hp < 100.0, "the receiving limb took the original wound")
				t.check(limb.fighter == f and chip.caster == m.wizard(0).f and chip.depth > 0.0 and chip.mass_kg > 0.0 and not chip.cubes.is_empty(), "physical, visible, with the tip inside the victim")
				t.check(chip.hits == 1 and not chip.can_sever and not chip.energy and chip.heat == 0.0, "the splinter has used its blow and its heat")
				await Kit.steps(self, 12)
				var moved := solid.world_xform(chip)
				t.check(chip.state == SolidPieces.LODGED and moved.is_equal_approx(limb.global_transform * chip.local), "same orientation and position in the moving part's frame")
				t.check(before.origin.distance_to(moved.origin) > 0.001, "the limb carried the bone with it")
				t.check(pins.call().size() <= limit and solid.lodged_on(m.wizard(0).f).is_empty(), "no extra splinters or pins on the caster")
				await Kit.steps(self, ceili(maxf(SolidPieces.rf("lodge.knock_grace_s"), flight_s) * HZ))
				var spent := float(ledger.get(f.get_instance_id(), 0.0))
				t.check(solid.blows.size() == blows and chip.hits == 1, "riding never spends a second blow")
				hp = limb.hp
				if chip.state == SolidPieces.LODGED:
					limb.linear_velocity += Vector3.BACK * (chip.hold_dv + 2.0)
					solid.step(1.0 / HZ)
				t.eq(limb.hp, hp, "loosening the bone does no damage")
				t.check(chip.state == SolidPieces.LOOSE and chip.part == null, "a knock shakes the same piece out")
				await Kit.steps(self, HZ)
				t.check(solid.blows.size() == blows and chip.hits == 1 and spent == float(ledger.get(f.get_instance_id(), 0.0)), "no second blow when the piece falls")
			var id := f.get_instance_id()
			t.check(marks.has("splinter") and int(flakes.get(id, 0)) in range(1, limit + 1), "actual swept fragments hit within their individual cap")
			t.check(f.alive and float(ledger.get(id, 0.0)) > 0.0 and float(ledger.get(id, 0.0)) <= cap + 0.01, "one total contact budget")
	await Kit.close(self, m)


func test_pyre_water_saves_the_walker_but_life_dusts_it() -> void:
	var m := await lab_match(BOOK.pyre)
	await lane(m, 5.6, 5.0)
	var c := await bone_raised(m, "pyre")
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var at: Vector3 = c.walker.global_position + UP * 0.38
		pairs_of(m).touch("water", "bolt", at)
		t.check(not c.walker.lit and not Fire.is_burning(c.walker), "water quenches the live core")
		if t.check(await until(2 * HZ, func(): return marks.has("march")), "a plain skeleton still walks"):
			pairs_of(m).touch("life", "bolt", c.walker.global_position + UP * 0.69)
			t.check(marks.has("dust") and not is_instance_valid(c.walker), "life removes the summon")
		await Kit.steps(self, HZ)
		t.check(m.court.solid.lodged_on(m.wizard(1).f).is_empty(), "no lodged bone after quenching and dusting")
		t.check(not marks.has("scattered"), "dust leaves no explosive fragments")
	await Kit.close(self, m)


func test_pyre_cover_blocks_its_walk() -> void:
	var m := await lab_match(BOOK.pyre)
	await lane(m, 6.6, 5.0)
	var c := await bone_raised(m, "pyre")
	if is_instance_valid(c):
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.25, 2.64, 7.8)
		shape.shape = box
		wall.add_child(shape)
		m.court.add_child(wall)
		wall.global_position = Vector3(0.0, 1.32, 5.0)
		await Kit.steps(self, 2 * HZ)
		t.check(m.court.solid.lodged_on(m.wizard(1).f).is_empty(), "no pin through cover")
		t.check(is_instance_valid(c.walker) and c.walker.global_position.x < 0.0 and not c.told.has("detonated"), "the body cannot cross a blocking prop")
	await Kit.close(self, m)


func test_pyre_water_deflects_a_live_bolt() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK.pyre, "bolt", m.wizard(1).f.torso.global_position)
	if bone_paid(c, "pyre", "bolt") and t.check(not c.thrown.is_empty(), "a real fireball"):
		var p: SolidPieces.Piece = c.thrown[0]
		var d := p.vel.normalized()
		pairs_of(m).touch("water", "bolt", p.pos + Vector3.BACK * 0.16)
		t.check(c.told.has("deflected") and p.vel.normalized().dot(d) < 0.97, "the moving ball changes heading")
	await Kit.close(self, m)


func test_pyre_two_paid_raises_share_the_real_cap() -> void:
	var m := await lab_match(BOOK.pyre)
	# Keep the first walker on the march while a second spell is drawn.
	# A click during the normal release grace is consumed before drawing.
	await lane(m, 11.6, 5.0)
	var first := await bone_raised(m, "pyre")
	if is_instance_valid(first):
		var ci := m.court.caster
		var events: Dictionary = first.told
		if not t.check(await until(HZ, func(): return ci.can_begin(ci.wand_hand())), "the hand is ready for another real stroke"):
			await Kit.close(self, m)
			return
		var second := await bone_raised(m, "pyre")
		if is_instance_valid(second):
			var slots := 0
			for n: Node in m.court.get_children():
				if n.get_meta(&"raised_by", -1) == m.wizard(0).f.get_instance_id() and not n.is_queued_for_deletion():
					slots += 1
			t.check(slots == Tuning.i("duel.max_summons") and not second._slot(), "no further slot is available to this caster")
			t.check(is_instance_valid(first) and is_instance_valid(first.walker) and first.walker != second.walker, "two independent sources and two bodies, first events %s" % [events.keys()])
	await Kit.close(self, m)


## Isolate the secondary sweep. A long lane keeps the paid walker away
## while two fragments approach the exact same wizard through real cover.
func test_airborne_pyre_shards_stop_at_cover_and_the_ward() -> void:
	var m := await lab_match(BOOK.pyre)
	await lane(m, 11.6, 5.0)
	var c := await bone_raised(m, "pyre")
	if not is_instance_valid(c):
		await Kit.close(self, m)
		return
	var f := m.wizard(1).f
	var empty := f.torso.global_position + UP * 2.0
	var solid := m.court.solid
	var count := solid.pieces.size()
	t.check(solid.embed_spent(c._chip(false), f.torso, empty, Vector3.RIGHT) == null and solid.pieces.size() == count, "an empty point has no physical support")
	var shoot := func():
		c.shards.append({"at":f.torso.global_position + Vector3.LEFT * 1.75 + UP * 0.1,
			"v":Vector3.RIGHT * float(c.cfg.shard_mps), "born":c.age, "hot":true, "phase":0})
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.15, 2.4, 2.4)
	shape.shape = box
	wall.add_child(shape)
	m.court.add_child(wall)
	wall.global_position = f.torso.global_position + Vector3.LEFT
	await Kit.steps(self, 2)
	shoot.call()
	await Kit.steps(self, 18)
	t.check(c.shards.is_empty() and c.flakes.is_empty() and m.court.solid.lodged_on(f).is_empty(), "swept chip dies on the wall before expiry")
	wall.queue_free()
	var ci: CasterInput = m.inputs[1]
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	shoot.call()
	await Kit.steps(self, 30)
	t.check(c.told.has("ward") and c.shards.is_empty() and c.flakes.is_empty(), "a raised pane takes the second fragment")
	t.check(not c._given.has(f.get_instance_id()) and m.court.solid.lodged_on(f).is_empty(), "neither fragment reaches a limb or pays damage")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_only_one_unmerged_wound_can_keep_a_fragment() -> void:
	for scenario in ["merged", "caught", "replaced caster", "replaced target",
			"changed caster", "changed recipient", "wrong limb", "friendly", "immune", "stone", "redirect", "valid"]:
		await _check_receipt(scenario)


func _check_receipt(scenario: String) -> void:
	# Each control gets the same fresh robe, cells and paid cast.
	var m := await lab_match(BOOK.pyre)
	await lane(m, 11.6, 5.0)
	var c := await bone_raised(m, "pyre")
	if not is_instance_valid(c):
		await Kit.close(self, m)
		return
	var f := m.wizard(1).f
	var caster := m.wizard(0).f
	var part := f.torso
	var solid := m.court.solid
	var queue := m.court.hits
	var chip: Dictionary = c._chip(false)
	var strike := func():
		var h: HitEvent = c.strike(f, part, part.global_position, Vector3.RIGHT, 5.0, "fire")
		h.set_meta(&"bone_safe", true)
		c.eats(h, float(c.cfg.pit_m))
		return h
	var wounds := []
	var watch := func(_h: HitEvent, _f: Fighter, _p: VoxelPart, res: Dictionary):
		wounds.append(res.get("injured_part", 0))
	queue.landed.connect(watch)
	var h: HitEvent
	if scenario == "redirect":
		h = c.strike(f, part, f.head.to_global(f.head.ca), Vector3.RIGHT, 2.0, "blades", "cut")
	else:
		h = strike.call()
	solid.after_strike(h, f.head if scenario == "wrong limb" else part, chip)
	match scenario:
		"caught":
			h.set_meta(&"frost_caught", [f.get_instance_id()])
		"replaced caster":
			m.wizard(0).f = f
		"replaced target":
			m.wizard(1).f = caster
		"merged":
			solid.after_strike(strike.call(), part, chip)
		"changed caster":
			h.caster_id = f.slot
		"changed recipient":
			f.slot = caster.slot
		"friendly":
			f.set_meta(&"duel_side", 0)
			f.set_meta(&"duel_players", 4)
		"immune":
			f.untouchable = true
		"stone":
			part.stone = true
			part.stone_hp = 1000.0
			f.stone_n = 1
		"valid":
			solid.after_strike(h, part, chip)
	var before := queue.landed_n
	queue.drain()
	t.eq(queue.landed_n, before + 1, scenario + " resolves only once")
	match scenario:
		"replaced caster":
			m.wizard(0).f = caster
		"replaced target":
			m.wizard(1).f = f
		"changed recipient":
			f.slot = 1
		"friendly":
			f.remove_meta(&"duel_side")
			f.remove_meta(&"duel_players")
		"immune":
			f.untouchable = false
		"stone":
			part.stone = false
			f.stone_n = 0
		"redirect":
			t.eq(wounds.back(), f.head.get_instance_id(), "the cut really went to the head")
		"valid":
			t.eq(wounds.back(), part.get_instance_id(), "the accepted contact injured the torso")
	t.eq(solid.lodged_on(f).size(), 1 if scenario == "valid" else 0, scenario)
	queue.landed.disconnect(watch)
	await Kit.close(self, m)
