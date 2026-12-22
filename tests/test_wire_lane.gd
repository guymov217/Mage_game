extends "res://tests/duel_a_kit.gd"
## Offline lab. Use the built-in 12 m lane spawns and ordinary inputs only.
## An unguarded approach, wide aim, opposite order, late Ward and stopping.
const Kit := preload("res://tests/duel_c_kit.gd")
const Strokes := preload("res://tests/test_shadow_wire.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Wire := preload("res://scripts/duel/shadow_wire.gd")
# Aim just beyond the left edge of the approach. A shallow shot straight
# down the lane can glance off the floor and hit the runner a second later.
const FLOOR := Vector3(5.57, 0.0, -3.5)
const HZ := 120


func _write(ci: CasterInput, order: Array) -> void:
	var path := Strokes.Pen.new(12).draw({"symbols":order, "ending":"bolt", "noise":0.0, "size":0.23,
			"speed":1.2, "comma_s":0.55, "events":true})
	ci.press(R)
	var k := 1
	for tick in range(1, ceili(path.duration() * HZ) + 1):
		while k < path.size() and path.times[k] <= float(tick) / HZ:
			ci.look(path.points[k] - path.points[k - 1])
			k += 1
		await Kit.steps(self, 1)
	ci.unpress(R)


## Turn the player's live camera, including its shoulder offset. Firing
## uses the second click and the real reticle ray, never a point override.
func _aim(ci: CasterInput, point: Vector3) -> void:
	var sensitivity := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
	for i in 12:
		var d := ci.cam.global_position.direction_to(point)
		var turn := Vector2(wrapf(atan2(d.x, d.z) - ci.cam.yaw, -PI, PI), asin(d.y) - ci.cam.pitch)
		ci.look(-turn / sensitivity)
		await Kit.steps(self, 2)


func _lane(mode: String) -> Dictionary:
	var m := Kit.start(self, {"mode":"bot", "foe":"dummy", "party":true, "school_lab":true,
			"probe":true, "clear_lane":true, "round_s":120.0, "final_test_at_s":110.0,
			"school_symbols":["Z", "crescent"]})
	t.check(await Kit.fight(self, m), "two local lab seats")
	var pen: CasterInput = m.inputs[0]
	var runner: CasterInput = m.inputs[1]
	var f := m.wizard(1).f
	var cs := pen.caster
	var lab: Trial = m.court.get_node("PartyMagic").lab
	pen.frame_clock = true
	pen.human = false
	pen.cam.frame_clock = true
	await Kit.steps(self, 48)
	var reverse := mode == "reverse"
	var order := ["crescent", "Z"] if reverse else ["Z", "crescent"]
	var blows := []
	m.court.hits.landed.connect(func(e: HitEvent, body, _part, _res):
		blows.append(body.slot)
		print("LANE_BLOW ", mode, " at=", e.point, " school=", e.school, " who=", body.slot, " kind=", e.kind))
	var contacts := []
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
		if p == lab.last_body:
			print("LANE_TOUCH ", mode, " at=", hit.at, " kind=", hit.kind, " body=", hit.body, " first=", hit.first)
			if hit.first:
				contacts.append({"at":hit.at, "body":hit.body, "normal":hit.normal}))
	await _write(pen, order)
	if not t.check(cs.charge != null, mode + " produced a charged Bolt"):
		await Kit.close(self, m)
		return {}
	var ev := cs.last_event
	t.check(Wire.eligible(m, ev) and ev.spec.subject == GlyphBank.school_of(order[0])
			and ev.spec.payload == GlyphBank.school_of(order[1]) and ev.mana_before > ev.mana_after,
			"clean hand, correct paid order")
	var start := f.torso.global_position
	# Full movement in the lane towards the caster. No change to pace, pose,
	# feet, stamina, impulse or transform. Two-seat labs have no party sprint.
	runner.move_axis = Vector2(runner.cam.flat_right().z, runner.cam.flat_forward().z)
	await Kit.steps(self, 48)
	var mark := FLOOR + Vector3.RIGHT * 2.0 if mode == "wide" else FLOOR
	await _aim(pen, mark)
	var fire := f.torso.global_position
	var aim: Vector3 = cs.aim_at().point
	print("LANE_AIM ", mode, " start=", start, " opponent=", fire, " aim=", aim)
	if not t.check(fire.z - start.z > 0.5 and aim.distance_to(mark) < 0.2 and aim.z - fire.z > 1.5
			and f.torso.linear_velocity.z > 0.4 and cs.charge != null, "lead a moving opponent on the floor"):
		await Kit.close(self, m)
		return {}
	pen.press(R)
	pen.unpress(R)
	var w := lab.wire
	if not t.check(w != null and lab.last_body != null and cs.charge == null and not ev.auto_fired
			and ev.lock_point.distance_to(aim) < 0.02, "ordinary aimed release"):
		await Kit.close(self, m)
		return {}
	var guard := 1 - runner.wand_hand()
	var made := -1
	var entry := -1
	var lost := -1
	var pace := PackedFloat32Array([fire.z])
	var activated := []
	var first_z := 0.0
	var crossing_z := 0.0
	var impulse := Vector3.ZERO
	var ward_on_entry := false
	var cost := ev.mana_before - ev.mana_after
	var speed := lab.last_body.vel.length()
	for step in range(1, HZ * 4 + 1):
		await Kit.steps(self, 1)
		var z := f.torso.global_position.z
		pace.append(z)
		if made < 0 and not contacts.is_empty():
			made = step
			first_z = z
			var hit: Dictionary = contacts[0]
			print("LANE_FLOOR ", mode, " tick=", step, " at=", hit.at, " runner_z=", z, " points=", w.line.size())
			t.check(not hit.body and hit.normal.y > 0.9 and hit.at.z > z + 0.5 and not lab.last_body.ward_hit,
					"first contact is clear ground ahead of the moving feet")
			t.check(w.line.is_empty() if reverse else (w.line.size() > 3 and not w.spent and not w.inside),
					"only forward order leaves a live, unoccupied wire")
			if mode == "stop":
				runner.move_axis = Vector2.ZERO
		if made >= 0 and step == made + 135 and mode == "ward":
			runner.press(guard)
		if w.spent and entry < 0:
			entry = step
			crossing_z = z
			ward_on_entry = DuelWard.of(runner.wizard).up
			impulse = w.last.get("impulse", Vector3.ZERO)
			if mode == "ward":
				runner.unpress(guard)
		if made >= 0 and not reverse and lost < 0 and w.line.is_empty():
			lost = step
		if lab.ready_at.has(1) and not activated.has(lab.ready_at[1]):
			activated.append(lab.ready_at[1])
		if step == HZ * 3 + 60:
			runner.move_axis = Vector2.ZERO
	t.check(made > 0 and contacts.size() == 1 and blows.is_empty() and cs.events.size() == 1
			and not lab.ready_at.has(0) and w.flights.is_empty() and w.line.is_empty(), "one paid miss with no body hit")
	if not reverse:
		t.check(absf(float(lost - made) / HZ - float(w.cfg.life_s)) < 0.035, "natural wire expiry")
	if mode in ["lead", "ward"]:
		t.check(entry > made and entry < lost and crossing_z > first_z + 0.45, "real approach after the landing")
	if mode == "lead":
		t.check(not ward_on_entry and w.last.get("via") == "cross" and activated.size() == 1
				and impulse.z < -0.1 and impulse.y > 0.1, "one opposing lift from crossing")
	else:
		t.check(w.last.is_empty() and activated.is_empty(), mode + " gets no jolt")
		t.check(ward_on_entry if mode == "ward" else entry < 0, mode + " expected entry state")
		if mode == "stop":
			t.check(absf(pace[-1] - first_z) < 0.8, "stopped before the thread, losing ground")
	print("LANE_RESULT ", JSON.stringify({"mode":mode, "mana":cost, "speed":speed, "floor_tick":made,
			"entry_tick":entry, "expires_tick":lost, "ward":ward_on_entry, "direct":blows.size(),
			"controls":activated.size(), "jolt":impulse, "progress_3s":pace[HZ * 3] - fire.z}))
	await Kit.close(self, m)
	return {"entry":entry, "z":pace, "cost":cost}


func test_a_paid_floor_miss_contests_a_real_walk_and_has_answers() -> void:
	t.eq(Engine.physics_ticks_per_second, HZ, "fixed physics cadence")
	var lead := await _lane("lead")
	var wide := await _lane("wide")
	var reverse := await _lane("reverse")
	if t.check(not lead.is_empty() and not wide.is_empty() and not reverse.is_empty() and lead.entry > 0
			and lead.entry + 30 < lead.z.size(), "entry and both matched approaches observed"):
		t.check(is_equal_approx(lead.cost, wide.cost), "same hand and mana for both aims")
		var i: int = lead.entry - 1
		var through: float = lead.z[i + 30] - lead.z[i]
		var side: float = wide.z[i + 30] - wide.z[i]
		var dry: float = reverse.z[i + 30] - reverse.z[i]
		print("LANE_DELTA 250ms lead_m=", through, " wide_m=", side, " reverse_m=", dry, " difference_m=", side - through)
		t.check(side > 0.1 and dry > 0.1 and minf(side, dry) - through > 0.035,
				"runner loses actual forward progress in the next quarter second")
	await _lane("ward")
	await _lane("stop")
