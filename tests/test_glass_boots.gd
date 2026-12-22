extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Glass := preload("res://scripts/duel/glass_boots.gd")
const Lab := preload("res://scripts/duel/school_bolt.gd")
const OPTIONS := {"mode":"bot", "party":true, "school_lab":true, "probe":true, "clear_lane":true,
	"round_s":120.0, "final_test_at_s":110.0, "school_symbols":["S"]}


func test_sliding_costs_braking_but_preserves_running() -> void:
	var v := Vector3.FORWARD * 3.0
	t.eq(Glass.traction(v, v), 1.0, "keep running")
	t.eq(Glass.traction(Vector3.ZERO, v), 0.15, "attempt to stop")
	t.eq(Glass.traction(-v, v), 0.15, "reverse")
	t.eq(Glass.traction(Vector3.RIGHT, v + Vector3.UP), 0.15, "cross a slide")


func _cast(m: DuelMatch, mirror: bool) -> bool:
	var cs: Caster = m.casters[0]
	var foe := m.wizard(1).f
	var form := "bolt" if mirror else "rune"
	var order := RecognitionResult.Polarity.MIRRORED if mirror else RecognitionResult.Polarity.NORMAL
	var pen := StrokeSynth.new(643)
	for attempt in 48:
		var path := pen.draw({"symbol":"S", "ending":form, "polarity":"mirrored" if mirror else "normal",
			"size":0.23, "speed":1.2, "noise":0.0, "events":true})
		var rec := cs.recognizer.recognize(path, cs.read_opts())
		if rec.ending != form or rec.quality != RecognitionResult.Quality.CLEAN or rec.glyphs.size() != 1 \
				or rec.subject().symbol != "S" or rec.subject().polarity != order:
			continue
		await draw(m.court, path)
		var at := foe.torso.global_position
		if not mirror:
			var feet := RuneTrap.feet_of(foe)
			if feet.size() != 2:
				return false
			at = ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5
			at.y = 0.0
		if cs.charge == null or not cs.fire({"point":at}):
			return false
		var s := cs.last_event.spec
		return s.subject == "alchemy" and s.form == form and s.polarity == order and cs.pool.mana < Tuning.f("mana.max")
	return false


func _exercise(ward: bool) -> void:
	var m := Kit.start(self, OPTIONS)
	if not t.check(await Kit.fight(self, m), "the laboratory opens"):
		await Kit.close(self, m)
		return
	var foe := m.wizard(1).f
	var id := foe.get_instance_id()
	var lab: Lab = m.court.get_node("PartyMagic").lab
	foe.teleport(Vector3(6, 0, -1.5), true)
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await Kit.steps(self, 48)
	if not t.check(await _cast(m, false), "paid, hand-drawn alchemy rune"):
		await Kit.close(self, m)
		return
	var original := Knockback.rune_ward_check
	if ward:
		Knockback.rune_ward_check = func(f: Fighter) -> float: return 80.0 if f == foe else -INF
	var base := float(foe.mods.accel)
	for frame in 120:
		await Kit.steps(self, 1)
		if lab.glass != null and lab.glass.boots.has(id):
			break
	Knockback.rune_ward_check = original
	if not t.check(lab.glass != null and lab.glass.boots.has(id), "real leg blows coat the boots"):
		await Kit.close(self, m)
		return
	var glass := lab.glass
	var row: Dictionary = glass.boots[id]
	var expected := 2.0 if ward else 4.0
	t.check(absf(float(row.end) - m.clock - expected) < 0.1, "Ward halves the existing status")
	var trap: RuneTrap = row.trap
	t.check(trap.record.bodies.size() == 1 and trap.record.bodies[0].blows > 0, "real foot contact and a leg hit")
	glass._coat(trap, foe, trap.record.bodies[0])
	t.check(glass.boots.size() == 1, "a second coating cannot stack")
	t.check(is_equal_approx(float(foe.mods.accel), base * 0.15), "actual idle braking falls to 15 percent")
	t.check(not glass.rinse(null, foe.torso.global_position, false), "a wall cannot rinse")
	t.check(not glass.rinse(null, Vector3(13, 0, 2), true), "a distant floor cannot rinse")
	var art := Glass.Glaze.new()
	m.court.add_child(art)
	art.fit(foe, false)
	art.paint(foe, true, expected)
	t.check(art.soles.size() == 2 and art.used >= 26 and art.used <= Glass.Glaze.CAP, "one bounded mesh, two boots")
	art.reduced = true
	art.paint(foe, true, expected)
	t.eq(art.used, 26, "reduced motion keeps the shoes without skating trails")
	art.queue_free()
	# Simulate a second surface taking its own share of traction.
	foe.mods.accel *= 0.8
	if ward:
		var shin: VoxelPart = RuneTrap.shins_of(foe)[0]
		glass._shatter(foe, shin, shin.global_position)
		t.check(glass.boots.has(id), "a knee impact misses the boot")
		var hit := HitEvent.new()
		hit.kind = "blunt"
		hit.school = "earth"
		hit.point = shin.to_global(Vector3.DOWN * shin.half_ext.y)
		hit.mass_kg = 0.1
		hit.velocity = Vector3.UP * 8.0
		HitQueue.current.push(hit, foe, shin)
		await Kit.steps(self, 3)
	else:
		await Kit.steps(self, 66)
		t.check(await _cast(m, true), "a mirrored S is a paid bolt")
		await Kit.steps(self, 90)
		t.check(m.clock < float(row.end), "counter reached the target before natural expiry")
	t.check(not glass.boots.has(id) and not RuneTrap.has_status(foe, "glassed"), "counter clears the mark")
	t.check(is_equal_approx(float(foe.mods.accel), base * 0.8), "only the glaze is removed")
	await Kit.close(self, m)


func test_drawn_rune_then_mirrored_bolt() -> void:
	await _exercise(false)


func test_ward_and_physical_ankle_hit() -> void:
	await _exercise(true)
