extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Toss := preload("res://scripts/duel/party_throw.gd")
const OPTS := {"mode": "net", "party": true, "dedicated": true, "probe": true, "clear_lane": true}


## The courtyard without the pieces that stand in it for PartyHeave: this lane moves the second seat, and with it a cabinet,
## right beside the man who is to be thrown here.
func _start() -> DuelMatch:
	var fun: Dictionary = Tuning.entry("party.fun").value
	fun.heave = false
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	fun.heave = true
	return m


func _solver_pair(f: Fighter, hit: Dictionary) -> bool:
	for body: VoxelPart in f.parts:
		if not is_instance_valid(body) or not body.is_inside_tree():
			continue
		var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
		if state == null:
			continue
		for i in state.get_contact_count():
			if state.get_contact_collider_object(i) == hit.wall and state.get_contact_collider_position(i) == hit.at and state.get_contact_local_position(i) == hit.body_at:
				return body.host_part(state.get_contact_local_shape(i)) == hit.part
	return false


func _shot(m: DuelMatch, solid: bool) -> void:
	var knock: Knockback = m.court.knock
	var f := m.wizard(1).f
	# A real section of the courtyard perimeter is on x=10.
	f.teleport(Vector3(8.0 if solid else 1.4, 0.0, -4.75))
	await Kit.steps(self, 32)
	var at := f.torso.global_position
	var hits := []
	knock.wall_slam.connect(func(point: Vector3, normal: Vector3, speed: float):
		var contact := Toss.contact(f, -normal * speed)
		t.check(not contact.is_empty() and contact.at == point and _solver_pair(f, contact), "wall cue is the solver's wall point paired with the actual limb")
		hits.append([point, normal, speed]))
	var piece := SpellPhysics.bolt({"school":"telekinesis", "caster":m.wizard(0).f,
		"from":at + Vector3.BACK * 1.8, "to":at, "size":2, "charge":2.5, "J":110.4, "speed":18.0, "cast":800007})
	t.check(piece != null, "launched the real solid bolt")
	for tick in 50:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	if knock.grips.is_empty():
		print("   no grip: ", knock.record.slice(-2), " lifted ", m.court.get_node("PartyHeave").log if m.court.has_node("PartyHeave") else [], " he ", f.torso.global_position, " bolt ", piece.pos if piece != null else null)
	if not t.check(not knock.grips.is_empty() and knock.grips[0].get("thrower") == 0, "direct bolt lifts rival"):
		print("   throw not captured ", knock.record.slice(0,2))
		return
	var client := Commands.new()
	var host := Commands.new()
	await Kit.steps(self, 8)
	client.aim(PI / 2, 0.0)
	t.check(host.apply(m, client.sample(m.round_i), 0), "authority accepts the normal aim packet mid-grip")
	var top := 0.0
	var recoil := 0.0
	# In a social room he hangs longer before he goes, and lies a while before he climbs out (party.held_part, lie_there).
	var fly := 145 + ceili(float((Tuning.value("party.held_part") as Dictionary).hold_s) * 120.0)
	for tick in fly:
		await Kit.steps(self, 1)
		top = maxf(top, f.torso.global_position.x - at.x)
		if not hits.is_empty():
			recoil = maxf(recoil, top - (f.torso.global_position.x - at.x))
	print("   throw wall=", solid, " m=", top, " recoil=", recoil, " cues=", hits, " state=", f.state)
	t.check(top > 1.0, "camera changed throw axis by a quarter turn")
	if solid:
		t.check(hits.size() == 1 and hits[0][1].x < -0.9 and top + at.x < 10.18, "one actual stop against the wall")
		t.check(recoil > 0.08, "bounded recoil from masonry")
	else:
		# (A smash carries him over the floor to the real wall, eight metres off: that one may speak, and nothing before it.)
		t.check(hits.all(func(h): return h[0].x > 9.8 and h[1].x < -0.9) and top > 2.6, "free flight and ordinary landing, no false wall")
	t.check(knock.grips.is_empty() and Knockback.guarded(f), "no repeat grip while recovering")
	var ticks := fly
	while ticks < fly + 205 + ceili(float(Tuning.arr("party.lie_there")[0]) * 120.0) and f.state != "stand":
		await Kit.steps(self, 1)
		ticks += 1
	print("   recovery ", ticks / 120.0, " s ", f.state, " alive=", f.alive, " can stand=", f.can_stand(), " rest=", f.down_timer, " rise=", f.rise_t)
	t.check(f.alive and f.state == "stand", "wizard stands up again")


func test_physical_bolt_turns_to_latest_network_aim_and_bounces_once() -> void:
	var m := await _start()
	await Kit.steps(self, 54)
	await _shot(m, true)
	await Kit.close(self, m)


func test_no_wall_on_a_floor_landing() -> void:
	var m := await _start()
	await Kit.steps(self, 54)
	await _shot(m, false)
	await Kit.close(self, m)


## A limb pressed into the floor meets the hidden edge between two tiles of one height: no wall. A wall standing on the
## same floor is one, met anywhere on its face, down to a contact a little under the floor's top.
func test_a_seam_between_floor_tiles_is_no_wall() -> void:
	var m := Kit.start(self, OPTS)
	await Kit.fight(self, m)
	var f := m.wizard(1).f
	var space := f.torso.get_world_3d().direct_space_state
	var seams := 0
	var last := {}
	for i in 1200:
		var x := -6.0 + i * 0.01
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 0.5, -4.6), Vector3(x, -0.5, -4.6), VoxelPart.LAYER_WORLD))
		if not hit.is_empty() and not last.is_empty() and hit.collider != last.collider and absf(hit.position.y - last.position.y) < 0.02:
			for deep: float in [0.02, 0.04, 0.06, 0.09]:
				var at := Vector3(x, hit.position.y - deep, -4.6)
				t.check(not Toss._upright(f.torso, hit.collider, at, Vector3.LEFT), "seam at %.2f, %.2f m down" % [x, deep])
				t.check(not Toss._upright(f.torso, last.collider, at, Vector3.RIGHT), "the same from the other side")
			seams += 1
		last = hit
	print("   ", seams, " seams between floor tiles")
	t.check(seams > 3, "a tiled floor to try it on")
	var wall := _low_wall(m, Vector3(1.4, 0.14, -4.6))
	await Kit.steps(self, 2)
	for y: float in [-0.02, 0.0, 0.05, 0.14, 0.22]:
		t.check(Toss._upright(f.torso, wall, Vector3(1.34, y, -4.6), Vector3.LEFT), "a low wall at %.2f" % y)
	await Kit.close(self, m)


func _low_wall(m: DuelMatch, at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, 0.28, 1.52)
	shape.shape = box
	wall.collision_layer = VoxelPart.LAYER_WORLD
	wall.add_child(shape)
	m.court.add_child(wall)
	wall.global_position = at
	return wall


func test_shin_contact_keeps_both_solver_points_and_only_the_chosen_wall() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	var f := m.wizard(1).f
	f.teleport(Vector3(1.4, 0.0, -4.75), true)
	await Kit.steps(self, 42)
	var at := f.torso.global_position
	at.y = f.ground_level + 0.18
	var wall := _low_wall(m, at + Vector3.RIGHT * 0.52)
	var other := _low_wall(m, at + Vector3.RIGHT * 2.4)
	await Kit.steps(self, 2)
	# Standing legs use the support spring and intentionally ignore the
	# ground layer. A throw puts the wizard in free fall before launch.
	# Use the same transition here so the shins can actually hit the wall.
	f.fall(0.8, true)
	var shin: VoxelPart = f.by_name.shinR
	t.check(f.state == "down" and (shin.collision_mask & VoxelPart.LAYER_WORLD) != 0 and shin.max_contacts_reported > 0, "the launched shin reports world contacts")
	var incoming := Vector3.RIGHT * 5.9
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
			p.apply_central_impulse(incoming * p.mass)
	var hit := {}
	for i in 36:
		await Kit.steps(self, 1)
		hit = Toss.contact(f, incoming, wall)
		if not hit.is_empty():
			break
	if hit.is_empty():
		print("SHIN TRACE wall ", wall.global_position, " shin ", shin.global_position, " chest ", f.torso.global_position, " mask ", shin.collision_mask, " state ", f.state)
	if t.check(not hit.is_empty(), "a low obstacle intercepts the leg before the chest"):
		t.check(hit.part.fighter == f and String(hit.part.part_name).begins_with("shin") and hit.wall == wall, "the shin is the true receiving limb")
		t.check(_solver_pair(f, hit), "wall location and body point belong to the same actual contact")
		t.check(absf(hit.at.x - (wall.global_position.x - 0.06)) < 0.025, "contact on the exposed face of the wall")
		t.check(Toss.contact(f, incoming, other).is_empty(), "the next wall cannot borrow this contact")
		t.check(Toss.contact(f, -incoming, wall).is_empty(), "separating motion is not another slam")
		t.check(Toss.contact(f, Vector3.RIGHT * 1.9, wall).is_empty(), "party throws still require the default speed")
		t.check(not Toss.contact(f, Vector3.RIGHT * 1.9, wall, 1.0).is_empty(), "the dedicated throw may explicitly request a smaller threshold")
	await Kit.close(self, m)


func test_only_a_direct_unprotected_party_hit_can_be_steered() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 45)
	var f := m.wizard(1).f
	var ev := HitEvent.new()
	ev.school = "telekinesis"
	ev.spell_name = "bolt"
	ev.caster_id = 0
	ev.velocity = Vector3.FORWARD * 18
	t.eq(Toss.source(ev, f), 0, "normal bolt")
	for key in ["replica", "ranked", "cup", "teams", "coop"]:
		m.opts[key] = true
		t.eq(Toss.source(ev, f), -1, "exclude " + key)
		m.opts[key] = false
	m.opts.party = false
	t.eq(Toss.source(ev, f), -1, "no steer")
	m.opts.party = true
	for key in ["mix", "fixed_throw"]:
		ev.set_meta(key, true)
		t.eq(Toss.source(ev, f), -1, "no steer")
		ev.remove_meta(key)
	ev.spell_name = "beam"
	t.eq(Toss.source(ev, f), -1, "no steer")
	ev.spell_name = "bolt"
	f.untouchable = true
	t.eq(Toss.source(ev, f), -1, "no steer")
	f.untouchable = false
	var old := Knockback.ward_check
	Knockback.ward_check = func(_f: Fighter, _d: Vector3) -> bool: return true
	Knockback.on_hit(ev, f, f.torso, 110.4, f.torso.global_position)
	Knockback.ward_check = old
	t.check(not m.court.knock.grips.any(func(g): return g.has("thrower")), "warded blows stay on original path")
	await Kit.close(self, m)
