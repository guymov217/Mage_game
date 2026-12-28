extends Node
## Real fog, a local ink estimate, and one recipient one wound page ahead.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
var t


func test_same_bodies_keep_fog_private_ink_and_independent_wound_pages() -> void:
	var m := Kit.start(self, {"arena":"graveyard", "mode":"net", "party":true, "players":4,
		"dedicated":true, "local_slot":1, "round_s":85.0, "final_test_at_s":80.0})
	m._fight()
	await Kit.steps(self, 14)
	var ci: CasterInput = m.inputs[0]
	ci.press(ci.wand_hand())
	ci.look(Vector2(8, 5))
	ci.caster.preview = {"cost":16.0, "debt":2.0, "perfect":true}
	var torso := m.wizard(0).f.torso
	torso.remove_voxels(range(Pose.WOUNDS + 3), false, false)
	var baseline := Pose.new()
	var pose := Pose.new()
	# Seat B received a previous frame that the other three missed.
	baseline.capture(m, 1)
	pose.capture(m, 1)
	var batch := Pose.BodyBatch.new()
	for seat in [0, 2, 1, 3]:
		var frame := pose.capture(m, seat, batch)
		var expected := baseline.capture(m, seat)
		t.check(var_to_bytes(frame) == var_to_bytes(expected), "unchanged bytes for seat %d" % seat)
		for index in 4:
			t.eq(frame.fighters[index].has("vitality"), index == seat, "no other seat inherits a cached vitality sample")
		var f: Dictionary = frame.fighters[0]
		t.eq(f.scars.size(), 3 if seat == 1 else Pose.WOUNDS, "each seat advances its own wound cursor")
		t.eq(f.has("ink"), seat == 0, "only the caster receives the quill estimate")
		t.eq(f.has("normal"), seat == 0, "the lock normal is private")
		if seat in [0, 1, 2]:
			t.eq(f.has("line"), seat != 1, "the far opponent cannot read a drawing through fog")
	t.eq(batch.bodies.size(), 4, "four bodies packed once for all recipients")
	t.eq(batch.losses.size(), 4, "one voxel loss calculation per fighter")
	# A forced send can follow a hit even before step_n advances.
	torso.remove_voxels([Pose.WOUNDS + 3], false, false)
	var changed := pose.capture(m, 2, Pose.BodyBatch.new())
	t.check(changed.fighters[0].lost > batch.losses[0], "no cached loss survives the send")
	t.check(changed.fighters[0].body != batch.bodies[0], "fresh body even on the same step")
	t.check(var_to_bytes(changed) == var_to_bytes(baseline.capture(m, 2)), "new send matches independent capture")
	await Kit.close(self, m)
