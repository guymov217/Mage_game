extends RefCounted
## Evening classes have physical pupils. Only their walking capsules
## belong here, never a collision object for any lesson or accessory.
const Life := preload("res://scripts/ordan/hub/academy_life.gd")


static func pupils_only(t, life: Life) -> void:
	var objects := life.find_children("*", "CollisionObject3D", true, false)
	var sight := VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE
	t.check(not life._people.is_empty(), "the class has students")
	t.eq(objects.size(), life._people.size(), "one walking body per student")
	for row: Array in life._people:
		var pupil: AcademyPerson = row[0]
		var body := pupil.get_node_or_null("Solid") as AnimatableBody3D
		if not t.check(body != null and objects.has(body), "each student owns a distinct Solid"):
			continue
		objects.erase(body)
		t.check(body.collision_layer == VoxelPart.LAYER_WEAPON and body.collision_mask == 0,
			"the student only stops a walking body")
		t.check((body.collision_layer & (SolidPieces.mask() | sight)) == 0,
			"no spell target or camera cover")
		t.check(body.get_child_count() == 1 and pupil._shape != null and body.get_child(0) == pupil._shape and
			pupil._shape.shape is CapsuleShape3D and pupil._shape.disabled == (not pupil._present),
			"one capsule per student, active only when present")
	t.check(objects.is_empty(), "no colliding lesson props, actors or targets")
