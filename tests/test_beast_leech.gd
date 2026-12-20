extends Node
## The Mana Leech on the framework (docs/bestiary/mana_leech.md 9; scripts/creatures/bestiary/mana_leech.gd), in the real trial room:
## - test_leech_latch: pinned to the wand forearm it drains 3.0 mana/s (the tier's drain_per_s) and shakes the line (the "leech" status);
##   sated at 30 it lets go
## - test_leech_breakfree: a hand swap throws it off and it flops (no re-coil on the new wand arm for 3 s); a Ward raised while it is on
##   the arm crushes it; fire cast from the held hand drives it off; a 4 N s blow tears it off, a 3 N s one does not
## - test_leech_refund: killing a sated leech within 8 s puts what it drank back on the wand
## - test_leech_telegraph: it coils (>= 0.3 s on every tier) and leaps at the arm on its own; the pose track's last key is its tell
## - test_leech_cut: a blade through the tail cuts it in one stage and the front lives on 12 s at half drain; a cut ahead of the root kills it

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("mana_leech"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	await _steps(3)
	return d


## Pins the leech to the wand forearm as its landing would (its on_landed), the leech moved there first.
func _latch(d: CreatureDirector) -> Creature:
	var a: Creature = d.active.front()
	var fore: VoxelPart = d.wizard.f.arm[d.wizard.wand_side()].fore
	a.set_pose(Transform3D(Basis.IDENTITY, fore.global_position + Vector3.UP * 0.06))
	await _steps(1)
	a.brain.call("on_landed", "leap_latch", d.wizard.f, fore, 3.4)
	await _steps(2)
	return a


func test_leech_latch() -> void:
	var d := await _room()
	var a: Creature = await _latch(d)
	t.check(bool(a.memory.get("attached", false)) and a.memory.has("latch"), "it is pinned to the wand forearm")
	d.caster.pool.mana = 80.0
	var m0 := d.caster.pool.mana
	await _steps(120 * 2)
	var per_s := (m0 - d.caster.pool.mana) / 2.0
	t.check(absf(per_s - 3.0) <= 0.35, "it drains 3.0 mana/s (%.2f)" % per_s)
	t.check(d.has_effect("leech"), "the line shakes while it drinks (the leech status)")
	a.brain.set("drunk", 29.9)
	await _steps(30)
	t.check(not bool(a.memory.attached) and String(a.memory.get("let_go", "")) == "sated", "sated at 30 it lets go")
	d.yard.queue_free()


func test_leech_breakfree() -> void:
	var d := await _room()
	var a: Creature = await _latch(d)
	d.yard.caster.swap_hand()
	await _steps(int(0.8 * 120))
	t.check(not bool(a.memory.attached) and String(a.memory.get("let_go", "")) == "swap", "a hand swap throws it off (%s)" % a.memory.get("let_go", ""))
	var nr: Dictionary = a.brain.get("no_recoil")
	t.check(not nr.is_empty() and float(nr.until) - a.age > 1.5, "after the swap it does not re-coil on the new wand arm for 3 s")
	d.yard.queue_free()

	var d2 := await _room()
	var b: Creature = await _latch(d2)
	d2.guard_button = MOUSE_BUTTON_RIGHT
	await _steps(6)
	t.check(not b.alive and String(b.memory.get("died", "")) == "crushed", "a Ward raised while it is on the arm crushes it (%s)" % b.memory.get("died", ""))
	d2.yard.queue_free()

	var d3 := await _room()
	var c: Creature = await _latch(d3)
	c.brain.call("cast", c, "fire", "bolt", 1.0, c.pos(), "")
	t.check(not bool(c.memory.attached), "fire cast from the held hand drives it off")
	d3.yard.queue_free()

	var d4 := await _room()
	var e: Creature = await _latch(d4)
	var ev := HitEvent.new()
	ev.mass_kg = 0.1
	ev.velocity = Vector3.RIGHT * 30.0
	e.brain.call("on_blow", ev)
	t.check(bool(e.memory.attached), "a 3 N s blow does not tear it off")
	ev.velocity = Vector3.RIGHT * 40.0
	e.brain.call("on_blow", ev)
	t.check(not bool(e.memory.attached) and String(e.memory.get("let_go", "")) == "torn", "a 4 N s blow tears it off")
	d4.yard.queue_free()


func test_leech_refund() -> void:
	var d := await _room()
	var a: Creature = await _latch(d)
	d.caster.pool.mana = 40.0
	a.brain.set("drunk", 30.0)
	d.impact(a, "lightning", "bolt", 0.3, a.pos(), Vector3.RIGHT)
	await _steps(2)
	t.check(not a.alive, "lightning bursts it")
	t.check(d.caster.pool.mana >= 69.9, "what it drank goes back on the wand (%.1f mana)" % d.caster.pool.mana)
	d.yard.queue_free()


func test_leech_telegraph() -> void:
	var Kit := load("res://scripts/creatures/bestiary/beast_kit_b.gd")
	var d := await _room()
	var a: Creature = d.active.front()
	for tier: String in ["trials", "easy", "normal", "hard"]:
		a.memory.difficulty = tier
		var T: float = Kit.tell_for(a, "leap_latch")
		var tr: Dictionary = Kit.stretch(Kit.dig(a.def.raw, "attacks.leap_latch.anim"), T)
		t.check(T >= 0.3 and absf(float((tr.anticipation as Array).back().t) - T) < 0.0001, "%s: the coil is %.2f s, the last anticipation key equals it" % [tier, T])
	a.memory.difficulty = "trials"
	var seen := {}
	for i in 120 * 6:
		await get_tree().physics_frame
		if not a.moves.cur.is_empty():
			seen[String(a.moves.cur.phase)] = true
		if bool(a.memory.get("attached", false)):
			break
	t.check(seen.has("tell") and seen.has("active"), "on its own it coils and leaps (%s)" % [seen.keys()])
	d.yard.queue_free()


func _cut_at(d: CreatureDirector, a: Creature, sec: String) -> void:
	for i in 8:
		if not a.alive or int((a.memory.get("sever_stage", {}) as Dictionary).get(sec, 0)) >= 2:
			return
		var at := a.part_target(sec)
		d.impact(a, "blades", "bolt", 1.0, at, (at - d.player()).normalized(), "", sec, 400 + i)
		await _steps(2)


func test_leech_cut() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	a.stagger = 600.0
	await _cut_at(d, a, "ring_16")
	t.check(int((a.memory.get("sever_stage", {}) as Dictionary).get("ring_16", 0)) >= 2, "a blade through the tail cuts it in one stage (soft body)")
	t.check(a.alive and float(a.memory.get("cut_until", -1.0)) - a.age > 11.0, "the front (sucker + 3 groups) lives on, 12 s")
	d.yard.queue_free()
	var d2 := await _room()
	var b: Creature = d2.active[0]
	b.stagger = 600.0
	await _cut_at(d2, b, "ring_04")
	t.check(not b.alive and String(b.memory.get("died", "")) == "cut", "a cut ahead of the root takes the sucker away: the rest dies (%s)" % b.memory.get("died", "alive"))
	d2.yard.queue_free()
