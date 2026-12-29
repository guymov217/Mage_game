extends "res://tests/pair_robe_kit.gd"
## Reuse the real director and Ward witnesses without importing their
## test methods into this suite.
const ID := "ar_cushion"


func test_refused_before_settlement() -> void:
	var checks := preload("res://tests/test_pairs_an_provenance.gd").new()
	checks.t = t
	add_child(checks)
	await checks._own_contact(ID, true)
	checks.queue_free()


func test_real_receiver_and_changed_allegiance() -> void:
	var checks := preload("res://tests/test_pairs_ap_provenance.gd").new()
	checks.t = t
	add_child(checks)
	await checks._ap_receiver(ID, false)
	await checks._ap_receiver(ID, true)
	await checks._crowded(ID, "returned")
	await checks._guarded_credit(ID)
	checks.queue_free()


func test_boss_and_existing_vine() -> void:
	var checks := preload("res://tests/test_pair_beasts.gd").new()
	checks.t = t
	add_child(checks)
	await checks.answers("pot_heart", ["bolt"], [ID, "lifeline"])
	checks.queue_free()


func _silhouette(id: String) -> Dictionary:
	var m := await lab_match(BOOK[id])
	await lane(m, 7.0, 5.0)
	var centre := Vector3(0, 0, 5)
	var c := await cast_pair(m, BOOK[id], "wall", centre)
	await Kit.steps(self, HZ)
	var mask := {}
	if t.check(is_instance_valid(c) and _story_receipt(c, id, "wall"), "live paid wall " + id):
		var out := []
		if id == "lifeline":
			# The older vine builds its stands directly in _process.
			for s: Dictionary in c.stands:
				var u := clampf((c.age - float(s.born)) / float(c.cfg.root_s), 0.0, 1.0)
				c._stem_cubes(out, s.at, s.tall * (1.0 - pow(1.0 - u, 3.0)), false, s.turn)
		else:
			c.paint(out)
		var forward: Vector3 = c.flat_aim()
		for block: Array in out:
			var delta: Vector3 = block[0] - centre
			var px := 180.0 / maxf(1.0, 12.0 + delta.dot(forward))
			var pos := Vector2(delta.dot(forward.cross(UP)), delta.y - 1.0) * px
			var r := maxf(0.5, float(block[1]) * 0.5 * px)
			for x in range(floori(pos.x-r), ceili(pos.x+r)):
				for y in range(floori(pos.y-r), ceili(pos.y+r)):
					mask[Vector2i(x,y)] = true
	await Kit.close(self, m)
	return mask


func test_inflated_wall_and_lifeline_at_twelve_metres() -> void:
	var pod := await _silhouette(ID)
	var vine := await _silhouette("lifeline")
	var common := 0
	for pixel: Vector2i in pod:
		common += int(vine.has(pixel))
	var ratio := float(common) / maxi(1, pod.size() + vine.size() - common)
	print("POD vs vine 12m ", pod.size(), " / ", vine.size(), " overlap ", ratio)
	t.check(pod.size() > 10 and vine.size() > 10 and ratio < 0.8, "distinct without colour after inflation")
