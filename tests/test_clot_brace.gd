extends "res://tests/pair_wave_kit.gd"
## Draw the second spell while the rune waits. Fire at the joint the
## step actually locked, so the whole contest uses the normal clocks.
const Cuff := preload("res://scripts/duel/pairs/clot_cuff.gd")


func _contest(m: DuelMatch, id: String, braced: bool) -> void:
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	var clot := {}
	if braced:
		f.teleport(at + Vector3.FORWARD * 4.4, true)
		var rune := await cast_pair(m, BOOK.clot, "rune", at)
		if not t.check(is_instance_valid(rune) and rune.spec.form == "rune" and not rune.trap.is_empty()
				and rune.ev.stroke != null and rune.ev.blood_debt > 0.0 and rune.ev.wound_bleed > 0.0
				and is_equal_approx(rune.ev.mana_before, rune.ev.mana_after), "Clot costs a real casting wound"):
			return
		at = rune.trap.at
		clot = rune.told
		await Kit.steps(self, HZ)
	var caster: Caster = m.casters[0]
	await draw_until(m.court, caster, BOOK[id], "bolt", func(first: int) -> Stroke:
		return pair_stroke(m, BOOK[id], "bolt", 0.23, first))
	if not t.check(caster.charge != null, id + " waits at the wand"):
		return
	var ev: CastEvent = caster.charge.ev
	if not t.check(ev.stroke != null and ev.mana_after < ev.mana_before, id + " costs mana"):
		return
	var shin: VoxelPart = f.by_name.shinR
	if braced:
		f.teleport(at, true)
		if not t.check(await until(HZ / 2, func(): return clot.has("locked")), "a real step springs Clot"):
			return
		shin = clot.locked
	# Let the step and the dart's own shallow cut settle before measuring.
	await Kit.steps(self, 42)
	if not t.check(shin in RuneTrap.shins_of(f) and shin.fracture == 0 and shin.has_meta(Cuff.MARK) == braced,
			"a sound shin with the intended protection"):
		return
	var whole := shin.alive_count
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary) -> void:
		if body == f and h.get_meta(&"pair", "") == ev.spec.subject + "+" + ev.spec.payload:
			hits.append({"kind": h.kind, "p": p, "absorbed": res.get("clot", false), "cells": p.alive_count,
				"cuffed": p.has_meta(Cuff.MARK), "frame": Engine.get_physics_frames()}))
	var aim := shin.global_position.lerp(shin.to_global(shin.ca), 0.85 if braced else 0.22)
	if not t.check(caster.fire({"point": aim}), "release at the upper shin"):
		return
	var cast: Node = pairs_of(m).last
	if not t.check(is_instance_valid(cast) and cast.ev == ev and cast.thrown.size() == 1, id + " has a swept projectile"):
		return
	var told: Dictionary = cast.told
	var n := 2 if id == "cleaver" else 1
	if not t.check(await until(2 * HZ, func(): return hits.size() >= n), id + " reached the target"):
		return
	await Kit.steps(self, 5)
	t.eq(hits.size(), n, "no extra contact from the stone")
	if n == 2:
		var edge: Dictionary = hits[0]
		t.check(edge.p == shin and edge.kind == "cut" and not edge.absorbed and edge.cuffed
				and edge.frame < hits[1].frame, "the edge lands first and leaves the brace in place")
		whole = edge.cells
	var back: Dictionary = hits[n - 1]
	t.check(back.p == shin and back.kind == "blunt" and back.absorbed == braced, id + " strikes that same shin")
	if braced:
		t.check(clot.has("knocked") and not back.cuffed and not shin.has_meta(Cuff.MARK), "the knock frees the joint")
		t.eq(shin.alive_count, whole, "the blunt component removes no voxels")
		t.check(shin.fracture == 0 and not shin.severed and not told.has("cracked") and not told.has("broken"),
			"the spent knock cannot crack bone")
	else:
		t.check(told.has("cracked") and shin.fracture > 0, "an unprotected shin still cracks")


func test_quarry_knocks_off_the_cuff_without_cracking_the_shin() -> void:
	var m := await duel()
	await _contest(m, "quarry", true)
	await Kit.close(self, m)


func test_quarry_still_cracks_an_unprotected_shin() -> void:
	var m := await duel()
	await _contest(m, "quarry", false)
	await Kit.close(self, m)


func test_cleaver_edge_bites_but_the_cuff_takes_the_back() -> void:
	var m := await duel()
	await _contest(m, "cleaver", true)
	await Kit.close(self, m)
