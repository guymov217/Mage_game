extends "res://tests/duel_a_kit.gd"
## Exercise the real damage boundary, after contact but before the robe.
## Voxel counts depend on thresholds and are not a linear health pool.
const Kit := preload("res://tests/duel_c_kit.gd")
const ROOM := {"arena": "lake", "mode": "net", "party": true, "teams": true,
	"players": 4, "dedicated": true, "probe": true, "round_s": 120.0, "final_test_at_s": 90.0}


func test_one_blast_can_reach_friend_enemy_and_caster_without_mutating_the_event() -> void:
	var m := Kit.start(self, ROOM)
	if not t.check(m.score.size() == 4, "four private seats"):
		await Kit.close(self, m)
		return
	var hit := HitEvent.new()
	hit.school = "earth"
	hit.velocity = Vector3.RIGHT * 40.0
	hit.mass_kg = 1.0
	hit.radius_m = 2.0
	for source in 4:
		hit.caster_id = source
		for seat in 4:
			var f := m.wizard(seat).f
			var h := SpellHits.hit_dict(hit, f.torso, 30.0)
			var k := 0.5 if (source ^ 1) == seat else 1.0
			t.eq([h.impulse, h.blast_power, h.blast_radius], [30.0 * k, 40.0 * k, 2.0], "wound and blast share from %d to %d" % [source, seat])
	t.eq(hit.momentum(), 40.0, "no loss of physical momentum for later contacts")
	var victim := m.wizard(3).f
	hit.caster_id = -1
	t.eq(SpellHits.hit_dict(hit, victim.torso).impulse, 40.0, "unowned hazard")
	# The same part can receive both a friendly and a hostile contact this tick.
	var other := HitEvent.new()
	other.caster_id = 0
	other.school = "water"
	other.velocity = Vector3.FORWARD * 8.0
	other.mass_kg = 1.0
	hit.caster_id = 2
	var q := m.court.hits
	q.push(hit, victim, victim.torso, 30.0, victim.torso.global_position)
	q.push(other, victim, victim.torso)
	t.eq(q.size(), 2, "opposing casters never share a damage multiplier")
	# A friendly burn transfers less heat. Quenching remains useful.
	hit.heat = 1.0
	hit.wet = 0.0
	SpellHits.element_side(hit, victim, victim.torso, victim.torso.global_position)
	t.eq(m.court.matter.read(victim.torso).heat, 0.5, "half fire transfer")
	hit.heat = 0.0
	hit.wet = 1.0
	SpellHits.element_side(hit, victim, victim.torso, victim.torso.global_position)
	t.eq(m.court.matter.read(victim.torso).wet, 1.0, "can still douse a friend")
	await Kit.close(self, m)


func test_drawn_bolt_keeps_all_its_momentum_but_deals_half_to_a_partner() -> void:
	# Use the clear 12 m lane to compare the identical fire bolt to the same
	# defender, once with the team referee's mark and once without it.
	for paired in [true, false]:
		var m := Kit.start(self, {"mode": "net", "probe": true, "clear_lane": true,
			"round_s": 30.0, "final_test_at_s": 25.0})
		var c := m.court
		var victim := m.wizard(1).f
		if paired:
			m.wizard(0).f.set_meta("duel_side", 0)
			victim.set_meta("duel_side", 0)
		c.caster.frame_clock = true
		t.check(await Kit.fight(self, m), "both bowed")
		await Kit.steps(self, 36)
		await draw(c, stroke("M", "bolt", 0.23, 0.25, 2))
		var landed: Array[HitEvent] = []
		var wounds: Array[float] = []
		c.hits.landed.connect(func(ev: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary):
			if f == victim:
				landed.append(ev))
		var robe := HitChips.cloth
		HitChips.cloth = func(part: VoxelPart, at: Vector3, d: Vector3, J: float, school: String, kind: String) -> float:
			if part.fighter == victim:
				wounds.append(J)
			return float(robe.call(part, at, d, J, school, kind)) if robe.is_valid() else 1.0
		t.check(c.casting.fire({"point": victim.torso.global_position}), "launch a drawn bolt")
		for frame in 160:
			await get_tree().physics_frame
			if not landed.is_empty():
				break
		HitChips.cloth = robe
		if t.check(landed.size() == 1 and wounds.size() == 1 and c.solid.blows.size() == 1, "one real contact and wound"):
			var raw := float(c.solid.blows[0].J)
			t.eq(landed[0].caster_id, 0, "projectile retains the shooter's seat")
			t.check(raw > 0.0 and is_equal_approx(raw, landed[0].momentum()), "contact momentum conserved")
			t.check(is_equal_approx(wounds[0], raw * (0.5 if paired else 1.0)), "physical injury reaches cloth exactly once")
			print("TEAM bolt paired=", paired, " momentum=", raw, " wound=", wounds[0])
		await Kit.close(self, m)


func test_last_seat_keeps_its_ward_window_and_cannot_trigger_a_friendly_rune() -> void:
	var m := Kit.start(self, ROOM)
	if not t.check(m.score.size() == 4, "four private seats"):
		await Kit.close(self, m)
		return
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 30), "all bowed")
	await Kit.steps(self, 70)
	var guard := DuelWard.of(m.wizard(3))
	guard.set_host_rtt_ms(120.0)
	for seat in 3:
		DuelWard.of(m.wizard(seat)).set_host_rtt_ms(0.0)
	t.check(m.court.solid.ward_window.is_valid(), "a different player's ping cannot disable the fourth player's Ward")
	var incoming := SolidPieces.Piece.new()
	incoming.vel = -guard.facing()
	var target := m.wizard(3).f
	for seat in 4:
		incoming.caster = m.wizard(seat).f
		var ticks := DuelWard._bolt_window(incoming, target.torso)
		t.eq(ticks, guard.bolt_grace_ticks if seat != 3 else 0, "frontal contact from seat %d" % seat)
	t.check(guard.bolt_grace_ticks > 0, "positive grace")
	var feet := target.torso.global_position
	feet.y = 0.0
	var rune := RuneTrap.carve(m.court, "earth", feet, 1, 1.0, m.wizard(2).f)
	if t.check(is_instance_valid(rune), "rune created"):
		t.check(rune._foot_in(target) and rune._stepper() == null, "partner crosses the rune safely")
		rune.caster = m.wizard(0).f
		t.check(rune._stepper() == target, "the same foot triggers an enemy rune")
	# Beam contacts used to lose the source between the ray and the hit queue.
	var at := target.torso.global_position
	var ray := SpellPhysics.beam_contact(at + guard.facing(), at, m.wizard(2).f)
	if t.check(ray.get("fighter") == target, "beam sees the last player's body"):
		var hits: Array[HitEvent] = []
		m.court.hits.landed.connect(func(ev: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary):
			if f == target:
				hits.append(ev))
		var beam := SpellPhysics.beam_window(81, "water", 30.0, SpellContact.t("beam_agg_s"), 20.0, ray, {})
		m.court.hits.drain()
		if t.check(hits.size() == 1 and beam.get("body", false), "one real friendly beam tick"):
			t.eq(hits[0].caster_id, 2, "beam keeps its shooter's seat")
			t.check(is_equal_approx(SpellHits.hit_dict(hits[0], target.torso).impulse, float(beam.J) * 0.5), "beam damage halved once")
	await Kit.close(self, m)
