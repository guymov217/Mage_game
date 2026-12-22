extends Node
## The two sides of a hollow creature are separate occupied Jolt boxes.
## Losing the near side used to make a Beam visibly stop on the far side
## but resolve as "moving apart", so no blow reached the queue.
var t


func _shell(actor: Fighter) -> Creature.Core:
	SolidPieces.attach(self)
	add_child(actor)
	actor.set_process(false)
	actor.set_physics_process(false)
	var body := Creature.Core.new()
	body.freeze = true
	body.collision_layer = VoxelPart.LAYER_BODY
	body.collision_mask = 0
	actor.add_child(body)
	body.global_position = Vector3(0.0, 15.0, 0.0)
	var cells := {}
	for z in [1, 8]:
		for x in range(2, 8):
			for y in range(2, 8):
				cells[Vector3i(x, y, z)] = Color.WHITE
	body.configure(actor, cells, Vector3i.ONE * 10, 0.1, 2.0)
	actor.torso = body
	actor.parts = [body]
	return body


func _open(body: Creature.Core) -> void:
	var front := []
	for x in range(2, 8):
		for y in range(2, 8):
			front.append(Vector3i(x, y, 1))
	t.eq(body.take(front).size(), 36, "removed the near face from the actual collider")


func test_beam_reaches_exposed_creature_face() -> void:
	var actor := Creature.new()
	var body := _shell(actor)
	var aim := body.global_position + Vector3.RIGHT * 0.12
	var origin := aim + Vector3.FORWARD * 2.0
	await get_tree().physics_frame
	var near := SpellPhysics.beam_contact(origin, aim)
	if not t.check(near.get("part") == body, "beam reaches the first layer"):
		return
	var smooth: Vector3 = SpellPhysics.part_normal(body, near.at).n
	t.check(smooth.x > 0.1 and smooth.is_equal_approx(near.n), "the intact creature keeps its curved normal")
	_open(body)
	await get_tree().physics_frame
	var far := SpellPhysics.beam_contact(origin, aim)
	if not t.check(far.get("part") == body and far.at.z > aim.z, "ray reaches the second layer"):
		return
	var way := origin.direction_to(aim)
	smooth = SpellPhysics.part_normal(body, far.at).n
	t.check(way.dot(smooth) > 0.0, "old capsule would have rejected the contact")
	t.check(way.dot(far.n) < -0.99, "the new face points back at the wand")
	var miss := Vector3.RIGHT * 0.7
	t.check(SpellPhysics.beam_contact(origin + miss, aim + miss).is_empty(), "empty air remains a miss")
	# Inspect the real queue before drain. This fixture only supplies a
	# physical shell, not a campaign model or a damage director.
	var queue := HitQueue.attach(self)
	var rec := SpellPhysics.beam_window(85, "earth", 12.0, SpellContact.t("beam_agg_s"), 20.0, far, {})
	t.check(rec.get("body", false) and rec.J > 0.0, "one ordinary Earth Beam window resolves")
	t.eq(queue.size(), 1, "one queued blow, no extra damage path")
	queue.free()


func test_beam_keeps_the_wizard_normal() -> void:
	var body := _shell(Fighter.new())
	_open(body)
	await get_tree().physics_frame
	var aim := body.global_position + Vector3.RIGHT * 0.12
	var ray := SpellPhysics.beam_contact(aim + Vector3.FORWARD * 2.0, aim)
	if t.check(ray.get("part") == body, "same hollow geometry on a non-creature"):
		var curved: Vector3 = SpellPhysics.part_normal(body, ray.at).n
		t.check(curved.z > 0.0 and curved.is_equal_approx(ray.n), "wizard contact law is unchanged")
