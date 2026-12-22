extends "res://tests/duel_a_kit.gd"
## One paid Bolt and the same ordinary sidestep after its first body hit.
## No dodge, aim override, forced hit or repositioning during the exchange.
const Kit := preload("res://tests/duel_c_kit.gd")
const Route := preload("res://tests/spell_route.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Pulse := preload("res://scripts/duel/school_resonance.gd")
const HZ := 120
const WAIT := 18
const WALK := 90


func _reflector(c: Courtyard, target: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(4.2, 2.6, 0.12)
	shape.shape = slab
	body.add_child(shape)
	body.collision_layer = VoxelPart.LAYER_WORLD
	c.add_child(body)
	body.global_position = Vector3(target.x, 1.3, target.z - 2.35)
	return body


func _aim(c: Courtyard, target: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var delta := target - cam.global_position
		cam.yaw = atan2(delta.x, delta.z)
		cam.pitch = atan2(delta.y, Vector2(delta.x, delta.z).length())
		cam.place(0.0)


func _release(m: DuelMatch, w: Route.Witness, row: Dictionary) -> CastEvent:
	var ids := ["hourglass", "three_arcs"] if row.order[0] == "time" else ["three_arcs", "hourglass"]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(ids[-1])
	var path := pen.draw({"symbols":ids, "ending":"bolt", "noise":0.0, "size":0.23,
		"speed":1.2, "comma_s":0.55, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size})
	var c := m.court
	var ci := c.caster
	w.watch(m)
	_aim(c, w.foe.torso.global_position)
	await draw(c, path, ci.wand_hand())
	if not t.check(ci.charged() and w.strokes.size() == 1 and w.refused.is_empty(), "one charged stroke"):
		return null
	var ev := c.casting.charge.ev as CastEvent
	await frames(15)
	var target := w.foe.torso.global_position
	row.range_m = snappedf(target.distance_to(m.wizard(0).f.torso.global_position), 0.001)
	_aim(c, target)
	await tap(c, ci.wand_hand())
	if not t.check(ev != null and ev.stroke == w.strokes[0] and w.casts == [ev] and w.releases == [ev] \
			and not ev.auto_fired and ev.fired_at > ev.charged_at and ev.charged_at >= 0.0 \
			and ev.slot == 0 and ev.caster == m.wizard(0) and ev.lock_point.distance_to(target) < 0.5, "one aimed release"):
		return null
	row.mana = ev.mana_before - ev.mana_after
	t.check(row.mana > 0.0 and is_equal_approx(row.mana, ev.spec.mana_cost) and ev.blood_debt == 0.0, "full price")
	t.eq([ev.spec.subject, ev.spec.payload], row.order, "actual order")
	if not t.check(Pulse.matches(ev) and ev.result.glyphs.size() == 2 and w.ticket == "resonance" \
			and w.launch_serial == w.serial_before + 1 and w.launch_serial == w.lab.serial \
			and w.effects.is_empty() and is_instance_valid(w.lab.resonance), "one clean resonance ticket"):
		return null
	t.eq([ev.result.glyphs[0].symbol, ev.result.glyphs[1].symbol], ids, "recognized both symbols")
	return ev


func _exchange(m: DuelMatch, row: Dictionary) -> void:
	var c := m.court
	c.caster.human = false
	c.caster.frame_clock = true
	c.magister.frame_clock = true
	var f := m.wizard(1).f
	var defender: CasterInput = m.inputs[1]
	# Set the six-metre lane before either wizard takes a physics step.
	# After the bow the old foot anchors would pull a moved body back
	# towards its previous stance. Keep its spawn height on the flat lane.
	var start_mark := (c.spawns[0] as Marker3D).global_position
	var end_mark := (c.spawns[1] as Marker3D).global_position
	f.teleport(start_mark.lerp(end_mark, 0.5))
	if not t.check(await Kit.fight(self, m), "live offline School Lab"):
		return
	await Kit.steps(self, 48)
	var wall := _reflector(c, f.torso.global_position)
	await Kit.steps(self, 4)
	var pace := float(f.mods.speed)
	var w := Route.Witness.new()
	var hits := []
	c.hits.landed.connect(func(hit: HitEvent, victim: Fighter, part: VoxelPart, _res: Dictionary):
		hits.append({"tick":Engine.get_physics_frames(), "fighter":victim, "school":hit.school,
			"slot":hit.caster_id, "form":hit.spell_name, "part":str(part.part_name), "at":hit.point,
			"dir":hit.velocity.normalized(), "ns":hit.velocity.length() * hit.mass_kg}))
	var ev := await _release(m, w, row)
	if ev == null:
		return
	t.check(absf(row.range_m - 6.0) < 0.1, "six-metre firing lane")
	var spell := w.lab.resonance
	var first := w.trial_body
	var shell: bool = row.order[0] == "time"
	if not t.check(first != null and w.owns_body(ev, first) and first.school == ev.spec.subject \
			and first.caster == ev.caster.f and spell.shell == shell, "the paid outbound body"):
		return
	for i in HZ:
		if w.contacts.has(first):
			break
		await Kit.steps(self, 1)
	if not t.check(w.contacts.has(first) and w.contacts[first].hit_target and w.carrier_landed \
			and hits.size() == 1 and spell.stage == ("shell" if shell else "wall"), "first contact starts the response"):
		return
	if not shell:
		t.check(spell.wall.get("collider") == wall, "real reflector behind the same victim")
	row.first_ticks = w.contacts[first].travel_ticks
	row.first_part = hits[0].part
	var first_tick: int = hits[0].tick
	var start := f.torso.global_position
	var speed_low := pace
	var reply_tick := -1
	var slow_ticks := 0
	var walk_ticks := 0
	# The defender sees the contact, then waits 150 ms. Sample before
	# the wall is allowed to fire, so its return cannot move the ruler.
	for i in HZ * 2:
		await Kit.steps(self, 1)
		var age := Engine.get_physics_frames() - first_tick
		if age == WAIT:
			start = f.torso.global_position
			if row.walk:
				defender.move_axis = Vector2(Vector3.RIGHT.dot(defender.cam.flat_right()),
					Vector3.RIGHT.dot(defender.cam.flat_forward()))
		if age >= WAIT and age < WAIT + WALK and not defender.move_axis.is_zero_approx():
			walk_ticks += 1
		if age == WAIT + WALK:
			defender.move_axis = Vector2.ZERO
			row.side_m = snappedf(f.torso.global_position.x - start.x, 0.001)
			t.eq(hits.size(), 1, "no early return during the measurement")
		if spell.stage == "back" and reply_tick < 0:
			reply_tick = age
		speed_low = minf(speed_low, float(f.mods.speed))
		if float(f.mods.speed) < pace - 0.001:
			slow_ticks += 1
	defender.move_axis = Vector2.ZERO
	row.input_ticks = walk_ticks
	row.slow_ticks = slow_ticks
	row.min_speed_k = snappedf(speed_low / pace, 0.001)
	row.reply_ticks = reply_tick
	row.second_hit_ticks = int(hits[1].tick) - first_tick if hits.size() >= 2 else -1
	row.result = spell.last.result
	row.hits = hits.size()
	t.eq(walk_ticks, WALK if row.walk else 0, "matched walk input duration")
	t.check(row.has("side_m") and (row.side_m > 0.30 if row.walk else absf(row.side_m) < 0.12), "measured real sidestep or still control")
	t.check(spell.stage.is_empty() and is_equal_approx(float(f.mods.speed), pace), "effect ended and speed restored")
	t.check(w.casts == [ev] and w.releases == [ev] and w.reactions == row.order and w.lab.serial == w.launch_serial,
		"one release, one ordered response, no extra charge")
	var total := 0.0
	for hit: Dictionary in hits:
		t.check(hit.fighter == f and hit.slot == 0 and hit.school == ev.spec.subject and hit.form == "bolt" and hit.ns > 0.0,
			"each physical hit belongs to the same attack and victim")
		total += float(hit.ns)
	row.applied_ns = snappedf(total, 0.001)
	row.budget_ns = snappedf(float(spell.last.budget), 0.001)
	t.check(total <= float(spell.last.budget) + 0.001 and spell.last.lead + spell.last.reply <= spell.last.budget + 0.001,
		"both impacts share one momentum budget")
	if shell:
		t.check(spell.last.slow and slow_ticks > 0 and is_equal_approx(speed_low, pace * float(spell.cfg.pace_k)),
			"the time shell actually lowered movement speed")
		t.check(spell.last.fast and row.result == "clear" and hits.size() == 1 and w.lab.last_body == first and reply_tick == -1,
			"directly struck wizard is never struck again by the shell")
		return
	var back := w.lab.last_body
	if not t.check(back != null and back != first and back.cast == w.launch_serial and back.owner_id == back.cast \
			and back.caster == first.caster and back.school == first.school and back.on_contact.get_object() == spell \
			and back.has_meta(&"school_trial") and reply_tick >= roundi(float(spell.cfg.delay_s) * HZ) - 1,
			"same-cast return really launched after the warning"):
		return
	t.eq(slow_ticks, 0, "wall echo has no shell slowdown")
	if row.walk:
		t.check(hits.size() == 1 and row.result == "miss" and not w.contacts.has(back), "the return crossed the vacated lane")
	else:
		t.check(hits.size() == 2 and row.result == "returned" and w.contacts.has(back) and w.contacts[back].hit_target \
			and hits[0].dir.dot(hits[1].dir) < 0.0 and row.second_hit_ticks > reply_tick, "second real blow from behind")


func test_sidestep_avoids_the_echo_but_loses_distance_in_the_shell() -> void:
	if not t.eq(Engine.physics_ticks_per_second, HZ, "120 Hz test clock"):
		return
	var gain := {}
	for order: Array in [["sound","time"], ["time","sound"]]:
		var pair := []
		for walk in [false, true]:
			var m := Kit.start(self, {"mode":"bot", "foe":"dummy", "party":true, "school_lab":true,
				"school_symbols":["three_arcs","hourglass"], "arena":"courtyard", "clear_lane":true,
				"headless":true, "probe":true, "seed":7, "round_s":120.0, "final_test_at_s":110.0})
			var row := {"order":order, "walk":walk, "wait_ticks":WAIT}
			await _exchange(m, row)
			await Kit.close(self, m)
			print("ORDAN_ORDER_MOTION ", JSON.stringify(row))
			if row.has("side_m"):
				pair.append(row)
		if not t.eq(pair.size(), 2, "both observations available"):
			continue
		t.check(absf(pair[0].range_m - pair[1].range_m) < 0.1 and pair[0].first_part == pair[1].first_part \
			and is_equal_approx(pair[0].mana, pair[1].mana), "matched first hit and price within each order")
		gain[order[0]] = float(pair[1].side_m) - float(pair[0].side_m)
	if gain.size() == 2:
		t.check(gain.sound > gain.time + 0.05, "same walk command covers less ground inside the time shell")
