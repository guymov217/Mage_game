extends "res://tests/duel_a_kit.gd"
## A fresh six-metre lane per paid drawing. The floor target lies on
## the line from the wand to the defender. Only the camera is steered.
const Kit := preload("res://tests/duel_c_kit.gd")
const Takeover := preload("res://tests/lab_pair_kit.gd")
const Route := preload("res://tests/spell_route.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const HZ := 120
const UP := Vector3.UP


func _aim(c: Courtyard, at: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var delta := at - cam.global_position
		cam.yaw = atan2(delta.x, delta.z)
		cam.pitch = atan2(delta.y, Vector2(delta.x, delta.z).length())
		cam.place(0.0)


func _wall(c: Courtyard, at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(2.6, 2.7, 0.14)
	collision.shape = slab
	wall.add_child(collision)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	c.add_child(wall)
	wall.global_position = Vector3(at.x, 1.35, at.z)
	return wall


func _release(m: DuelMatch, w: Route.Witness, row: Dictionary) -> CastEvent:
	var c := m.court
	var ci := c.caster
	var ids := ["horseshoe","spiral"] if row.glove else ["spiral","horseshoe"]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(ids[-1])
	var path := pen.draw({"symbols":ids, "ending":"bolt", "noise":0.0, "size":0.23,
		"speed":1.2, "comma_s":0.55, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size})
	_aim(c, w.foe.torso.global_position)
	await draw(c, path, ci.wand_hand())
	if not t.check(ci.charged() and w.strokes.size() == 1 and w.refused.is_empty(), "one real charged stroke"):
		return null
	var ev := c.casting.charge.ev as CastEvent
	var pairs := c.get_node("UniquePairs")
	var pair_serial: int = pairs.serial
	w.lab.launch(ev)
	t.check(not pairs.launch(ev) and pairs.serial == pair_serial and w.lab.serial == w.serial_before
			and w.lab.machine == null, "a charged preview cannot launch either spell")
	await frames(15)
	var target := w.foe.torso.global_position
	row.range_m = snappedf(target.distance_to(m.wizard(0).f.torso.global_position), 0.001)
	if row.mode != "direct":
		# In the turbine escape trial, start near the outer edge but
		# still INSIDE the live field. The defender must walk out.
		var stand_off := 2.5 if row.mode == "move" and not row.glove else 1.9
		target += (m.wizard(0).tip() - target).slide(UP).normalized() * stand_off
		target.y = 0.0
	_aim(c, target)
	await tap(c, ci.wand_hand())
	if not t.check(ev != null and w.casts == [ev] and w.releases == [ev] and ev.stroke == w.strokes[0] \
			and ev.caster == m.wizard(0) and ev.slot == 0 and ev.charged_at >= 0.0 \
			and ev.fired_at > ev.charged_at and not ev.auto_fired, "one manual release from the original stroke"):
		return null
	row.mana = snappedf(ev.mana_before - ev.mana_after, 0.0001)
	row.accuracy = snappedf(ev.result.accuracy, 0.001)
	row.aim_error_m = snappedf(ev.lock_point.distance_to(target), 0.001)
	t.check(row.aim_error_m < 0.45 and absf(row.range_m - 6.0) < 0.10, "real crosshair in the six-metre lane")
	t.check(row.mana > 0.0 and absf(row.mana - ev.spec.mana_cost) < 0.001 and ev.blood_debt == 0.0, "paid the quoted price")
	var symbols := []
	for glyph in ev.result.glyphs:
		symbols.append(glyph.symbol)
		t.eq(glyph.polarity, RecognitionResult.Polarity.NORMAL, "forward symbol")
	t.eq(symbols, ids, "recognition preserved the spiral and horseshoe")
	t.eq([ev.spec.subject,ev.spec.payload], row.order, "actual ordered spell")
	t.check(ev.result.ending == "bolt" and ev.spec.form == "bolt" and ev.spec.copies == 1 \
			and ev.result.quality == RecognitionResult.Quality.CLEAN and ev.spec.quality == RecognitionResult.Quality.CLEAN \
			and not ev.result.echo and not ev.spec.backfire and not ev.spec.homing and ev.spec.bounces == 0, "clean single Bolt")
	w.lab.launch(ev)
	t.check(not pairs.launch(ev) and pairs.serial == pair_serial and not ev.has_meta(&"unique_pair")
			and ev.get_meta(&"wind_machine", -1) == w.serial_before + 1 and w.lab.serial == w.serial_before + 1
			and w.lab.last_body == w.trial_body, "only the original wind machine owns the payment and carrier")
	return ev


func _exchange(m: DuelMatch, row: Dictionary) -> void:
	var c := m.court
	c.caster.human = false
	c.caster.frame_clock = true
	c.magister.frame_clock = true
	var f := m.wizard(1).f
	var defender: CasterInput = m.inputs[1]
	var pane := DuelWard.of(m.wizard(1))
	# Place the dummy before the bow plants the feet. Never move its
	# physics bodies again, even when a test asks it to leave the lane.
	var start := (c.spawns[0] as Marker3D).global_position
	var end := (c.spawns[1] as Marker3D).global_position
	f.teleport(start.lerp(end, 0.5))
	if not t.check(await Kit.fight(self, m), "local School Lab"):
		return
	await Kit.steps(self, 48)
	var w := Route.Witness.new()
	w.watch(m)
	var hits := []
	var contacts := []
	c.hits.landed.connect(func(hit: HitEvent, victim: Fighter, part: VoxelPart, _res: Dictionary):
		hits.append({"tick":Engine.get_physics_frames(), "victim":victim, "part":str(part.part_name),
			"slot":hit.caster_id, "school":hit.school, "dir":hit.velocity.normalized(),
			"ns":hit.velocity.length() * hit.mass_kg}))
	c.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary):
		if p.cast == w.serial_before + 1 and info.first:
			contacts.append({"piece":p, "at":info.at, "normal":info.normal, "surface":info.collider,
				"body":info.body, "ward":p.ward_hit, "fighter":info.get("fighter")}))
	var ev := await _release(m, w, row)
	if ev == null:
		return
	var first := w.trial_body
	if not t.check(is_instance_valid(w.lab.machine) and first != null and w.effects.is_empty() \
			and first.cast == w.serial_before + 1 and first.cast == w.lab.serial and first.owner_id == first.cast \
			and first.caster == ev.caster.f and first.form == "bolt" and first.school == ev.spec.subject \
			and first.has_meta(&"school_trial"), "original paid lab carrier"):
		return
	for i in HZ:
		if w.contacts.has(first):
			break
		await Kit.steps(self, 1)
	if not t.check(w.contacts.has(first) and not contacts.is_empty() and contacts[0].piece == first, "first physical contact"):
		return
	var init: Dictionary = w.lab.machine.last
	row.first_ticks = w.contacts[first].travel_ticks
	row.first_state = init.get("result", "")
	if not t.check(init.get("serial") == first.cast and init.get("glove") == row.glove, "same serial and order at contact"):
		return
	var direct: bool = row.mode == "direct"
	var before := f.torso.global_position
	var axis := ev.aim_dir.slide(UP).normalized()
	var at := before
	var wall: StaticBody3D
	var wait_ticks := 54 if row.glove else 72
	var began := w.fired_tick + int(row.first_ticks)
	if direct:
		t.check(w.contacts[first].hit_target and init.result == "direct" and hits.size() == 1, "immediate ordinary body hit")
	else:
		# Energy bodies omit breakable paving from the generic "floor"
		# flag. Verify the actual upward contact and the same paving RID.
		var first_at: Vector3 = contacts[0].at
		var under := PhysicsRayQueryParameters3D.create(first_at+UP*0.2,first_at-UP*0.2,VoxelPart.LAYER_WORLD)
		var paving := c.get_world_3d().direct_space_state.intersect_ray(under)
		if not t.check(not contacts[0].body and contacts[0].normal.y > 0.7 and absf(first_at.y) < 0.2 \
				and paving.get("collider") == contacts[0].surface and init.result == "windup" and hits.is_empty(),
				"the floor arms a machine without a direct hit"):
			return
		at = init.at
		row.anchor_m = snappedf((before - at).slide(UP).length(), 0.001)
		t.check(row.anchor_m > 1.25 and row.anchor_m < 3.1 and (before - at).slide(UP).normalized().dot(axis) > 0.96,
			"defender starts in front of the real floor point and within reach")
		t.check(absf(at.y) < 0.25 and (at - (contacts[0].at as Vector3)).slide(UP).length() < 0.30,
			"machine placed at the actual contact")
		if row.glove:
			t.check((init.axis as Vector3).dot(axis) > 0.98, "glove follows the incoming horizontal axis")
		match row.mode:
			"wall":
				wall = _wall(c, at.lerp(before, 0.5))
			"ward":
				var toward := at - before
				m.cams[1].yaw = atan2(toward.x, toward.z)
				m.wizard(1).face_yaw = m.cams[1].yaw
				defender.press(1 - defender.wand_hand())
			"move":
				# Cross the punch lane or walk away from the turbine.
				# No dodge immunity, teleport or direct velocity change.
				var way := Vector3.RIGHT if row.glove else (before - at).slide(UP).normalized()
				if not row.glove:
					m.cams[1].yaw = atan2(way.x, way.z)
					m.wizard(1).face_yaw = m.cams[1].yaw
				defender.move_axis = Vector2(way.dot(defender.cam.flat_right()), way.dot(defender.cam.flat_forward()))
	var hp := pane.hp
	var action_tick := -1
	var early := false
	var peak_m := 0.0
	var forced_axis := axis if row.glove else -axis
	for i in HZ * 2:
		await Kit.steps(self, 1)
		var elapsed := Engine.get_physics_frames() - began
		var state: Dictionary = w.lab.machine.last
		if not direct and state.result != "windup" and action_tick == -1:
			action_tick = elapsed
		if not direct and elapsed < wait_ticks - 1 and (not hits.is_empty() or state.hits != 0 \
				or float(state.applied) > 0.0 or state.get("dv", Vector3.ZERO) != Vector3.ZERO):
			early = true
		if direct and state.result in ["windup","strike"]:
			early = true
		var pos := f.torso.global_position
		peak_m = maxf(peak_m, (pos - before).dot(forced_axis))
		if row.mode == "jump" and elapsed == wait_ticks - 24:
			t.check(m.wizard(1).jump(), "jump during the warning")
		if not direct and elapsed == wait_ticks - 3:
			if row.mode == "jump":
				t.check(m.wizard(1).airborne() and (pos-at).slide(UP).length() < 3.1, "still above the active field")
			row.radius_m = snappedf((pos - at).slide(UP).length(), 0.001)
			row.off_line_m = snappedf(absf((pos - at).dot(axis.cross(UP))), 0.001)
			if row.mode == "ward":
				t.check(pane.up and pane.facing().dot((at - pos).slide(UP).normalized()) > 0.95, "Ward up towards the machine")
			if row.mode == "wall":
				var ray := PhysicsRayQueryParameters3D.create(at + UP * 1.1, pos, VoxelPart.LAYER_WORLD)
				t.check(c.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == wall, "new wall actually screens the target")
			if row.mode == "move":
				t.check(row.off_line_m > 0.40 if row.glove else row.radius_m > 3.1, "the wizard actually left the danger zone")
		if elapsed >= wait_ticks + 20:
			defender.move_axis = Vector2.ZERO
	if row.mode == "ward":
		defender.unpress(1 - defender.wand_hand())
	var last: Dictionary = w.lab.machine.last
	row.result = last.result
	row.action_ticks = action_tick
	row.ward_cost = snappedf(hp - pane.hp, 0.01)
	row.hits = hits.size()
	row.ledger_hits = last.hits
	row.peak_m = snappedf(peak_m, 0.001)
	row.applied_ns = snappedf(float(last.applied), 0.001)
	row.budget_ns = snappedf(float(last.budget), 0.001)
	var dv: Vector3 = last.get("dv", Vector3.ZERO)
	row.dv_mps = snappedf(dv.length(), 0.001)
	row.impact_ticks = int(hits[0].tick) - began if not hits.is_empty() else -1
	t.check(w.casts == [ev] and w.releases == [ev] and w.lab.serial == first.cast and last.serial == first.cast,
		"one release and no independent second ticket")
	t.check(not early and (direct or action_tick >= wait_ticks - 1), "full warning before any mechanical effect")
	t.check(last.budget > 0.0 and last.applied >= 0.0 and last.applied <= last.budget + 0.001, "bounded impulse")
	if row.mode in ["ward","move","wall","jump"]:
		var outcome := "ward" if row.mode == "ward" else ("blocked" if row.mode == "wall" else ("miss" if row.glove else "out"))
		t.eq(last.result, outcome, "physical counter")
		t.check(hits.is_empty() and last.hits == 0 and last.applied == 0.0 and dv.is_zero_approx(), "no leaked victim hit or control")
		if row.mode == "ward":
			t.check(pane.strikes.size() == 1 and row.ward_cost > 0.0, "real Ward took the cost once")
		return
	t.eq(last.result, "direct" if direct else ("punch" if row.glove else "pull"), "correct resolution")
	if not direct and not row.glove:
		# The turbine claims one control response without fabricating
		# a damage event. Check both the impulse direction and travel.
		row.direction = snappedf(dv.normalized().dot(forced_axis), 0.001)
		t.check(hits.is_empty() and last.hits == 1 and last.applied == 0.0, "one pull without any damage event")
		t.check(dv.is_finite() and dv.length() > 0.0 and dv.length() <= float(w.lab.cfg.dv_mps) + 0.001 \
			and row.direction > 0.90 and absf(dv.y) < 0.001 and peak_m > 0.02,
			"bounded horizontal pull and actual torso movement towards the turbine")
		return
	if not t.check(hits.size() == 1 and last.hits == 1, "one physical hit over the full observation window"):
		return
	var hit: Dictionary = hits[0]
	row.part = hit.part
	row.landed_ns = snappedf(float(hit.ns), 0.001)
	t.check(hit.victim == f and hit.slot == 0 and hit.school in row.order and hit.ns > 0.0 \
		and hit.ns <= last.budget + 0.001, "bounded hit credited to the attacker on the target")
	if direct:
		t.check(hit.part == w.contacts[first].part and hit.school == ev.spec.subject and w.lab.last_body == first \
			and not contacts.any(func(a): return a.piece != first and a.piece.has_meta(&"school_trial")),
			"the original carrier hit once without a second attack")
		return
	row.direction = snappedf((hit.dir as Vector3).dot(forced_axis), 0.001)
	t.check(row.direction > 0.70 and last.applied > 0.0 and row.impact_ticks >= wait_ticks - 1,
		"forward punch after the warning")
	t.check(contacts.any(func(a): return a.piece != first and a.body and a.fighter == f \
		and a.piece.caster == ev.caster.f and not a.ward), "a distinct same-cast glove swept into the victim")


## The turbine is the Lab's own (Air, then Metal). Metal, then Air is the Low Ram now (scripts/duel/pairs): test below.
func _pair(mode: String) -> void:
	var row := {"mode":mode, "glove":false, "order":["air","metal"]}
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"school_symbols":["horseshoe","spiral"], "clear_lane":true, "arena":"courtyard",
		"foe":"dummy", "seed":7, "headless":true, "round_s":120.0, "final_test_at_s":110.0})
	await _exchange(m, row)
	await Kit.close(self, m)
	print("ORDAN_WIND ", JSON.stringify(row))


func test_metal_then_air_is_the_low_ram_and_never_a_machine() -> void:
	var lab: Node = Takeover.with(self, t)
	var ram: Dictionary = await lab.owned("low_ram", "bolt", func(told: Dictionary) -> bool: return told.has("lodged") and told.has("skid"), 5.4)
	t.check(not ram.is_empty() and ram.side > 0.1, "the ram drives him along the floor")
	lab.queue_free()


func test_floor_pulls_inward() -> void:
	await _pair("floor")


func test_body_hits_are_immediate_and_never_arm_a_machine() -> void:
	await _pair("direct")


func test_facing_ward_stops_the_machine() -> void:
	await _pair("ward")


func test_cover_added_during_the_warning_stops_it() -> void:
	await _pair("wall")


func test_walk_out_of_the_radius() -> void:
	await _pair("move")


func test_jumping_inside_the_radius_escapes_the_pull() -> void:
	await _pair("jump")
