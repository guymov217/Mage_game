extends Node
## The shared creature framework (docs/bestiary/FRAMEWORK.md) on a real trial creature in Jolt: CreatureDef, CreatureMoves,
## CreatureBrain, CreatureAnimator.
## - a move runs tell -> active -> recover; its tell is in c.telegraph (>= 0.3 s on every tier) and its hit volume lands ONE blow
##   on the wizard through HitQueue (he is pushed by Knockback and loses voxels where it landed);
## - a stagger during the tell or the active frames ends the move (its volume off, its cooldown at half);
## - the brain picks a move in range on its own and goes attack; staggered it goes hurt and decides nothing;
## - the animator blends a keyed pose into the rig's joint goals and the flinch is drawn on every creature (post_visual);
## - a creature with no react.json row still reacts (the default row by its mass).

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	d.active.front().stagger = 600.0   # (the trial's own AI held)
	return d


## Gives the toad the framework's moves (from its design file) with a hit volume on the wizard's chest.
func _moves(d: CreatureDirector, a: Creature) -> CreatureMoves:
	a.def = CreatureDef.load_def("alchemy_toad")
	a.moves = CreatureMoves.new(a, a.def, "normal")
	var w: Fighter = d.wizard.f
	a.moves.volume = func(_c, _m): return [w.torso.global_position, 0.35]
	return a.moves


func test_a_move_lands_through_the_hit_path() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	var mv := _moves(d, a)
	var id := "tongue_lash" if mv.list.has("tongue_lash") else String(mv.list.keys()[0])
	var w: Fighter = d.wizard.f
	var landed := []
	var contacts := []
	d.yard.hits.landed.connect(func(ev: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary):
		if f == w:
			landed.append(res)
			contacts.append({"part":part, "name":ev.part, "point":ev.point}))
	var rec0: int = Knockback.current.record.size() if Knockback.current != null else 0
	t.check(mv.start(id, w), "the move starts")
	t.check(a.telegraph >= 0.3 - 0.0001, "its tell is read (%.2f s >= 0.3 s)" % a.telegraph)
	var tell := a.telegraph
	await _steps(int((tell + float(mv.list[id].active_s) + 0.1) * Engine.physics_ticks_per_second) + 2)
	var phases: Array = mv.trail.map(func(e): return e.phase)
	t.check(phases.has("tell") and phases.has("active"), "tell then active frames (%s)" % [phases])
	t.eq(mv.hits.size(), 1, "one blow a move on the wizard")
	t.check(not landed.is_empty(), "it landed through HitQueue -> SpellHits.apply")
	if t.check(contacts.size() == 1 and mv.hits.size() == 1, "a single receiver for the volume"):
		t.check(contacts[0].part == mv.hits[0].part and contacts[0].name == contacts[0].part.part_name, "the physical shape and queued event agree on the limb")
		t.eq(contacts[0].point, mv.hits[0].point, "the surface point survives the hit queue")
	var pushed := false
	if Knockback.current != null:
		for i in range(rec0, Knockback.current.record.size()):
			if Knockback.current.record[i].get("f") == w:
				pushed = true
	t.check(pushed, "Knockback pushed the wizard by its J")
	var took := 0
	var cloth := false
	for r in landed:
		took += (r.get("removed", []) as Array).size()
		cloth = cloth or bool(r.get("cloth_only", false))
	t.check(took > 0 or cloth, "the blow took the wizard's voxels where it landed, or his robe took it whole (clothes rule) (%d groups, robe %s)" % [took, cloth])
	await _steps(int((float(mv.list[id].recover_s) + 0.2) * Engine.physics_ticks_per_second))
	t.check(not mv.busy() and not mv.ready(id), "recovered, then cooling down")
	d.yard.queue_free()


func test_creature_contact_uses_the_oriented_surface() -> void:
	var xf := Transform3D(Basis(Vector3.UP, 0.83), Vector3(3.1, 2.4, -6.0))
	var half := Vector3(0.05, 0.24, 0.11)
	var way := xf.basis.x
	var inside := CreatureMoves._face(xf, half, xf * Vector3(0.0, 0.19, 0.04), way)
	t.check(inside.is_equal_approx(xf * Vector3(-0.05, 0.19, 0.04)), "a deep sample traces back to the incoming face")
	var grazing := CreatureMoves._face(xf, half, xf * Vector3(-0.13, 0.27, 0.03), way)
	t.check(grazing.is_equal_approx(xf * Vector3(-0.05, 0.24, 0.03)), "a grazing sphere meets the corner of the rotated limb")


func test_overhead_wave_meets_the_head_before_the_torso() -> void:
	var d := _room()
	await _steps(30)
	var w: Fighter = d.wizard.f
	var from := w.head.global_position + Vector3.UP * 0.52
	var contact := CreatureMoves.wave_contact(w, from, Vector3.DOWN)
	t.check(contact.part == w.head and contact.point.y > w.head.global_position.y, "the wave hits the crown before the chest")
	var inside := CreatureMoves.wave_contact(w, w.torso.global_position, Vector3.UP)
	t.check(inside.part == w.torso and inside.point.y < w.torso.global_position.y, "a burst under the ribs uses the incoming face")
	d.yard.queue_free()


func test_a_stagger_stops_a_move() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	var mv := _moves(d, a)
	var id := String(mv.list.keys()[0])
	mv.start(id, d.wizard.f)
	await _steps(5)
	var ev := HitEvent.new()
	var shot := (a.pos() - d.player()).normalized()
	ev.school = "earth"
	ev.mass_kg = 200.0 / 30.0
	ev.velocity = shot * 30.0
	ev.normal = -shot
	ev.point = a.pos()
	d.yard.hits.push(ev, a, a.torso, 200.0)
	await _steps(3)
	t.check(not mv.busy() and mv.trail.any(func(e): return e.phase == "interrupted"), "a stagger during the tell ended the move")
	t.eq(mv.hits.size(), 0, "no blow from a broken move")
	d.yard.queue_free()


func test_the_brain_attacks_on_its_own_and_is_held_when_hurt() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	_moves(d, a)
	a.brain = CreatureBrain.new(a, a.def, "hard")
	a.stagger = 0.0
	var w: Fighter = d.wizard.f
	# (every move in range: the wizard is where the volume is, the range checks pass at any distance)
	for id: String in a.moves.list:
		a.moves.list[id].range_m = [0.0, 99.0]
	await _steps(int(1.5 * Engine.physics_ticks_per_second))
	var to: Array = a.brain.history.map(func(e): return e.to)
	t.check(to.has("attack"), "it chose and started a move by itself (%s)" % [to])
	t.check(a.brain.target == w, "its target is the wizard")
	a.moves.interrupt("test")
	var ev := HitEvent.new()
	ev.school = "earth"
	ev.mass_kg = 3.0
	ev.velocity = (a.pos() - d.player()).normalized() * 30.0
	ev.normal = -ev.velocity.normalized()
	ev.point = a.pos()
	d.yard.hits.push(ev, a, a.torso, 90.0)
	await _steps(3)
	t.check(a.brain.state in ["hurt", "down"], "pushed about, it is held (%s)" % a.brain.state)
	d.yard.queue_free()


func test_animator_pose_reaches_the_joints_and_flinch_is_drawn() -> void:
	var d := _room()
	await _steps(30)
	var a: Creature = d.active[0]
	a.anim = CreatureAnimator.new(a, {"poses": {"probe": {"x.x": 0.4}}})
	a.anim.pose("probe", 0.1)
	await _steps(int(0.2 * Engine.physics_ticks_per_second))
	t.check(absf(a.anim.joint_goal("x", Vector3.RIGHT, 0.0) - 0.4) < 0.01, "a keyed pose blends fully into its joint goal (%.3f rad)" % a.anim.joint_goal("x", Vector3.RIGHT, 0.0))
	t.check(absf(a.anim.joint_goal("x", Vector3.UP, 0.0)) < 0.001, "an x channel never drives a y hinge")
	var ev := HitEvent.new()
	ev.school = "fire"
	ev.mass_kg = 1.0
	ev.velocity = (a.pos() - d.player()).normalized() * 30.0
	ev.normal = -ev.velocity.normalized()
	ev.point = a.pos()
	d.yard.hits.push(ev, a, a.torso, 30.0)
	await _steps(4)
	var fl: Array = a.rx.flinch_now()
	t.check((fl[0] as Vector3).length() > 0.0, "the flinch is drawn along the hit (%.3f m)" % (fl[0] as Vector3).length())
	d.yard.queue_free()


func test_a_creature_with_no_row_still_reacts() -> void:
	var row := CreatureReactData.of("no_such_creature", "", 12.0)
	t.check(row.has("_default") and float(row.M) == 12.0, "the default row by its mass")
	var got := CreatureReactData.predict(row, "fire", CreatureReactData.j_ref())
	t.check(float(got[0]) > 0.0, "a medium fire Bolt still pushes it (%.2f m/s %s)" % [float(got[0]), KnockbackModel.TIER_NAMES[int(got[1])]])
