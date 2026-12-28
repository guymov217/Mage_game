extends "res://tests/pair_wave_kit.gd"
## Six ordered interactions. First releases have no retry.
const BATCH_AM := ["winnow", "plumage", "sight_glass", "glass_run", "birdlime", "resin_crust"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AM)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AM)


# A physical pane is opaque to the renderer. Project its brightest cuts
# AFTER solving depth so an emblem behind the pane earns no credit.
func _lit_pane(cubes: Array, pane: Dictionary, side_sign: int, distance: float) -> Dictionary:
	var front: Vector3 = pane.d * side_sign
	var side: Vector3 = pane.side
	var scale_px := 180.0 / distance
	var depth := {}
	var lit := {}
	for block: Array in cubes:
		var offset: Vector3 = block[0] - pane.a
		var across := offset.dot(side)
		if absf(across) > float(pane.size.x) * 0.51:
			continue
		var half := float(block[1]) * 0.5
		var z := offset.dot(front) + half * (absf(front.x) + absf(front.z))
		var tint: Color = block[2]
		var value := tint.srgb_to_linear().get_luminance() * float(block[3])
		var px := scale_px * distance / (distance - offset.dot(front))
		var point := Vector2(across, offset.y - 0.8) * px
		var r := maxf(0.5, px * half)
		for x in range(ceili(point.x - r - 0.5), ceili(point.x + r - 0.5)):
			for y in range(ceili(point.y - r - 0.5), ceili(point.y + r - 0.5)):
				var k := Vector2i(x, y)
				if z <= float(depth.get(k, -INF)):
					continue
				depth[k] = z
				if value >= 0.38:
					lit[k] = true
				else:
					lit.erase(k)
	return lit


func test_both_faces_after_glass_walls_physically_arm() -> void:
	var prior := {}
	for id: String in ["sight_glass", "glass_run"]:
		var m := await _pair_match(id)
		await lane(m, 7.1, 5.0)
		var target := m.wizard(0).f.torso.global_position.lerp(m.wizard(1).f.torso.global_position, 0.5)
		var c := await cast_pair(m, BOOK[id], "wall", target)
		if not t.check(is_instance_valid(c) and c.spec.form == "wall" and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1]), id + " real paid order"):
			await Kit.close(self, m)
			continue
		if not t.check(await until(HZ * 2, func(): return is_instance_valid(c) and c.panes.size() >= 2 and c.marks.is_empty()), id + " solid after warning"):
			await Kit.close(self, m)
			continue
		await Kit.steps(self, 9)
		var pane: Dictionary = c.panes[0]
		var next: Dictionary = c.panes[1]
		var body: Breakable = pane.b
		var shape := body.whole_shape.shape as BoxShape3D
		t.check(pane.own and shape != null and shape.size.is_equal_approx(pane.size) and not body.whole_shape.disabled, id + " physical support")
		var cubes := []
		c.details(cubes)
		t.check(cubes.size() <= c.panes.size() * 192, id + " bounded wall painter")
		for face: int in [-1, 1]:
			for distance: float in [3.0, 12.0]:
				var mask := _lit_pane(cubes, pane, face, distance)
				var key := Vector2i(face, int(distance))
				t.check(mask.size() >= 28, id + " exposed tracery " + str(key))
				if id == "sight_glass":
					prior[key] = mask
				elif t.check(prior.has(key), "corresponding Sight Glass face"):
					var first: Dictionary = prior[key]
					var common := 0
					for cell: Vector2i in mask:
						common += int(first.has(cell))
					var similarity := float(common) / maxi(1, mask.size() + first.size() - common)
					print("ARMED GLASS ", key, " ", similarity)
					t.check(similarity < 0.50, "distinct lit patterns after depth " + str(key))
		body.away()
		cubes.clear()
		c.details(cubes)
		t.check(_lit_pane(cubes, pane, 1, 12.0).is_empty() and not _lit_pane(cubes, next, 1, 12.0).is_empty(), id + " no floating inlay on the broken panel")
		await Kit.close(self, m)
