extends "res://tests/aperture_kit.gd"
const ID := "red_lens"
const ORDER := "size+blood"
const OWNER := &"ar_red_lens"
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")


func _cut(p: VoxelPart, way := Vector3.LEFT) -> void:
	var n := p.global_basis.inverse() * way
	p.bleed = 1.25
	p.open_wound(n * p.half_ext, n, false)


func _extra(p: VoxelPart) -> float:
	return p.bleed_step(0.0, 0.0, 0.0, 0.0, 0.0) - p.bleed - p.artery


func test_range_changes_partition_only_and_glyph_swaps_ends() -> void:
	for back: bool in [false, true]:
		for far: bool in [false, true]:
			var m := await lab_match(BOOK[ID])
			await lane(m, 10.61 if far else 3.0, 5.0)
			var f := m.wizard(1).f
			var hits := gravity_hits(m, f, ORDER)
			var at := f.torso.global_position
			var c := await small_cast(m, ID, at) if back else await cast_pair(m, BOOK[ID], "bolt", at)
			if windy_paid(c, ID, "bolt"):
				var parts := [f.by_name.shinL, f.by_name.shinR, f.by_name.thighL, f.by_name.thighR]
				for p: VoxelPart in parts:
					_cut(p)
				_cut(f.head, Vector3.RIGHT)
				var notes: Dictionary = c.told
				t.eq(c.reverse, back, "recognised polarity")
				if t.check(await until(HZ, func(): return notes.has("pressure")), "physical flight arrived"):
					var total := 0.0
					var count := 0
					var n := 4 if far != back else 1
					for p: VoxelPart in parts:
						var delta := _extra(p)
						if delta > 0.001:
							count += 1
							total += delta
							t.check(absf(delta - 0.30 / n) < 0.0001, "equal live shares")
					print("RED RANGE ", [back, far, notes.scale_hit, count, total])
					t.eq(count, n, "distance and polarity select live local cuts")
					t.check(absf(total - 0.30) < 0.0001 and is_zero_approx(_extra(f.head)), "fixed budget, back protected")
					t.eq(hits.size(), 1, "one physical contact")
					await Kit.steps(self, HZ * 3)
					t.check(parts.all(func(p): return not p.has_meta(OWNER)), "expiry removes every lease")
			await Kit.close(self, m)


func test_actual_turn_hides_the_same_cut() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 9.7, 5.0)
	var f := m.wizard(1).f
	await Kit.steps(self, HZ)
	var p: VoxelPart = f.by_name.thighL
	_cut(p)
	var local: Vector3 = p.get_meta(&"wind_cut").normal
	var stamp: int = p.get_meta(&"life_cut_order")
	aim_at(m, f.torso.global_position + Vector3.RIGHT * 6.0, 1)
	t.check(await until(2 * HZ, func(): return (p.global_basis * local).dot(Vector3.RIGHT) > 0.55), "defender physically turned")
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ, func(): return notes.has("pressure")), "lens landed")
		t.check(p.get_meta(&"life_cut_order") == stamp and p.bleed > 0.0 and (p.global_basis * local).dot(Vector3.RIGHT) > 0.0, "same cut faces away at impact")
		t.check(not notes.has("threads") and not notes.has("shallow") and is_zero_approx(_extra(p)), "hidden side protected")
	await Kit.close(self, m)


func test_life_new_cut_and_retirement() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 10.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var a: VoxelPart = f.by_name.shinL
		var b: VoxelPart = f.by_name.shinR
		var p: VoxelPart = f.by_name.thighL
		for limb: VoxelPart in [a, b, p]:
			_cut(limb)
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.get("threads") == 3), "three open threads"):
			t.check(Suture.close(a) and is_zero_approx(_extra(a)), "Life closes one immediately")
			_cut(b)
			await Kit.steps(self, 3)
			t.check(not a.has_meta(OWNER) and not b.has_meta(OWNER) and absf(_extra(p) - 0.1) < 0.0001, "no transfer or reallocation")
			pairs_of(m).touch("life", "bolt", p.global_position)
			t.check(notes.has("released") and not p.has_meta(OWNER) and is_zero_approx(_extra(p)), "Life contact cuts the remaining thread")
	await Kit.close(self, m)


func test_shallow_and_refused() -> void:
	for deny: bool in [false, true]:
		var m := await lab_match(BOOK[ID])
		await lane(m, 9.9, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			var pending: Dictionary = c._measure_hits.waiting
			var swept := []
			m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary):
				if hit.get("fighter") == f and piece.caster == m.wizard(0).f and pending.size() == 1:
					swept.append(pending.keys()[0])
					f.untouchable = deny)
			await Kit.steps(self, HZ)
			f.untouchable = false
			t.check(swept.size() == 1 and hits.size() == 1 and swept[0] == hits[0].h, "one swept queue receipt")
			t.check(notes.has("shallow") != deny and notes.has("pressure") != deny and not notes.has("threads"), "one shallow hit only after acceptance")
			if deny:
				t.check(not notes.has("flinch") and not Suture.has_wound(f), "refused hit cannot debit or control")
			else:
				t.check(Suture.wounds(f).size() == 1 and notes.shallow.bleed > 0.0, "one live shallow cut")
		await Kit.close(self, m)


func test_sustained_ray() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 6.2, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if windy_paid(c, ID, "beam"):
		var notes: Dictionary = c.told
		var spent: Dictionary = c._given
		var budget: float = c.budget
		var used: Dictionary = c.used
		for i in HZ:
			aim_at(m, f.torso.global_position)
			await get_tree().physics_frame
		m.court.caster.unpress(m.court.caster.wand_hand())
		t.check(hits.size() >= 2 and notes.has("sustain"), "held ray earns further contacts")
		t.check(used.size() == 1 and spent[f.get_instance_id()] <= budget + 0.001, "one control and finite impulse")
		await Kit.steps(self, 6)
		var n := hits.size()
		await Kit.steps(self, HZ / 2)
		t.eq(hits.size(), n, "release stops pulses")
	await Kit.close(self, m)


func test_retirement_drops_a_live_thread_without_healing_or_reopening() -> void:
	var m := await duel()
	await lane(m, 9.7, 5.0)
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.shinR
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		_cut(p)
		if t.check(await until(HZ, func(): return p.has_meta(OWNER)), "attached"):
			var flow := p.bleed
			var blocks := []
			c.paint(blocks)
			t.check(blocks.size() > 40 and blocks.all(func(v): return v[0].is_finite() and v[1] > 0.0), "live glass and thread geometry")
			c.retire()
			t.check(not p.has_meta(OWNER) and p.bleed == flow and is_zero_approx(_extra(p)), "retirement restores only the natural rate")
			t.check(c.threads.is_empty() and c._measure_hits.waiting.is_empty() and not m.court.hits.landed.is_connected(c._measure_reply), "no observer or stale receipt")
	await Kit.close(self, m)


func test_guardian_keeps_its_mount_and_immunity() -> void:
	var d := await room("pot_heart")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, ID, "bolt")
	var c := await cast_at(d, a, BOOK[ID])
	if _paid_sweep(w, d.caster, c, "guardian"):
		var notes: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return _sweep_loss(w, a)), "guardian takes its own measured chip")
		t.check(a.boss and a.alive and not notes.has("flinch") and not notes.has("threads") and not notes.has("shallow"), "boss has no extra stagger or human blood drain")
	await shut(d)
