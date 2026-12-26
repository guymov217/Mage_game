extends Node
## The people of the academy (docs/tech/academy_people.md): every seat has a person, every person a mesh in four levels.
const Person := preload("res://scripts/ordan/hub/academy_person.gd")
const Life := preload("res://scripts/ordan/hub/academy_life.gd")
const Lesson := preload("res://scripts/ordan/hub/lesson_panel.gd")
var t


func test_every_seat_has_a_person() -> void:
	var d: Dictionary = Person.data()
	for group: String in ["walkers", "tables", "stargazers", "readers"]:
		for seat: String in d.seats[group]:
			var parts := seat.split("@")
			t.check(d.people.has(parts[0]), "%s: %s is a person" % [group, parts[0]])
			for i in range(1, parts.size()):
				t.check(d.school_colors.has(parts[i]), "%s: %s is a set of colours" % [group, parts[i]])
	t.eq((d.seats.tables as Array).size(), Life.class_spots().size() * 2, "two pupils at every table")


func test_the_named_pupils_stand_at_their_tables() -> void:
	for i in Lesson.PUPILS.size():
		t.eq(String(Person.data().seats.tables[i * 2 + 1]), String(Lesson.PUPILS[i]).to_lower(), "table %d" % i)


func test_every_person_is_one_mesh_with_levels() -> void:
	for id: String in Person.data().people:
		var p := Person.make(id)
		t.eq(p.mesh.get_surface_count(), 1, id + " is one draw")
		t.check(p.tip.y > p.eye.y and p.eye.y > p.shoulder.y and p.shoulder.y > p.hold.y, id + " stands upright")
		t.check(p.tip.y > 1.4 and p.tip.y < 2.4, "%s is as tall as a person: %.2f" % [id, p.tip.y])
		t.eq(p.find_children("*", "CollisionObject3D", true, false).size(), 0, id + " has no body until it is asked for")
		t.check(p.shade.mesh.surface_get_array_index_len(0) < p.mesh.surface_get_array_index_len(0) / 8, id + " throws a cheap shadow")
		p.free()


func test_pointing_brings_the_hand_along_the_way() -> void:
	var p := Person.make("nera")
	add_child(p)
	var way := Vector3(0.6, 0.2, 0.9).normalized()
	p.point(way)
	p.motion.settle()
	var q: Vector4 = p.get_instance_shader_parameter(&"arm_turn")
	var upper := Quaternion(q.x, q.y, q.z, q.w) * (p.elbow - p.shoulder).normalized()
	t.check(upper.dot(way) > 0.99, "the upper arm lies along the way")
	p.queue_free()
