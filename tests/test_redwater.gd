extends "res://tests/pair_wave_kit.gd"
## Blood leads. Exercise both the cut that pays for the cast and the wet
## trail under real feet, independently of the driver's spell labels.
const BATCH := ["redwater"]
const Trail := preload("res://scripts/duel/pairs/redwater_prints.gd")


func test_all_eight_redwater_forms_on_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK.redwater), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "all eight Red Water endings")
	await forms_on_a_man(BATCH)


func test_all_redwater_forms_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_redwater_in_the_rival_hand() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node) -> bool:
	if not t.check(c != null and c.ev.stroke != null and c.spec.subject == "blood" and c.spec.payload == "water", "drop then wave through the live pen"):
		return false
	var ex := Grammar.extras(c.spec)
	if not t.check(ex.get("paid_in_blood", false) and is_zero_approx(c.spec.mana_cost) and is_equal_approx(c.ev.mana_before, c.ev.mana_after), "Blood pays instead of mana"):
		return false
	return t.check(c.ev.blood_debt > 0.0 and is_equal_approx(c.ev.blood_debt, float(ex.blood_price)) and is_equal_approx(c.ev.wound_bleed, c.ev.blood_debt * Tuning.f("blood.debt_bleed_per_mana")), "the real forearm pays the grammar's price once")


func _pool(m: DuelMatch) -> Node:
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.redwater, "bolt", f.torso.global_position)
	if not _paid(c):
		return null
	var told: Dictionary = c.told
	if not t.check(await until(2 * HZ, func(): return told.has("puddle")), "the dart leaves water where it strikes"):
		return null
	await Kit.steps(self, HZ / 3)
	if not t.check(is_instance_valid(c) and told.has("pierced") and told.has("paid_off") and c.pool.cells.size() > 30, "a single dart struck and spread on real floor cells"):
		return null
	var at: Vector3 = told.puddle
	t.check(c.wet_at(at) and pairs_of(m).soaked(at), "the puddle counts as wet terrain for other spells")
	f.teleport(at, true)
	await Kit.steps(self, HZ / 6)
	return c


func test_solids_hide_the_tread_and_airborne_feet_stay_clean() -> void:
	var m := await duel()
	var c := await _pool(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var at: Vector3 = c.told.puddle
		var marks := func() -> Array: return c.pool.prints.filter(func(s): return s.id == f.get_instance_id())
		var old: Array = marks.call()
		t.check(not old.is_empty() and c.pool.shoes.has(f.get_instance_id()), "a real grounded sole took the dye")
		me.teleport(at + UP * 1.8 + Vector3.RIGHT * 0.7, true)
		f.teleport(at + Vector3.BACK * 0.7, true)  # move away from LowWall2 before inserting the blocker
		await Kit.steps(self, HZ / 6)
		t.check(not c.pool.shoes.has(me.get_instance_id()), "no stain above the puddle")
		me.teleport(at + Vector3.LEFT * 5.0, true)
		var fresh: Array = marks.call()
		t.check(fresh.size() > old.size(), "moving the feet added new impressions")
		if not fresh.is_empty():
			var mark: Vector3 = fresh.back().at
			var eye := mark - Vector3.RIGHT * 2.6 + UP * 1.35
			t.check(Trail.clear(c, eye, mark), "the mark can be seen across the lane")
			var body := StaticBody3D.new()
			body.collision_layer = VoxelPart.LAYER_WORLD
			body.collision_mask = 0
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.22, 2.4, 1.4)
			shape.shape = box
			body.add_child(shape)
			m.court.add_child(body)
			body.global_position = mark - Vector3.RIGHT * 1.3 + UP * 1.2
			await Kit.steps(self, 3)
			t.check(not Trail.clear(c, eye, mark), "no print through real cover")
		f.teleport(at + Vector3.BACK * 3.6, true)
		await Kit.steps(self, HZ / 6)
		t.check(c.pool.prints.any(func(s): return s.id == f.get_instance_id() and s.at.distance_to(at) > 3.0), "wet shoes carry the stain onto dry floor")
		# A foot can settle again after a teleport. Check each existing print
		# against its own birth, then wait for the last actual step to fade.
		var last_birth: float = c.age
		var life := float(c.cfg.print_s)
		var carry := float(c.cfg.track_s)
		await Kit.steps(self, ceili(life * HZ) + 2)
		t.check(not is_instance_valid(c) or c.pool.prints.all(func(s): return float(s.born) > last_birth),
			"no original impression outlives its own timer")
		t.check(await until(ceili((carry + 0.2) * HZ), func(): return not is_instance_valid(c) or c.pool.prints.is_empty()),
			"no new prints after the dye dries and the last impression expires")
	await Kit.close(self, m)


func test_an_arc_is_spent_once_and_ice_then_fire_remove_the_channel() -> void:
	var m := await duel()
	var c := await _pool(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var at: Vector3 = c.told.puddle
		var before := float(c._given.get(f.get_instance_id(), 0.0))
		var bolts := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
			if who == f and h.school == "lightning":
				bolts.append(h.caster_id))
		for i in 2:
			pairs_of(m).touch("lightning", "", at, 0.0, Vector3.INF, null, 0)
		var spent := float(c._given.get(f.get_instance_id(), 0.0))
		t.check(c.told.get("shocked") == f and spent > before and spent <= c.budget, "the dart left a bounded share for conduction")
		t.check(is_equal_approx(spent - before, c.budget * float(c.cfg.arc_k)), "one conducting share even after a second spark")
		await Kit.steps(self, 3)
		t.eq(bolts, [0], "one real shock from the lightning seat")
		pairs_of(m).touch("ice", "", at)
		t.check(not c.wet_at(at) and c.ice != null and c.ice.has(at), "the connected water is now an ice floor")
		pairs_of(m).touch("fire", "burn", at)
		t.check(c.told.has("melted") and (c.ice == null or not c.ice.has(at)), "fire melts the real ice")
	await Kit.close(self, m)


func test_fire_drains_the_stain_and_life_closes_the_casting_arm() -> void:
	var m := await duel()
	var c := await _pool(m)
	if is_instance_valid(c):
		var at: Vector3 = c.told.puddle
		var n: int = c.pool.cells.size()
		pairs_of(m).touch("fire", "burn", at)
		t.check(not c.wet_at(at) and c.told.has("dried") and c.pool.cells.size() < n, "the fire burned out the contacted cells")
		var p: VoxelPart = c.source.arm[CastBody.side_of(c.ev.hand)].fore
		var saved := p.bleed
		var price: float = m.casters[0].pool.blood_debt_total
		pairs_of(m).touch("life", "", p.global_position)
		t.check(saved > 0.0 and p.bleed < saved and is_equal_approx(float(c.told.get("sealed", 0.0)), saved - p.bleed), "Life stopped the casting wound")
		p.bleed += 0.25
		var other := p.bleed
		pairs_of(m).touch("life", "", p.global_position)
		t.check(is_equal_approx(p.bleed, other) and is_equal_approx(price, m.casters[0].pool.blood_debt_total), "no second clot or refund")
	await Kit.close(self, m)


func test_the_ray_pays_blood_only_while_held() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.redwater, "beam", f.torso.global_position)
	if _paid(c):
		var ex := Grammar.extras(c.spec)
		var rate := float(ex.get("beam_blood_per_s", 0.0))
		var pool: ManaPool = m.casters[0].pool
		var before := pool.blood_debt_total
		var ticks := roundi(HZ * 0.25)
		t.check(rate > 0.0 and is_zero_approx(float(ex.beam_mana_per_s)), "the grammar quotes a blood channel")
		await Kit.steps(self, ticks)
		var extra := pool.blood_debt_total - before
		t.check(extra > 0.0 and absf(extra - rate * ticks / HZ) <= rate * 2.1 / HZ, "one channel price per held second")
		t.check(is_instance_valid(c) and c.pool.cells.size() > 20, "the stream leaves a strip of wet floor")
		m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.steps(self, 2)
		var end_price := pool.blood_debt_total
		await Kit.steps(self, 10)
		t.check(is_equal_approx(end_price, pool.blood_debt_total), "no lingering charge after release")
	await Kit.close(self, m)


func test_ward_turns_the_dart_without_a_splash() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.redwater)
	if _paid(c):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("puddle") and not told.has("paid_off"), "the pane stops both injury and stain")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_redwater_pierces_a_moving_beast() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var whole: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.redwater)
	if _paid(c):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("paid_off") and told.has("pierced")), "a paid thorn reached the beast")
		t.check(await until(2 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < whole), "the beast lost real cells")
	await shut(d)


func test_the_rival_spares_its_casting_arm() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the rival knows its book"):
		m.bot.set_physics_process(false)
		var w := m.wizard(1)
		var me := BotEyes.self_state(w, m.casters[1])
		var seen := {"slot": 0, "pos": m.wizard(0).f.torso.global_position, "vel": Vector3.RIGHT * 4.6,
			"airborne": false, "down": false, "drawing": false, "ward": false}
		var chooses := func() -> bool: return m.bot._pairs.reasons(me, seen).any(func(r): return r.pair == "blood+water")
		t.check(chooses.call(), "a healthy rival stains the runner")
		seen.ward = true
		t.check(not chooses.call(), "the Ward deters the dart")
		seen.ward = false
		var fore: VoxelPart = w.f.arm[CastBody.side_of(m.inputs[1].wand_hand())].fore
		fore.bleed = 0.55
		t.check(not chooses.call(), "avoid opening a second cut on the wand arm")
		fore.bleed = 0.0
		w.f.blood = 25.0
		t.check(not chooses.call(), "avoid draining a low blood reserve")
	await Kit.close(self, m)
