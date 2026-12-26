extends "res://tests/pair_wave_kit.gd"
## One body blow, then a shallow travelling annulus. Only a real metal
## contact lights a robe, and only where the weave is present and dry.
const BATCH := ["flint"]


func test_all_eight_forms_on_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK.flint), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Flint forms")
	await forms_on_a_man(BATCH)


func test_moving_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_from_the_opposite_seat() -> void:
	await from_the_other_seat(BATCH)


func test_noisy_first_pass() -> void:
	await noisy_bolts(BATCH)


func test_the_live_bot_uses_the_ring_on_the_ground() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 7.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot has a book"):
		m.bot.set_physics_process(false)
		var me := {"pos": m.wizard(1).f.torso.global_position, "mana": 100.0, "down": false}
		var seen := {"slot": 0, "pos": m.wizard(0).f.torso.global_position, "vel": Vector3.ZERO,
			"airborne": false, "down": false, "drawing": false, "ward": false}
		var form := func(extra: Dictionary) -> String:
			for r: Dictionary in m.bot._pairs.reasons(me, seen.merged(extra, true)):
				if r.pair == "earth+blades":
					return r.form
			return ""
		t.eq(form.call({}), "bolt", "a stationary target in the clear")
		t.eq(form.call({"pos": me.pos + Vector3.LEFT * 2.0}), "burst", "hit the boots nearby")
		t.eq(form.call({"ward": true}), "", "hold fire against a Ward")
		t.eq(form.call({"airborne": true}), "", "do not aim at empty ground")
	await Kit.close(self, m)


func test_one_core_then_low_blades_at_a_real_contact() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, fighter: Fighter, p: VoxelPart, _r: Dictionary) -> void:
		if fighter == f and h.get_meta(&"pair", "") == "earth+blades":
			blows.append([h, p.part_name]))
	var c := await cast_pair(m, BOOK.flint, "bolt", f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1 and c.waves.is_empty(), "a single intact rock"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ, func(): return told.has("ring")), "a real impact broke it"):
			t.check(told.has("crater"), "the first contact is blunt")
			var front: Dictionary = c.waves[0]
			t.check(front.axis.size() == int(c.cfg.chip_n), "a complete sweep")
			var opposed := 0
			for i in range(front.axis.size() >> 1):
				if front.axis[i].dot(front.axis[i + (front.axis.size() >> 1)]) < -0.98:
					opposed += 1
			t.check(opposed >= int(c.cfg.chip_n) / 3, "chips out ahead and behind")
			await Kit.steps(self, 12)
			var art := []
			c.paint(art)
			var spread := 0.0
			var top := 0.0
			for voxel: Array in art:
				var offset: Vector3 = voxel[0] - front.foot
				top = maxf(top, offset.y)
				spread = maxf(spread, offset.slide(UP).length())
			t.check(art.size() > 150 and spread > 0.85 and top < 0.51, "actual flint geometry spreads at boot height")
			await Kit.steps(self, HZ / 2)
			t.check(told.has("skim") and not told.has("lit"), "a shallow follow-up with no free fire on flesh")
			var blunt := 0
			var cuts := 0
			var spent := 0.0
			for row: Array in blows:
				var h: HitEvent = row[0]
				spent += h.momentum()
				if h.kind == "blunt":
					blunt += 1
				elif h.kind == "cut":
					cuts += 1
					t.check(row[1] in ["shinL", "shinR"], "the low chip reached the greave")
					var cm := float(h.get_meta(&"depth_k")) * 30.0 * f.S
					t.check(not h.can_sever and h.has_meta(&"bone_safe") and cm <= float(Tuning.arr("blades.cut_depth_cm")[0]) + 0.001, "no deep stage")
			t.check(blunt == 1 and cuts == 1 and spent > 0.0 and spent <= budget + 0.01, "one rock, one chip and one budget")
	await Kit.close(self, m)


func test_air_turns_the_core_and_ward_stops_the_whole_cast() -> void:
	for ward: bool in [false, true]:
		var m := await plain({"book": wide()})
		await lane(m, 6.0)
		var ci := m.court.caster
		if ward:
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 20)
		var c := await rival_casts(m, BOOK.flint)
		if t.check(c != null and not c.thrown.is_empty(), "a travelling Flint"):
			var told: Dictionary = c.told
			if not ward:
				var p: SolidPieces.Piece = c.thrown[0]
				var before := p.vel.normalized()
				pairs_of(m).touch("air", "gust", p.pos + UP * 3.0)
				t.check(not told.has("deflected"), "a missed gust")
				pairs_of(m).touch("air", "gust", p.pos)
				t.check(told.has("deflected") and p.vel.normalized().dot(before) < 0.91, "air bends its flight")
			await Kit.steps(self, HZ)
			if ward:
				t.check(told.has("ward") and not told.has("ring"), "the shield catches the intact core")
			t.check(not told.has("paid_off"), "no free follow-up")
		if ward:
			ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_cover_and_a_jump_escape_the_low_sweep() -> void:
	for wall: bool in [true, false]:
		var m := await plain()
		await lane(m, 1.5)
		var f := m.wizard(1).f
		if wall:
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.22, 0.96, 3.6)
			Breakable.make(m.court, "ac_low_wall", "stone", foot_of(f) - Vector3.RIGHT, 0.0, shape, UP * 0.48, [], {}, false)
			await Kit.steps(self, 3)
		var c := await cast_pair(m, BOOK.flint, "burst", f.torso.global_position)
		if t.check(c != null and not c.waves.is_empty(), "a moving low ring"):
			var told: Dictionary = c.told
			if not wall:
				f.teleport(foot_of(f) + UP * 1.25, true)
			await Kit.steps(self, HZ / 2)
			t.check(not wall or told.has("stopped"), "the wall really intercepted chips")
			t.check(not told.has("skim") and not told.has("paid_off"), "the shielded or airborne wizard was untouched")
		await Kit.close(self, m)


func test_metal_bound_wall_only_loses_the_block_that_was_struck() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.flint, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 2.0)
	if t.check(c != null and c.blocks.size() >= 3, "a solid segmented wall"):
		var count: int = c.blocks.size()
		var centre: Vector3 = c.blocks[count >> 1].body.global_position
		var slug := stone_at(m, centre, "metal")
		t.check(slug != null, "the rival fires a metal slug")
		if t.check(await until(HZ, func(): return c.told.has("striker")), "metal reached a wall slab"):
			t.check(c.blocks.size() == count - 1 and c.told.has("ring") and c.told.has("sparks"), "one opening, chips and sparks")
	await Kit.close(self, m)


func test_real_greaves_throw_sparks_but_wet_cloth_will_not_light() -> void:
	for wet: bool in [false, true]:
		var m := await plain()
		await lane(m, 1.5)
		var f := m.wizard(1).f
		f.set_armor_pieces(["greaves"])
		t.check(f.armor_cells(["shinL", "shinR"]).on > 0, "live bronze greaves")
		var c := await cast_pair(m, BOOK.flint, "burst", f.torso.global_position)
		if t.check(c != null and not c.waves.is_empty(), "a low ring on its way"):
			var told: Dictionary = c.told
			if wet:
				for part: VoxelPart in RuneTrap.shins_of(f):
					ClothLayer.soak(f, part, part.global_position, 2.0)
			if t.check(await until(HZ, func(): return told.has("sparks")), "a chip struck surviving metal"):
				t.check(told.has("skim"), "armour contact happened on the running wave")
				t.eq(told.has("lit"), not wet, "dry cloth only")
				t.eq(ClothLayer.burning(f), not wet, "the real cloth fire agrees")
				if not wet and told.has("lit"):
					var p: VoxelPart = told.lit
					pairs_of(m).touch("water", "splash", p.global_position)
					t.check(told.has("doused") and not ClothLayer.burning(f), "douse an existing spark fire")
		await Kit.close(self, m)
