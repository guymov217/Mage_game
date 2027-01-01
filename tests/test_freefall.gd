extends "res://tests/pair_wave_kit.gd"
const BATCH := ["freefall"]
const BrokenLeg := preload("res://scripts/fighter/broken_leg.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")


func test_all_eight_freefall_endings() -> void:
	t.eq(Pairs.forms_of(BOOK.freefall), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "anchor then stairs")
	await forms_on_a_man(BATCH)


func test_freefall_on_a_moving_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_freefall_from_the_other_hand() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.spec.subject == "gravity" and c.spec.payload == "space"
		and c.spec.form == form and c.ev.mana_after < c.ev.mana_before, "one paid " + form)


func _loop(m: DuelMatch) -> Node:
	await lane(m, 5.4)
	var c := await cast_pair(m, BOOK.freefall, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(c.wells.size() == 1 and not c.wells[0].open, "one fixed warning on the floor"):
		return c
	return null


func test_one_payment_four_falls_one_landing() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var hits := []
	var speeds := []
	pairs_of(m).said.connect(func(owner: Node, event: String) -> void:
		if event == "exit_speed":
			speeds.append(owner.told.exit_speed))
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "gravity+space":
			hits.append(h.momentum()))
	var c := await _loop(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		var J: float = c.budget
		var high := f.torso.global_position.y
		var open_at: float = c.wells[0].due
		t.check(is_equal_approx(open_at, Tuning.f("combo.gravity_drop_delay_s")), "a full warning")
		await Kit.steps(self, 35)
		# (The rings of cubes are gone: the warning is the floor itself, cracked and not yet open, with its other mouth overhead.)
		var hole: Node3D = c.wells[0].hole
		t.check(is_instance_valid(hole) and not hole.is_torn() and hole.clock > 0.2 and absf(hole.shift.y - c.height) < 0.001 and not told.has("passes"), "the floor strains during the warning")
		if t.check(await until(HZ, func(): return told.has("passes")), "first bodily pass"):
			t.check(f.torso.global_position.y > high + 1.5 and hits.is_empty(), "the real torso goes up before any injury")
			t.check(not RuneTrap.claim_control(f, 0.1), "no second hold on a falling fighter")
			t.check(await until(2 * HZ, func(): return told.has("landed")), "the floor closed")
			await Kit.steps(self, HZ / 2)
			# (Four falls, each entered faster than the last, and the floor meets the whole of it.)
			t.check(speeds.size() == int(c.cfg.body_passes), "every fall is counted")
			for i in range(1, speeds.size()):
				t.check(speeds[i] > speeds[i - 1], "momentum carries through mouth %d" % (i + 1))
			t.check(told.get("landed", 0.0) >= speeds[-1] and told.get("landed", 0.0) > 12.0, "nothing brakes him before the stone")
			# (The one landing is shared between what he lands on, and a slab may brush him on the way: never above the cast's budget.)
			t.check(f.alive and hits.size() >= 1 and hits.size() <= 6 and hits.reduce(func(a, b): return a + b, 0.0) <= J + 0.01, "one surviving victim and one bounded impact")
			t.check(String(told.get("landed_on", "")).begins_with("shin"), "the boot he stands on takes it first")
			t.check(not f.has_meta(&"freefall_first") and not f.has_meta(&"passage_y"), "no airborne dash and no held eye left over")
	await Kit.close(self, m)


# ------------------------------------------------------------------------------------------------ the leg (Guy, 31 Dec: "yes, let it break a leg")

func _bones(f: Fighter) -> Array:
	return f.parts.filter(func(p): return is_instance_valid(p) and p.fracture > 0).map(func(p): return String(p.part_name))


func _side(told: Dictionary) -> String:
	return String(told.get("leg_broken", "?")).right(1)


func _off(f: Fighter) -> Array:
	return f.parts.filter(func(p): return is_instance_valid(p) and (p.severed or p.missing or p.hanging)).map(func(p): return String(p.part_name))


## The spell in this form on the man across the lane, until he has landed and lies still: what the cast told.
func _drops(m: DuelMatch, form := "bolt") -> Dictionary:
	m.casters[0].pool.mana = Tuning.f("mana.max")
	var c := await cast_pair(m, BOOK.freefall, form, m.wizard(1).f.torso.global_position)
	if not _paid(c, form):
		return {}
	var told: Dictionary = c.told
	await until(4 * HZ, func(): return told.has("landed"))
	await Kit.steps(self, HZ / 2)
	return told


func test_the_whole_fall_breaks_one_leg_and_he_limps_on_it() -> void:
	var m0 := await duel({"seed": 3})
	await lane(m0, 5.4)
	var pace := await _pace(m0, 1.5)
	await Kit.close(self, m0)
	for seed_: int in [3, 11, 28, 45]:
		var form: String = {28: "beam", 45: "rune"}.get(seed_, "bolt")
		var m := await duel({"seed": seed_, "round_s": 200.0, "final_test_at_s": 190.0})
		await lane(m, 5.4)
		_clear_bells(m)
		var f := m.wizard(1).f
		var what := "%s, seed %d" % [form, seed_]
		var told := await _drops(m, form)
		if told.is_empty():
			await Kit.close(self, m)
			continue
		var bones := _bones(f)
		t.check(told.get("passes", 0) == 4 and told.get("landed", 0.0) > 14.0, what + ": a whole fall at full speed (%s, %s)" % [told.get("passes"), told.get("landed")])
		t.check(bones.size() == 1 and bones[0] == told.get("landed_on", "") and f.leg_broken(_side(told)), what + ": one leg, the one he landed on (%s, %s)" % [bones, told.get("landed_on")])
		t.check(BrokenLeg.broken(f).size() == 1, what + ": never both")
		t.check(_off(f).is_empty() and f.alive, what + ": it stays on him")
		var p: VoxelPart = f.by_name.get(bones[0] if not bones.is_empty() else "shinL")
		t.check(not p.kink.is_empty() and float(p.kink[5]) > 0.5 and p.bleed > 0.5, what + ": bent where it broke, and it bleeds")
		var up := await until(6 * HZ, func(): return f.state == "stand")
		if t.check(up and f.can_stand(), what + ": he gets up on the other"):
			await Kit.steps(self, HZ)
			t.check(f.lame == _side(told), what + ": lame on that side")
			var limp := await _pace(m, 4.0)
			t.check(f.state == "stand" and limp.mps > 0.12 * pace.mps and limp.mps < 0.36 * pace.mps, what + ": he limps, as slow as one leg makes him (%.2f m/s of %.2f)" % [limp.mps, pace.mps])
			t.check(limp.over > pace.over + 0.12 and limp.dips >= 2, what + ": his body goes over on that side at every step (%.2f rad, %d times)" % [limp.over, limp.dips])
			# (Sideways and back he gets off the spot too: no slower than a third less than ahead, sideways.)
			if seed_ == 3:
				var beside := await _pace(m, 3.0, Vector2(1, 0))
				var back := await _pace(m, 3.0, Vector2(0, -1))
				print("LIMP ahead %.2f sideways %.2f back %.2f of %.2f m/s" % [limp.mps, beside.mps, back.mps, pace.mps])
				t.check(beside.mps > 0.2 * pace.mps and beside.mps < 0.5 * pace.mps and back.mps > 0.14 * pace.mps and back.mps < 0.4 * pace.mps, what + ": sideways and back too (%.2f, %.2f)" % [beside.mps, back.mps])
			# (What mends a bone mends this one, and the limp is gone with it.)
			f._unbreak(p)
			await Kit.steps(self, HZ / 2)
			t.check(f.lame == "" and not f.leg_broken(_side(told)), what + ": healed, he walks")
		await Kit.close(self, m)


## (The bells on the floor of the court are as high as a knee: he climbed one on his way, and his pace was the climb's.)
func _clear_bells(m: DuelMatch) -> void:
	for n in m.court.find_children("CourtBell*", "", true, false):
		n.queue_free()


## He walks at the other for so long: his speed over the last 2.5 s (stepping up out of the gap in the paving he may catch himself with one quick step), how far his trunk goes over to the lame side (either side while he has none), how often.
func _pace(m: DuelMatch, seconds: float, axis := Vector2(0, 1)) -> Dictionary:
	var f := m.wizard(1).f
	var from := f.torso.global_position
	m.inputs[1].move_axis = axis
	var over := 0.0
	var dips := 0
	var was := false
	for i in int(seconds * HZ):
		await Kit.steps(self, 1)
		if i < int(maxf(0.5, seconds - 2.5) * HZ):
			from = f.torso.global_position
		if i < HZ / 2:
			continue
		var left := PD.quat_of(f.torso) * Vector3.RIGHT
		var k := -left.y if f.lame == "L" else (left.y if f.lame == "R" else absf(left.y))
		over = maxf(over, k)
		if (k > 0.1) != was:
			was = k > 0.1
			dips += int(was)
	m.inputs[1].move_axis = Vector2.ZERO
	var gone := (f.torso.global_position - from).slide(UP).length() / minf(seconds - 0.5, 2.5)
	await Kit.steps(self, HZ / 2)
	return {"mps": gone, "over": over, "dips": dips}


func test_a_soft_landing_breaks_nothing() -> void:
	for how: String in ["lift", "wall", "short"]:
		var m := await duel({"seed": 9})
		await lane(m, 5.4)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.freefall, "wall" if how == "short" else "bolt", f.torso.global_position)
		if _paid(c, "wall" if how == "short" else "bolt"):
			var told: Dictionary = c.told
			if how == "lift":
				pairs_of(m).touch("levitation", "push", told.marker)
			elif how == "wall":
				var s := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(0.3, 5.0, 1.6)
				shape.shape = box
				s.add_child(shape)
				s.collision_layer = VoxelPart.LAYER_WORLD
				m.court.add_child(s)
				s.global_position = f.torso.global_position + Vector3(0.42, 1.6, 0.0)
			await until(4 * HZ, func(): return told.has("landed"))
			await Kit.steps(self, HZ)
			t.check(told.has("landed"), how + ": he comes down (%s)" % str(told.keys()))
			t.check(told.get("passes", 0) < 4, how + ": not the whole fall (%s)" % told.get("passes", 0))
			t.check(_bones(f).is_empty() and not told.has("leg_broken"), how + ": no bone (%s)" % str(_bones(f)))
			t.check(_off(f).is_empty(), how + ": all of him is there")
		await Kit.close(self, m)


func test_a_second_fall_breaks_no_second_leg_and_takes_none_off() -> void:
	var m := await duel({"seed": 5, "round_s": 200.0, "final_test_at_s": 190.0})
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var first := await _drops(m)
	var bones := _bones(f)
	t.check(bones.size() == 1, "one broken by the first (%s)" % str(bones))
	for n in 2:
		if not await until(8 * HZ, func(): return f.state == "stand"):
			break
		# (On whole floor again: on the rim of the hole the first fall broke, the slabs may not lie even enough to open, and he is only jolted.)
		await lane(m, 5.4, [5.7, -5.7][n])
		await Kit.steps(self, HZ)
		var again := await _drops(m)
		t.check(again.get("passes", 0) == 4 and again.get("landed", 0.0) > 14.0, "again the whole fall (%s)" % str(again))
		t.check(_bones(f) == bones and not again.has("leg_broken") and again.has("leg_held"), "and no other bone (%s)" % str(_bones(f)))
		t.check(_off(f).is_empty(), "nor does the broken one come off (%s)" % str(_off(f)))
	t.check(first.has("leg_broken"), "the first said which")
	await Kit.close(self, m)


## With one leg already too hurt to carry him, the fall lames him no further: he is not put down for the rest of the round.
func test_it_never_leaves_him_unable_to_stand() -> void:
	var m := await duel({"seed": 5})
	await lane(m, 5.4)
	var f := m.wizard(1).f
	for n: String in ["shinL", "shinR"]:
		(f.by_name[n] as VoxelPart).hp = 58.0
	var told := await _drops(m)
	t.check(told.get("passes", 0) == 4 and _bones(f).is_empty() and told.has("leg_held"), "nothing breaks (%s)" % str(told.keys()))
	t.check(f.can_stand(), "and he can still stand")
	await Kit.close(self, m)


func test_a_guest_sees_the_same_leg_broken_and_bent() -> void:
	var m := await duel({"seed": 7})
	await lane(m, 5.4)
	var pose := Pose.new()
	var told := await _drops(m)
	var f := m.wizard(1).f
	var side := _side(told)
	var p: VoxelPart = f.by_name.get("shin" + side)
	if not t.check(p != null and f.leg_broken(side), "broken on the host"):
		await Kit.close(self, m)
		return
	var snap := pose.capture(m)
	var bent: Array = p.kink.duplicate()
	var half: float = p.half_ext[int(bent[0])]
	await Kit.close(self, m)
	m = await duel({"seed": 7})
	var remote := Pose.new()
	remote.freeze(m, 0)
	var g := m.wizard(1).f
	var q: VoxelPart = g.by_name["shin" + side]
	var seen := BrokenLeg.seen
	snap.round = m.round_i
	t.check(remote.apply(m, snap) and remote.apply(m, snap), "the frame is taken")
	t.check(g.leg_broken(side) and BrokenLeg.broken(g).size() == 1 and q.fracture == 3, "the same leg, and only that one")
	t.check(not q.kink.is_empty() and absf(float(q.kink[5]) - float(bent[5])) < 0.03 and absf(float(q.kink[1]) - float(bent[1])) < 0.04 * half + 0.002
		and int(q.kink[4]) == int(bent[4]), "bent at the same place, as far and the same way (%s, %s)" % [str(q.kink), str(bent)])
	t.eq(BrokenLeg.seen - seen, 1, "heard and seen to break once, however often it is told")
	await Kit.close(self, m)


func test_walk_off_and_arcane_at_the_high_mouth() -> void:
	for walk: bool in [true, false]:
		var m := await duel()
		var c := await _loop(m)
		if is_instance_valid(c):
			var told: Dictionary = c.told
			var base: Vector3 = told.marker
			pairs_of(m).touch("arcane", "blunt", base + Vector3.BACK * 5.0)
			t.check(not told.has("closed"), "a distant cut misses")
			if walk:
				m.wizard(1).f.teleport(base + Vector3.FORWARD * 4.4, true)
			else:
				pairs_of(m).touch("arcane", "blunt", base + UP * c.height)
				t.check(told.has("closed") and c.wells.is_empty(), "either ring can be closed")
			await Kit.steps(self, 2 * HZ)
			t.check(not told.has("passes") and not told.has("paid_off"), "the empty floor has no target")
		await Kit.close(self, m)


func test_spend_one_dash_at_the_first_lip() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var dash := DuelDodge.of_fighter(f)
	var c := await _loop(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return f.has_meta(&"freefall_first")), "first exit"):
			var start := dash.charges
			t.check(not dash.dodge(c.flat_aim()), "the escape must be sideways")
			t.check(dash.dodge(c.flat_aim().cross(UP)), "an ordinary paid dodge works at the lip")
			await Kit.steps(self, HZ)
			t.check(told.has("escaped") and told.passes == 1 and not told.has("landed"), "no second fall")
			t.check(dash.charges == start - 1 and not f.has_meta(&"freefall_first"), "normal dodge cost, no lingering permission")
	await Kit.close(self, m)


func test_a_lift_at_the_marker_cushions_the_landing() -> void:
	var m := await duel()
	var c := await _loop(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		var cap: float = c.cfg.cap_mps * c.cfg.soft_k
		pairs_of(m).touch("levitation", "push", told.marker)
		t.check(told.has("softened"), "the lift catches the shadow")
		t.check(await until(3 * HZ, func(): return told.has("landed")), "one softened landing")
		t.check(told.get("passes", 0) == 1 and float(told.get("landed", INF)) <= cap + 0.01, "no second drop or hard landing")
	await Kit.close(self, m)


func test_the_same_falling_projectile_crosses_exactly_twice() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var floor_ := foot_of(m.wizard(1).f) - Vector3.RIGHT * 2.8
	var c := await cast_pair(m, BOOK.freefall, "wall", floor_)
	if _paid(c, "wall") and t.check(not c.wells.is_empty(), "a standing row"):
		var mid: Vector3 = c.wells[c.wells.size() / 2].at
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		var p := SpellPhysics.bolt({"cast": 932, "school": "earth", "from": mid + UP * 1.6, "to": mid, "J": 8.0,
			"speed": 8.0, "size": 0, "caster": m.wizard(1).f, "draw": false})
		if t.check(p != null, "a physical stone"):
			t.check(await until(2 * HZ, func(): return p.get_meta(&"freefall_passes", 0) == 2), "its second pass")
			t.check(p.vel.y < -8.0 and p.has_meta(&"space_crossed"), "a faster stone with no pass left")
			await Kit.steps(self, HZ)
			t.check(p.get_meta(&"freefall_passes", 0) == 2 and told.get("piece_passes", 0) == 2, "no third exit")
	await Kit.close(self, m)


func test_a_raised_ward_holds_the_floor_shut() -> void:
	var m := await duel()
	await lane(m, 5.8)
	var ci := m.court.caster
	var pane := DuelWard.of(m.wizard(0))
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.freefall)
	if _paid(c):
		var told: Dictionary = c.told
		var whole := pane.hp
		t.check(await until(3 * HZ, func(): return told.has("paid_off")), "a jolt through the stone")
		t.check(told.has("floor_held") and not told.has("passes") and not told.has("ward"), "he is not taken, and nothing struck his Ward from the front")
		t.check(pane.hp < whole and m.wizard(0).f.state == "stand", "the Ward pays for it and he keeps his feet")
		t.check(c.wells.is_empty(), "the slabs are shut under him")
		t.check(_bones(m.wizard(0).f).is_empty() and not told.has("leg_broken"), "and no leg breaks")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


## The blow is heavy and he is up again: over several duels nobody stays tied up on the floor, and the leg he came down on is broken.
func test_he_is_up_again_on_one_leg() -> void:
	for s: int in [11, 28, 45, 62, 113, 130]:
		var m := await duel({"seed": s})
		await lane(m, 5.4)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.freefall, "bolt", f.torso.global_position)
		if t.check(is_instance_valid(c), "cast %d" % s):
			var told: Dictionary = c.told
			t.check(await until(4 * HZ, func(): return told.has("landed")), "he lands %d" % s)
			await Kit.steps(self, 5)
			t.check(f.state == "down", "he lies %d" % s)
			var up := [0]
			var fine := await until(4 * HZ, func():
				up[0] += 1
				return f.state == "stand")
			t.check(fine, "on his feet within four seconds of the blow, duel %d (%.2f s)" % [s, up[0] / 120.0])
			t.check(told.has("leg_broken") and (f.leg_broken("L") != f.leg_broken("R")) and f.can_stand(), "one leg broken, the other holds him")
			t.check(f.blood < 99.0 and f.blood > 60.0, "he bleeds and does not bleed out (%.1f)" % f.blood)
		await Kit.close(self, m)


func test_the_last_good_leg_is_only_cracked() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	for n: String in ["shinL", "shinR"]:
		f._fracture(f.by_name[n], Vector3.ZERO, 10.0, {}, 2, UP)
		if f.can_stand():
			break
	var c := await _loop(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		t.check(await until(4 * HZ, func(): return told.has("landed") or told.has("grounded")), "he lands")
		await Kit.steps(self, 5)
		t.check(f.leg_broken("L") != f.leg_broken("R") and f.can_stand(), "never both")
	await Kit.close(self, m)


func test_his_hat_comes_down_on_him() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _loop(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		if t.check(told.has("hat") or await until(4 * HZ, func(): return told.has("hat")), "it leaves him on the way"):
			var hat: RigidBody3D = m.wizard(1).hat.body_
			var mask := hat.collision_mask
			t.check(await until(4 * HZ, func(): return told.has("hat_on_him")), "it lands on him, it does not fall through him")
			var cast := weakref(c)
			t.check(await until(5 * HZ, func(): return cast.get_ref() == null or not cast.get_ref().busy()), "then it is over")
			t.check(is_instance_valid(hat) and hat.collision_mask & VoxelPart.LAYER_BODY == 0 and mask == 0, "and a loose hat props nobody up")
			t.check(f.alive, "a small joke")
	await Kit.close(self, m)


func test_freefall_uses_the_creature_impact_path() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.freefall)
	if _paid(c):
		var told: Dictionary = c.told
		t.check(await until(HZ * 5, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "the director takes cells")
		t.check(told.has("paid_off") and int(told.get("passes", 0)) <= 2, "the same pass ceiling against beasts")
	await shut(d)


func test_freefall_imbue_in_the_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var ci := d.yard.caster
	look(d, a.pos())
	var c: Node
	var recipe := {"symbols": BOOK.freefall, "ending": "imbue", "noise": 0.0, "size": 0.16, "speed": 1.2,
		"comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	for i in 32:
		var pen := HookPen.new(first_hand + i)
		pen.body = ci.cam.unproject_position(f.torso.global_position)
		var path := pen.draw(recipe)
		var shift := path.crosshair - path.points[0]
		for j in path.points.size():
			path.points[j] += shift
		var preview := d.caster.recognizer.recognize(path, d.caster.read_opts())
		if preview.quality != RecognitionResult.Quality.CLEAN or preview.ending != "imbue" or preview.glyphs.map(func(g): return g.symbol) != BOOK.freefall:
			continue
		await draw(d.yard, path, ci.wand_hand())
		if ci.charged():
			d.caster.drop_charge("dropped")
		await Kit.steps(self, 3)
		if is_instance_valid(pairs_in(d).last) and pairs_in(d).last.spec.form == "imbue":
			c = pairs_in(d).last
			break
		await Kit.steps(self, 38)
	if _paid(c, "imbue"):
		var out := []
		c.paint(out)
		t.check(c.coat > 0.0 and out.size() > 34 and c.struck.is_empty(), "a rotating rim around the caster")
		var h := HitEvent.new()
		h.caster_id = 1
		h.school = "earth"
		h.kind = "blunt"
		h.point = f.torso.global_position
		h.velocity = Vector3.LEFT * 7.5
		h.mass_kg = 0.8
		f.untouchable = false
		d.yard.hits.push(h, f, f.torso)
		d.yard.hits.drain()
		t.check(c.told.has("shed") and c.coat == 0.0, "the coat answers once in the trial")
	await shut(d)
