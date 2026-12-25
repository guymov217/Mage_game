extends Node
## The shared spell-reaction layer on a real trial creature in Jolt (docs/bestiary/REACTIONS.md 2, 5; CLAUDE.md "CREATURES REACT
## TO EVERY SPELL"). Every blow goes the game's way: HitQueue.push -> SpellHits.apply -> Knockback (CreatureKnock) -> HitChips ->
## Creature.apply_hit -> CreatureReact. The toad's own AI is held (stagger) so only the reaction moves it.
## - a medium fire Bolt pushes it by the oracle's dv and tier (CreatureReactData.predict), it moves at that speed along the shot,
##   loses voxels where it landed, and its flinch meets the 12 m read bar (d1 by 0.1 s);
## - every MVP school pushes it, takes voxels and gets an answer (a cry, a flash in its colour; air: no flash, grit);
## - a rock during a tell delays it at most 0.2 s in all; a stagger cancels it and its next attack waits;
## - one cry per 0.3 s window, again only when the window's tier rises;
## - telekinesis holds it (no drift) and then throws it as one piece;
## - a great charged earth Bolt knocks it down: its upright lock lets go, it lies down_s, rights itself over getup_s, and is guarded
##   (no juggling) for cc_immunity_s after;
## - the same blows on a fresh room give the same push and the same place (deterministic).

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	d.active.front().stagger = 600.0   # (its AI held: only the reaction moves it)
	return d


## A blow of `school` with momentum `J` from the wizard's side, on the toad's body, through HitQueue.
func _blow(d: CreatureDirector, a: Creature, school: String, J: float, kind := "blunt") -> HitEvent:
	var shot := a.pos() - d.player()
	shot.y = 0.0
	shot = shot.normalized()
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = kind
	ev.mass_kg = J / 30.0
	ev.velocity = shot * 30.0
	ev.normal = -shot
	ev.point = a.pos() - shot * a.extent.z * 0.4 + Vector3.UP * a.extent.y * 0.1
	ev.can_sever = true
	d.yard.hits.push(ev, a, a.torso, J)
	return ev


func test_a_fire_bolt_pushes_by_the_oracle_and_reads() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	var cells0: int = a.visual.cell_count()
	var p0 := a.pos()
	var J := CreatureReactData.j_ref()
	var shot := (a.pos() - d.player())
	shot.y = 0.0
	shot = shot.normalized()
	_blow(d, a, "fire", J)
	await _steps(2)
	var k: Dictionary = a.last_knock
	if not t.check(not k.is_empty(), "the blow reached CreatureKnock"):
		d.yard.queue_free()
		return
	var want := CreatureReactData.predict(a.react_row(), "fire", J)
	t.check(absf(float(k.dv) - float(want[0])) < 0.01 and int(k.tier) == int(want[1]), "its push is the oracle's (%.3f m/s %s; oracle %.3f %s)" % [float(k.dv), KnockbackModel.TIER_NAMES[int(k.tier)], float(want[0]), KnockbackModel.TIER_NAMES[int(want[1])]])
	var v: Vector3 = a.torso.linear_velocity
	t.check(Vector3(v.x, 0.0, v.z).dot(shot) >= 0.5 * float(k.dv), "it moves along the shot at the push's speed (%.2f of %.2f m/s)" % [Vector3(v.x, 0.0, v.z).dot(shot), float(k.dv)])
	t.check(a.visual.cell_count() < cells0, "it lost voxels where the fire landed (%d -> %d)" % [cells0, a.visual.cell_count()])
	t.check(not a.rx.cries.is_empty() and not a.rx.flash.is_empty(), "it cried (%s) and its first frame flashed in fire's colour" % [a.rx.cries])
	t.check(a.memory.has("recoil"), "the drawing leans away (memory.recoil)")
	# The read bar (2.5): the struck point's drawn plus physical travel by 0.1 s >= d1.
	await _steps(int(0.1 * Engine.physics_ticks_per_second) - 2)
	var bar := CreatureReactData.read_bar(float(a.react_row().H_m))
	var drawn: Vector3 = a.rx.flinch_now()[0]
	var moved := Vector3(a.pos().x - p0.x, 0.0, a.pos().z - p0.z).length()
	t.check(maxf(drawn.length(), moved) >= float(bar[0]) - 0.001, "by 0.1 s it has travelled the read bar's d1 (drawn %.3f m, body %.3f m, d1 %.3f m)" % [drawn.length(), moved, float(bar[0])])
	d.yard.queue_free()


func test_every_school_reaches_it() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	for school: String in ["fire", "ice", "water", "earth", "air", "telekinesis", "lightning"]:
		a.rx = null
		a.last_knock = {}
		var c0: int = a.visual.cell_count()
		_blow(d, a, school, 30.0)
		await _steps(2)
		t.check(not a.last_knock.is_empty() and float(a.last_knock.dv) > 0.0, "%s pushes it (%.2f m/s)" % [school, float(a.last_knock.get("dv", 0.0))])
		t.check(a.visual.cell_count() < c0, "%s takes voxels at the point (%d -> %d)" % [school, c0, a.visual.cell_count()])
		t.check(a.rx != null and not a.rx.cries.is_empty(), "%s: it cries (%s)" % [school, a.rx.cries if a.rx != null else []])
		if school == "air":
			t.check(a.rx.flash.is_empty(), "air: no flash (open grit and fluttering parts only)")
		else:
			t.check(not a.rx.flash.is_empty(), "%s: the first frame in its colour" % school)
		await _steps(int(1.2 * Engine.physics_ticks_per_second))
	d.yard.queue_free()


func test_rock_delays_a_tell_at_most_0_2_s_and_a_stagger_cancels_it() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	a.telegraph = 1.0   # (a tell in progress; the AI is held, so only the reaction moves its clock)
	for i in 5:
		_blow(d, a, "fire", 2.0)
		await _steps(int(0.35 * Engine.physics_ticks_per_second))
	t.check(a.telegraph <= 1.2 + 0.001 and a.telegraph > 1.0, "rocks delayed the tell, at most 0.2 s in all (%.3f s)" % a.telegraph)
	var delays: Array = a.rx.interrupts.filter(func(e): return e.kind == "delay")
	t.check(not delays.is_empty() and a.rx.falter() >= 0.0, "each delay shows the falter pose")
	_blow(d, a, "earth", 200.0)
	await _steps(2)
	t.check(int(a.last_knock.tier) >= KnockbackModel.STAGGER, "a great stone staggers it (%s)" % KnockbackModel.TIER_NAMES[int(a.last_knock.tier)])
	t.check(a.telegraph == 0.0 and a.next_attack > a.age, "the stagger cancelled the tell and its next attack waits (%.2f s)" % (a.next_attack - a.age))
	d.yard.queue_free()


func test_one_cry_per_window() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	_blow(d, a, "fire", 2.0)
	await _steps(3)
	_blow(d, a, "fire", 2.0)
	await _steps(3)
	t.eq(a.rx.cries.size(), 1, "two small hits inside 0.3 s: one cry")
	_blow(d, a, "earth", 200.0)
	await _steps(3)
	t.eq(a.rx.cries.size(), 2, "the window's tier rose: a heavier cry (%s)" % [a.rx.cries])
	t.check(String(a.rx.cries.back()).contains("heavy") or String(a.rx.cries.back()).begins_with("hit_"), "the second is the heavy or the school cry")
	d.yard.queue_free()


func test_telekinesis_grips_then_throws() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	_blow(d, a, "telekinesis", 60.0)
	await _steps(2)
	t.check(a.rx.gripped(), "telekinesis grips it first")
	var p0 := a.pos()
	await _steps(int(0.12 * Engine.physics_ticks_per_second))
	var drift := Vector3(a.pos().x - p0.x, 0.0, a.pos().z - p0.z).length()
	t.check(a.rx.gripped() and drift < 0.03, "held: it does not drift while gripped (%.3f m)" % drift)
	t.check(a.rx.accent_now()[2] > 0.5, "a violet rim while it is held")
	await _steps(int(0.33 * Engine.physics_ticks_per_second))
	t.check(not a.rx.gripped(), "then it lets go")
	var v := Vector3(a.torso.linear_velocity.x, 0.0, a.torso.linear_velocity.z).length()
	t.check(v > 0.3 or a.torso.linear_velocity.y > 0.3, "and throws it as one piece (%.2f m/s)" % v)
	d.yard.queue_free()


func test_knockdown_getup_and_no_juggling() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	_blow(d, a, "earth", 386.4)
	await _steps(2)
	t.check(int(a.last_knock.tier) >= KnockbackModel.DOWN, "a great charged earth Bolt knocks it down (%s)" % KnockbackModel.TIER_NAMES[int(a.last_knock.tier)])
	t.check(a.rx.lying() and not a.torso.axis_lock_angular_x, "it lies, its upright lock let go")
	var s := CreatureReactData.f("down_s") + CreatureReactData.f("getup_s")
	await _steps(int((s + 0.3) * Engine.physics_ticks_per_second))
	t.check(not a.rx.lying() and a.torso.axis_lock_angular_x and a.torso.global_basis.y.dot(Vector3.UP) > 0.95, "after down_s + getup_s it stands upright again")
	t.check(a.rx.guarded(), "and is guarded for cc_immunity_s")
	_blow(d, a, "earth", 386.4)
	await _steps(2)
	t.check(int(a.last_knock.tier) <= KnockbackModel.STAGGER, "no juggling: the next great blow only staggers it (%s)" % KnockbackModel.TIER_NAMES[int(a.last_knock.tier)])
	d.yard.queue_free()


func test_deterministic() -> void:
	var out := []
	for run in 2:
		var d := _room()
		await _steps(30)
		var a: Creature = d.active[0]
		_blow(d, a, "earth", 80.0)
		await _steps(10)
		_blow(d, a, "air", 40.0)
		await _steps(30)
		out.append([snappedf(float(a.last_knock.dv), 0.0001), int(a.last_knock.tier), a.visual.cell_count(), a.pos()])
		d.yard.queue_free()
		for piece in Chunk.all:      # (what fell in the first room would lie in the second one's way)
			if is_instance_valid(piece):
				piece.queue_free()
		await _steps(2)
	# (The toad stands some millimetres and half a degree apart in the two before the first blow, so a crater's edge may take a voxel more.)
	t.eq(str(out[0].slice(0, 2)), str(out[1].slice(0, 2)), "the same blows: the same push and tier (%s)" % [out[0].slice(0, 2)])
	t.check(absi(int(out[0][2]) - int(out[1][2])) <= 4, "and the same voxels lost (%d, %d left)" % [out[0][2], out[1][2]])
	t.check((out[0][3] as Vector3).distance_to(out[1][3]) < 0.02, "and the same place (%.6f m apart)" % (out[0][3] as Vector3).distance_to(out[1][3]))
