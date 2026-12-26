extends "res://tests/pair_wave_kit.gd"
## Cross-cast contacts. Every effect is a paid drawing. No synthetic touch,
## extra splash, actor immunity override or time extension.


func _paid(c: Node, id: String, seat: int, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.source.slot == seat and c.ev.stroke != null
		and c.ev.has_meta(&"unique_pair") and c.spec.form == form
		and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
		and (c.ev.blood_debt > 0.0 if c.spec.subject == "blood" else c.ev.mana_after < c.ev.mana_before),
		"%s %s paid by seat %d" % [id, form, seat])


func test_redwater_and_drizzle_soak_only_one_clot_coat() -> void:
	for id: String in ["redwater", "drizzle"]:
		var m := await lab_match(BOOK.clot, {"pairs_both_seats": true})
		await lane(m, 6.0)
		var f := m.wizard(0).f
		var shell := await cast_pair(m, BOOK.clot, "imbue", f.torso.global_position, 0.16)
		if _paid(shell, "clot", 0, "imbue") and t.check(shell.coat > 0.0, "the stone still protects me"):
			var shell_log: Dictionary = shell.told
			var hits := []
			m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
				if h.caster_id == 1 and who == f:
					hits.append(h))
			var rain := await rival_casts(m, BOOK[id])
			if _paid(rain, id, 1):
				var told: Dictionary = rain.told
				t.check(not shell_log.has("softened"), "no water from an approaching projectile")
				t.check(await until(HZ, func(): return shell_log.has("softened")), id + " dissolves the stone on contact")
				await Kit.steps(self, 18)
				t.check(hits.size() == 1 and not shell_log.has("shed"), "one physical hit, no competing coat response")
				if id == "drizzle":
					t.check(told.get("rain", 0) == 1 and not pairs_of(m).soaked(foot_of(f)), "the personal shower never wets the ground")
				else:
					t.check(told.has("pierced") and told.has("puddle"), "Redwater keeps its one dart and dye")
		await Kit.close(self, m)


func test_drizzle_renews_on_the_wearer_and_releases_a_real_joint() -> void:
	var m := await lab_match(BOOK.drizzle, {"pairs_both_seats": true})
	await lane(m, 6.0)
	var f := m.wizard(0).f
	var rain := await cast_pair(m, BOOK.drizzle, "imbue", f.torso.global_position, 0.16)
	if _paid(rain, "drizzle", 0, "imbue"):
		var cuff := await rival_casts(m, BOOK.clot)
		if _paid(cuff, "clot", 1):
			var logbook: Dictionary = cuff.told
			if t.check(await until(HZ, func(): return logbook.has("locked")), "Clot braces a real limb"):
				t.check(await until(HZ + 8, func(): return logbook.has("softened")), "the next fall of rain frees it")
				t.check(not logbook.has("expired") and not pairs_of(m).soaked(foot_of(f)), "neither a timeout nor a puddle")
	await Kit.close(self, m)


## Two hands draw concurrently and finish together. Neither player needs a
## longer fuse while the other draws a full combination.
func _cross(m: DuelMatch, id: String) -> Node:
	await lane(m, 6.0)
	m.casters[1].symbols = BOOK[id].duplicate()
	var sheets := [pair_stroke(m, BOOK.sunmote, "bolt"), pair_stroke(m, BOOK[id], "bolt")]
	var offsets := [1, 1]
	var ends := []
	for st: Stroke in sheets:
		ends.append(ceili(maxf(st.released_at, st.times[-1]) * HZ))
	var count := maxi(ends[0], ends[1])
	for tick in count:
		for seat in 2:
			var frame: int = tick + 1 - (count - ends[seat])
			if frame <= 0:
				continue
			var ci: CasterInput = m.inputs[seat]
			var st: Stroke = sheets[seat]
			if frame == 1:
				ci.press(ci.wand_hand())
			var i: int = offsets[seat]
			while i < st.size() and st.times[i] <= float(frame) / HZ:
				ci.look(st.points[i] - st.points[i - 1])
				i += 1
			offsets[seat] = i
		await frames(1)
	for seat in 2:
		var ci: CasterInput = m.inputs[seat]
		ci.unpress(ci.wand_hand())
	await Kit.steps(self, 6)
	var rival: CasterInput = m.inputs[1]
	if not t.check(rival.charged() and m.court.caster.charged(), "two paid Bolts waiting"):
		return null
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	rival.press(rival.wand_hand())
	await frames(2)
	rival.unpress(rival.wand_hand())
	await Kit.steps(self, 2)
	var c: Node = pairs_of(m).last
	return c if _paid(c, id, 1) else null


func _fire(m: DuelMatch) -> Node:
	await tap(m.court, m.court.caster.wand_hand())
	await Kit.steps(self, 1)
	var c: Node = pairs_of(m).last
	return c if _paid(c, "sunmote", 0) else null


func test_sunmote_intercepts_only_the_wisp_on_its_actual_path() -> void:
	for direct: bool in [false, true]:
		var m := await duel()
		var rain := await _cross(m, "drizzle")
		if is_instance_valid(rain) and t.check(not rain.thrown.is_empty(), "a real flying wisp"):
			var p: SolidPieces.Piece = rain.thrown.front()
			var dir := p.vel.normalized()
			var told: Dictionary = rain.told
			aim_at(m, m.wizard(1).f.torso.global_position)
			# Only position the crossing. Keep the projectile, velocity,
			# owner, both charges and optical ray from the live match.
			var tip := m.wizard(0).tip()
			var end: Vector3 = m.casters[0].aim_at().point
			p.pos = tip.lerp(end, 0.55) + UP * (0.0 if direct else 0.65)
			var sun := await _fire(m)
			if is_instance_valid(sun):
				t.eq(sun.told.has("deflected"), direct, "the real ray stops only on the wisp")
				t.eq(told.has("turned"), direct, "the near miss does not trigger a radial counter")
				if direct:
					t.check(rain.look.bright and p.vel.normalized().dot(dir) < 0.85, "revealed and physically turned")
					t.check(not sun.told.has("pit") and sun.struck.is_empty(), "no extra hit through the intercept")
				else:
					t.check(sun.told.has("pit") and not rain.look.bright, "the near miss reaches the body")
		await Kit.close(self, m)


func test_sunmote_releases_the_affected_camera_on_body_contact() -> void:
	var m := await duel()
	var blind := await _cross(m, "blind_spot")
	if is_instance_valid(blind):
		var logbook: Dictionary = blind.told
		var viewers: Dictionary = blind.vision.viewers
		if t.check(await until(HZ, func(): return logbook.has("lost")) and viewers.size() == 1, "one real viewer lost the rival"):
			aim_at(m, m.wizard(1).f.torso.global_position)
			var sun := await _fire(m)
			if is_instance_valid(sun):
				t.check(sun.told.has("pit") and logbook.has("restored") and viewers.is_empty(), "the same light hit restores the viewer")
	await Kit.close(self, m)
