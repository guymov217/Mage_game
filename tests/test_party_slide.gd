extends "res://tests/duel_a_kit.gd"
## Real bodies in the clear lane. Measure before the first timed party pulse.
const Kit := preload("res://tests/duel_c_kit.gd")
const Slide := preload("res://scripts/duel/party_slide.gd")
const OPTS := {"mode": "net", "party": true, "dedicated": true, "probe": true, "clear_lane": true}


func _ground(f: Fighter) -> Vector3:
	var point := f.torso.global_position
	point.y = f.ground_level
	return point


func test_current_moves_idle_feet_once_with_no_added_bolt_hit_or_chain() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 54)
	var slide := m.court.get_node("PartySlide") as Slide
	var a := m.wizard(0).f
	var b := m.wizard(1).f
	var at := _ground(a)
	var other := _ground(b)
	var grip := float(a.mods.accel)
	slide.land("ice", "", a, null, other, Vector3.FORWARD, 1.0)
	await Kit.steps(self, 26)
	t.check(_ground(b).distance_to(other) < 0.12 and slide._riders.is_empty(), "ice gives no launch from rest")
	slide.land("water", "", a, b, b.torso.global_position, Vector3.FORWARD, 1.0)
	for i in 5:
		slide.land("water", "", b, null, at, Vector3.BACK, 1.0)
	await Kit.steps(self, 4)
	t.check(a.mods.accel < grip and a.reel_t == 0.0, "current leaves movement input live")
	t.check(is_equal_approx(float(b.mods.accel), 1.0), "direct victim keeps native response")
	t.check(not RuneTrap.claim_control(a, 0.2), "no overlapping rune or second control")
	var speed := Knockback.com_velocity(a).z
	await Kit.steps(self, 90)
	var travel := _ground(a).z - at.z
	print("   water speed=", speed, " travel=", travel, " direct=", _ground(b) - other)
	t.check(travel > 0.18 and travel < 2.5 and speed < 4.0, "one bounded current even under five casts")
	t.check(_ground(b).distance_to(other) < 0.14, "no double push through the bolt's own patch")
	t.check(a.state == "stand" and is_equal_approx(float(a.mods.accel), grip), "grip recovered while water is still visible")
	await Kit.close(self, m)


func test_ice_coasts_farther_than_dry_ground_with_steering() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 48)
	var slide := m.court.get_node("PartySlide") as Slide
	var a := m.wizard(0).f
	var b := m.wizard(1).f
	# Both wizards turn on the same tick. Only one gets a fresh strip
	# underfoot. No scripted velocity or teleport.
	for ci: CasterInput in m.inputs:
		ci.move_axis = Vector2(0, 1)
	await Kit.steps(self, 105)
	var axis := Vector3.BACK
	var entry := Knockback.com_velocity(b).dot(axis)
	t.check(entry > 1.0 and Knockback.com_velocity(a).dot(-axis) > 1.0, "real runners approaching")
	slide.land("water", "ice", a, null, _ground(b), axis, 1.0)
	await Kit.steps(self, 5)
	var p := _ground(a)
	var q := _ground(b)
	t.check(b.mods.accel < a.mods.accel, "one runner loses grip")
	for ci: CasterInput in m.inputs:
		ci.move_axis = Vector2(1, 0)
	await Kit.steps(self, 40)
	var dry := (_ground(a) - p).dot(-axis)
	var ice := (_ground(b) - q).dot(axis)
	print("   coast entry=", entry, " dry=", dry, " ice=", ice, " turn=", _ground(b).x - q.x)
	t.check(ice > dry + 0.08 and ice < entry * 0.5, "ice preserves forward motion with no extra boost")
	t.check(absf(_ground(b).x - q.x) > 0.012 and b.reel_t == 0.0, "steering is still possible on ice")
	await Kit.steps(self, 45)
	t.check(is_equal_approx(float(b.mods.accel), 1.0), "normal traction restored")
	await Kit.close(self, m)


func test_ordered_shapes_cover_immunity_and_field_budget() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 48)
	var slide := m.court.get_node("PartySlide") as Slide
	var a := m.wizard(0).f
	var b := m.wizard(1).f
	var at := _ground(b)
	var events := []
	slide.patch_started.connect(func(kind, start, end, radius, life): events.append([kind, start, end, radius, life]))
	for key in ["ranked", "replica", "teams", "cup", "coop"]:
		m.opts[key] = true
		slide.land("ice", "", a, null, at, Vector3.BACK, 1.0)
		m.opts[key] = false
	slide.land("ice", "fire", a, null, at, Vector3.BACK, 1.0)
	slide.land("water", "", a, null, at + Vector3.UP, Vector3.BACK, 1.0)
	slide.land("water", "", a, null, at, Vector3.ZERO, 1.0)
	t.check(events.is_empty(), "only supported social ground contacts")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.6, 0.12)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	wall.global_position = at + Vector3(0, 0.8, 0.65)
	await Kit.steps(self, 3)
	var origin := at + Vector3.BACK * 1.2
	slide.land("water", "ice", a, null, origin, Vector3.FORWARD, 1.0)
	slide.land("ice", "water", a, null, origin, Vector3.FORWARD, 1.0)
	slide.land("water", "", a, null, origin, Vector3.FORWARD, 1.0)
	if t.check(events.size() == 3, "ordered patch events"):
		t.check(events[0][0] == "ice" and events[0][2].z > wall.global_position.z, "solid wall truncates lane")
		t.check(events[1][0] == "frost_star" and events[1][1] == events[1][2], "opposite order forms a disc")
	await Kit.steps(self, 18)
	t.check(_ground(b).distance_to(at) < 0.14 and slide._riders.is_empty(), "no through-wall contact at the round tip")
	m.opts.open_arena = true
	m.protected_until = [0.0, m.clock + 2.0]
	var limit := int(Tuning.value("party.surf").max_patches)
	for i in limit + 3:
		slide.land("water", "", a, null, at, Vector3.FORWARD, 1.0)
	t.eq(events.size(), limit, "visible and physical field counts share one limit")
	await Kit.steps(self, 12)
	t.check(slide._riders.is_empty() and _ground(b).distance_to(at) < 0.14, "return shield protects idle feet")
	await Kit.steps(self, 250)
	t.check(slide._patches.is_empty() and slide._riders.is_empty(), "all fields expire before the next pulse")
	await Kit.close(self, m)
