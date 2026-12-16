extends Node
## A cut never shows the underside of the skin (the owner, #127/#129: "make sure that after cuts it does not look like a bug, that the character looks hollow"; a gladiator
## struck in the nape looked hollow inside). What a wound opens up the neck under the head, under the round of a shoulder or under the skin of a beast that stands off its flesh is the
## underside of the skin, which the shader draws as the flesh, lit in the shade as the wound is (voxel_body.gdshader inner_flesh), once the part is wounded or parted: FineBody.inner_flesh_on.
## A whole body is drawn as it was (a joint bending shows a sliver of the underside of the skin, which is skin).

var t

func _match() -> Match:
	Save.reset()
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 9, "decrees": [], "hazards": [], "loadout": {"main": "", "off": ""}})
	return m

func _on(p: VoxelPart) -> bool:
	return bool(p.fine.get("inner_on", false))

func _flagged(f) -> Array:
	var out := []
	for p: VoxelPart in f.parts:
		if _on(p):
			out.append(String(p.part_name))
	return out

## The voxel of `p` nearest `at` (world).
func _nearest(p: VoxelPart, at: Vector3) -> Vector3:
	var lps := p.local_positions()
	var best := INF
	var out := at
	for i in lps.size():
		if p.alive[i] != 1:
			continue
		var w: Vector3 = p.global_transform * (lps[i] as Vector3)
		if w.distance_to(at) < best:
			best = w.distance_to(at)
			out = w
	return out

func test_a_whole_man_is_drawn_as_he_was() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	for i in 10:
		await get_tree().physics_frame
	t.check(_flagged(f).is_empty(), "no part of a whole man draws the underside of its skin as flesh %s" % str(_flagged(f)))
	t.check(f.torso.fine.has("body") and f.head.fine.has("mm"), "his trunk and his head are drawn (fine look)")
	m.queue_free()

func test_a_stab_in_the_nape_draws_the_inside_of_the_trunk_and_the_head_as_flesh() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	for i in 30:
		await get_tree().physics_frame
	var back: Vector3 = -(f.torso.global_transform.basis * Vector3(0, 0, 1)).normalized()
	var at := _nearest(f.torso, f.head.global_position + back * 0.12 + Vector3(0, -0.14, 0))
	var n0 := f.torso.alive_count
	f.apply_hit(f.torso, {"impulse": 36.0, "type": "point", "hardness": 0.9, "sharpness": 1.0, "point": at, "dir": -back, "axis": -back, "weapon": true, "wsz": 1.0, "hand": 6.0})
	await get_tree().physics_frame
	t.check(f.torso.alive_count < n0, "the stab took flesh from his trunk (%d -> %d)" % [n0, f.torso.alive_count])
	t.check(_on(f.torso), "his trunk, wounded, draws the underside of its skin as flesh")
	t.check(_on(f.head), "and so does his head, over the neck the wound opens")
	var cov: PackedInt32Array = f.head.fine.get("covered", PackedInt32Array())
	t.check(cov.size() > 20, "the head's neck inside the trunk's is drawn as flesh (%d fine voxels)" % cov.size())
	# (Only its neck: none of it as high as his eyes.)
	var eyes = f.head.fine.get("eyes")
	if eyes != null:
		var eye_y: float = minf((eyes[0] as AABB).position.y, (eyes[1] as AABB).position.y)
		var high := 0
		for s in cov:
			if ((f.head.fine.xf as Array)[s] as Transform3D).origin.y >= eye_y:
				high += 1
		t.check(high == 0, "none of it as high as his eyes (%d)" % high)
	for nm in ["upperArmR", "upperArmL", "thighR", "thighL", "shinR", "shinL"]:
		t.check(not _on(f.by_name[nm]), "%s, whole, is drawn as it was" % nm)
	m.queue_free()

func test_a_limb_cut_off_draws_its_stump_and_itself_so() -> void:
	var m := _match()
	var f: Fighter = m.me.f
	for i in 30:
		await get_tree().physics_frame
	var arm: VoxelPart = f.by_name["forearmR"]
	var all := PackedInt32Array()
	for i in arm.fx.size():
		if arm.alive[i]:
			all.append(i)
	f.sever(arm, {"removed": [], "severed": []}, all)
	await get_tree().physics_frame
	t.check(arm.severed, "the forearm is off")
	t.check(_on(arm), "the forearm off draws the underside of its skin as flesh")
	t.check(_on(f.by_name["upperArmR"]), "and so does the stump it hung from")
	t.check(not _on(f.by_name["upperArmL"]), "the other arm, whole, is drawn as it was")
	m.queue_free()

func test_a_beast_wounded_draws_the_underside_of_its_hide_as_flesh() -> void:
	var m := _match()
	m.me.f.teleport(Vector3(0, 0, -30))
	var e = m.spawn_beast({"beast": "hyena", "team": Match.ENEMY_TEAM, "pos": Vector3(0, 0.1, 0), "yaw": 0.0, "harmless": true})
	var b: Beast = e.f
	for i in 10:
		await get_tree().physics_frame
	t.check(_flagged(b).is_empty(), "a whole hyena is drawn as it was %s" % str(_flagged(b)))
	var side: Vector3 = (b.torso.global_transform.basis * Vector3(1, 0, 0)).normalized()
	var at := _nearest(b.torso, b.torso.global_position + side * 0.4)
	b.apply_hit(b.torso, {"impulse": 72.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": at, "dir": -side, "axis": Vector3.UP, "weapon": true, "wsz": 1.0, "hand": 6.0})
	await get_tree().physics_frame
	t.check(_on(b.torso), "its body, cut, draws the underside of its hide as flesh")
	m.queue_free()

func test_the_shader_draws_the_underside_of_the_skin_as_flesh() -> void:
	var src := FileAccess.get_file_as_string("res://shaders/voxel_body.gdshader")
	t.check(src.contains("instance uniform float inner_flesh"), "the body's shader has inner_flesh")
	t.check(src.contains("dot(way, n_face)"), "and tells a face that looks into the body by the way the body faces there")
	t.check(FineBody.INNER_FLESH > 0.3, "lit in the shade (%.2f)" % FineBody.INNER_FLESH)

## The owner's video (#129): two blows of a mace on a man's upper back left a square of his skin there drawn black in the shade of his
## shoulders, read as a hole into him: the bruise is that dark. A bruised fine voxel is marked by how much darker it is than it was
## (FineBody._custom, and the C++ core's alike: custom .b below nought), and the shader shows it by its own colour in the shade
## (BRUISE_GLOW). (A headless game draws no fine skin: the rule and the shader are what is held here.)
func test_a_bruise_is_marked_to_show_in_the_shade() -> void:
	var skin := Color(0.82, 0.66, 0.51)
	t.check(is_zero_approx(FineBody._darker(skin, skin)), "whole skin is not marked")
	var bruised := skin.lerp(VoxelPart.BRUISE, 0.8)
	t.check(FineBody._darker(skin, bruised) > 0.4, "skin taken most of the way to a bruise is marked as much darker (%.2f)" % FineBody._darker(skin, bruised))
	t.check(FineBody._darker(skin, skin.lightened(0.2)) == 0.0, "nor is skin made lighter")
	var src := FileAccess.get_file_as_string("res://shaders/voxel_body.gdshader")
	t.check(src.contains("status.y < 0.0 && k == 0") and src.contains("BRUISE_GLOW"), "the shader shows a bruise by its own colour in the shade")
	var cpp := FileAccess.get_file_as_string("res://extension/src/fine.cpp")
	t.check(cpp == "" or cpp.contains("c.b = (float)(-d);"), "and the C++ core marks it as the script does")
