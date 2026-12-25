extends "res://tests/pair_duel_kit.gd"
## Steam, magma and mud, both ways round (docs/tech/pairs_plan.md, wave 1 batch A), drawn in the ordinary duel of seven schools.


func plain(o := {}) -> DuelMatch:
	var opts := {"book": []}
	opts.merge(o, true)
	return await duel(opts)


func test_every_form_reaches_him() -> void:
	for id: String in WAVE:
		for form: String in Pairs.forms_of(BOOK[id]):
			await _form(id, form)


func _form(id: String, form: String) -> void:
	var story: bool = form in ["raise", "imbue"]
	var m: DuelMatch = await lab_match(BOOK[id]) if story else await plain()
	await lane(m, 2.6 if form in ["burst", "nova"] else 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	var whole := _voxels(f)
	var spot := foot if form in ["rune", "raise"] else (foot - Vector3(1.0, 0, 0) if form == "wall" else f.torso.global_position)
	if form == "rune":
		f.teleport(foot + Vector3(0, 0, -2.4), true)
	if form == "raise":
		spot = foot - Vector3(1.6, 0, 0.8)
	var c := await cast_pair(m, BOOK[id], form, spot, 0.16 if form == "imbue" else 0.23)
	if t.check(c != null and c.spec.form == form, "%s %s is a live cast" % [id, form]):
		var told: Dictionary = c.told
		var J: float = c.budget
		if form == "rune":
			await Kit.steps(self, HZ)
			t.check(c.struck.is_empty(), "%s: the trap waits" % id)
			f.teleport(foot, true)
		if form == "imbue":
			await Kit.steps(self, 30)
			var h := HitEvent.new()
			h.caster_id = 1
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3(-9, 0, 0)
			h.mass_kg = 1.0
			HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3(0.1, 0, 0), 77, Vector3(-1, 0, 0))
		if form == "raise" and id == "mud_pool":
			await Kit.steps(self, HZ)
			f.teleport(spot + Vector3(1.0, 0, 0), true)       # (he comes near the heap)
		if form == "wall":
			await Kit.steps(self, HZ / 2)
			f.teleport(spot + Vector3(0.25, 0, 0), true)
		var fast := 0.0
		var most := 0
		var t0 := Time.get_ticks_usec()
		var n := 0
		for i in roundi((4.5 if form == "raise" else 2.5) * HZ):
			await get_tree().physics_frame
			n += 1
			if not f.alive:
				break
			fast = maxf(fast, f.torso.linear_velocity.length())
			most = maxi(most, whole - _voxels(f))
		if form == "beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
		var spent: float = c._given.get(f.get_instance_id(), 0.0) if is_instance_valid(c) else -1.0
		print("WAVE %-12s %-6s  %.1f of %.0f N s, %.1f m/s, voxels %d, blood %.0f, %.2f ms/step, %s" % [id, form, spent, J, fast, most, f.blood, (Time.get_ticks_usec() - t0) / 1000.0 / n, told.keys()])
		t.check(f.alive, "%s %s: he lives" % [id, form])
		if form != "imbue":
			t.check(fast > 0.7, "%s %s moves him: %.1f m/s" % [id, form, fast])
			t.check(most > 0 or (id == "mud_pool" and form == "rune"), "%s %s takes voxels: %d" % [id, form, most])
		else:
			t.check(told.keys().any(func(k): return k in ["burst_coat", "blew", "shed"]), "%s: the coat answers the blow" % id)
	await Kit.close(self, m)
