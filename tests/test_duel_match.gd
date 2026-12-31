extends Node
## The duel's round controller (docs/DESIGN.md "מצבים", "לולאות המשחק", "אישיות: קידה", "בדיקת חורים: קרב שלא נגמר";
## docs/tech/duel_core.md 4.4 and package C), on short rounds against a scripted dummy:
## - the bow: a press from each starts the fight early, else duel.bow_timeout_s; it locks casting and walking;
## - the final test doubles the refill, seals both Wards, and the world says it (bells, flare, palms; R6/R7 hooks logged);
## - best of three ends at 2; draw-draw-draw is a drawn match; 1-1 plus a draw a drawn match; 1-0 plus two draws a win;
## - the next round: bodies whole, pools full, a new court; every `.current` belongs to it and no static holds a freed id;
## - the same seed gives the same round log (one short round);
## - offline a hit asks FeelService for a stop that holds Engine.time_scale (both bodies), networked never; the round's end
##   slow motion goes through base_time_scale;
## - no stroke or charged spell survives a round's end;
## - the replay tape holds duel.replay_s of both bodies and the trace.

const Kit := preload("res://tests/duel_c_kit.gd")

var t


func _round_over(m: DuelMatch, n := 360) -> bool:
	for i in n:
		if m.phase == "over" or m.phase == "match_over":
			return true
		await get_tree().physics_frame
	return m.phase == "over" or m.phase == "match_over"


func test_the_bow() -> void:
	var m := Kit.start(self)
	t.eq(m.phase, "bow", "a round opens with the bow")
	var ci0: CasterInput = m.inputs[0]
	var ci1: CasterInput = m.inputs[1]
	ci1.move_axis = Vector2(0, 1)
	await Kit.steps(self, 30)
	t.check(ci0.holds.has("bow") and ci1.holds.has("bow") and not ci0.can_begin(ci0.wand_hand()), "the bow holds both: no stroke begins")
	t.check((m.wizard(1) as Wizard).move_world.length() < 1e-4, "and nobody walks (%.3f)" % (m.wizard(1) as Wizard).move_world.length())
	ci0.press(ci0.wand_hand())
	ci0.unpress(ci0.wand_hand())
	await Kit.steps(self, 2)
	t.check(m.bowed[0] and m.phase == "bow" and not ci0.drawing, "his press is his bow (no stroke); the foe has not bowed")
	ci1.press(ci1.wand_hand())
	await Kit.steps(self, 2)
	t.check(m.phase == "fight", "both bowed: the fight starts at once (%s)" % m.phase)
	t.check(not ci0.holds.has("bow") and not ci1.walk_mods.has("bow") and ci0.can_begin(ci0.wand_hand()), "and nothing holds them")
	await Kit.steps(self, 20)
	t.check((m.wizard(1) as Wizard).move_world.length() > 0.1, "he walks now")
	var bells := m.events.filter(func(e: Dictionary) -> bool: return e.what == "duel_bell")
	t.eq(bells.size(), Tuning.i("duel.bells"), "three bells toll during the bow")
	await Kit.close(self, m)
	# Nobody bows: the fight starts at the timeout.
	var m2 := Kit.start(self)
	var n := 0
	while m2.phase == "bow" and n < 600:
		await get_tree().physics_frame
		n += 1
	var want := int(round(Tuning.f("duel.bow_timeout_s") * Engine.physics_ticks_per_second))
	t.check(absi(n - want) <= 2, "nobody bowed: the fight starts after duel.bow_timeout_s (%d steps, %d wanted)" % [n, want])
	await Kit.close(self, m2)


func _gain(pool: ManaPool, n: int) -> float:
	pool.mana = 20.0
	pool.last_cast_time = -1.0e9
	var m0 := pool.mana
	for i in n:
		await get_tree().physics_frame
	return pool.mana - m0


func test_the_final_test() -> void:
	var m := Kit.start(self, {"round_s": 4.0, "final_test_at_s": 2.0})
	await Kit.fight(self, m)
	var pools := [(m.casters[0] as Caster).pool, (m.casters[1] as Caster).pool]
	var before: float = await _gain(pools[1], 60)
	t.check(not pools[0].final_test and not (DuelWard.of(m.wizard(0)) as DuelWard).sealed, "before it: no final test, the Ward free")
	t.check(await Kit.wait_phase(self, m, "final_test", 360), "the final test begins at final_test_at_s")
	t.check(absf(m.clock - m.final_test_at_s()) < 0.02, "at %.3f s" % m.clock)
	var after: float = await _gain(pools[1], 60)
	print("   refill in 0.5 s: %.2f before, %.2f in the final test" % [before, after])
	t.check(before > 0.0 and absf(after / before - Tuning.f("duel.final_test_mana_regen")) < 0.05, "the refill doubles (%.2f -> %.2f)" % [before, after])
	for s in 2:
		var wd := DuelWard.of(m.wizard(s))
		t.check(pools[s].final_test and wd != null and wd.sealed and not wd.up, "slot %d: his pool is in the final test, his Ward sealed" % s)
	var said := m.events.map(func(e: Dictionary) -> String: return String(e.what))
	for w: String in ["duel_final_bell", "music_final_test", "academy_ward_flare", "palm_runes_seal"]:
		t.check(said.has(w), "the world says it: %s" % w)
	await Kit.close(self, m)


func test_the_match_end_rules() -> void:
	# (pure: the score after the rounds played)
	t.eq(DuelMatch.match_result([2, 0], 2, 2, 3), 0, "2-0 after two: a win")
	t.eq(DuelMatch.match_result([1, 1], 2, 2, 3), -2, "1-1 after two: it goes on")
	t.eq(DuelMatch.match_result([0, 0], 3, 2, 3), -1, "draw-draw-draw: a drawn match")
	t.eq(DuelMatch.match_result([1, 1], 3, 2, 3), -1, "1-1 plus a draw: a drawn match")
	t.eq(DuelMatch.match_result([1, 0], 3, 2, 3), 0, "1-0 plus two draws: a win")
	t.eq(DuelMatch.match_result([0, 1], 3, 2, 3), 1, "0-1 plus two draws: the foe wins")
	t.eq(DuelMatch.match_result([1, 2], 3, 2, 3), 1, "1-2: the foe wins")


func test_best_of_three_ends_at_two_and_the_next_round_is_whole() -> void:
	var m := Kit.start(self)
	var ended := []
	m.match_ended.connect(func(w: int, sc: Array) -> void: ended.append([w, sc]))
	await Kit.fight(self, m)
	var old := m.court
	var old_ids := []
	for w: Wizard in old.wizards:
		old_ids.append(w.f.get_instance_id())
	# Round 1: the foe is maimed and the player spent; then the foe falls.
	var fb := (m.wizard(1) as Wizard).f
	Kit.both_hands_off(fb)
	(m.casters[0] as Caster).pool.mana = 10.0
	t.check(await _round_over(m, 120), "round 1 ends")
	t.check(await Kit.wait_round(self, m, 2), "round 2 is built")
	t.check(not is_instance_valid(old), "the old court is freed")
	t.check(m.court != old and m.court.is_inside_tree(), "a new court")
	var whole := true
	for w: Wizard in m.court.wizards:
		for p: VoxelPart in w.f.parts:
			if p.severed or p.missing:
				whole = false
	t.check(whole, "the bodies are whole again")
	for s in 2:
		t.check(absf((m.casters[s] as Caster).pool.mana - Tuning.f("mana.max")) < 1e-3, "slot %d's pool is full" % s)
	for pair: Array in [["Knockback", Knockback.current], ["HitQueue", HitQueue.current], ["Matter", Matter.current], ["SolidPieces", SolidPieces.current], ["ClothLayer", ClothLayer.current]]:
		var cur: Node = pair[1]
		t.check(cur != null and is_instance_valid(cur) and m.court.is_ancestor_of(cur), "%s.current belongs to the new court" % pair[0])
	for pair: Array in [["Knockback.own_push", Knockback.own_push], ["Knockback._added", Knockback._added], ["DuelWard.by_fighter", DuelWard.by_fighter], ["DuelDodge.by_fighter", DuelDodge.by_fighter], ["RuneTrap._status", RuneTrap._status], ["RuneTrap._cc_until", RuneTrap._cc_until], ["RuneTrap._reacts", RuneTrap._reacts], ["RuneTrap._roots", RuneTrap._roots], ["RuneTrap._wobble", RuneTrap._wobble]]:
		var stale := (pair[1] as Dictionary).keys().filter(func(id) -> bool: return not is_instance_id_valid(int(id)) or old_ids.has(int(id)))
		t.check(stale.is_empty(), "%s holds no freed id (%d)" % [pair[0], stale.size()])
	for s in 2:
		t.check(DuelWard.of(m.wizard(s)) != null and DuelDodge.of_fighter((m.wizard(s) as Wizard).f) != null, "slot %d has his Ward and dash again" % s)
	# Round 2: the foe falls again: 2-0, the match is over.
	await Kit.fight(self, m)
	(m.wizard(1) as Wizard).f.die("decap")
	await _round_over(m, 10)
	await Kit.wait_phase(self, m, "match_over", 240)
	t.check(m.phase == "match_over" and ended.size() == 1 and int(ended[0][0]) == 0 and ended[0][1] == [2, 0], "best of three ends at 2 (%s)" % str(ended))
	t.eq(m.round_i, 2, "no third round")
	await Kit.close(self, m)


func test_draw_draw_draw_is_a_drawn_match() -> void:
	var m := Kit.start(self, {"round_s": 0.5, "final_test_at_s": 0.4})
	var ended := []
	m.match_ended.connect(func(w: int, sc: Array) -> void: ended.append([w, sc]))
	for r in 3:
		await Kit.fight(self, m)
		await Kit.wait_phase(self, m, "over" if r < 2 else "match_over", 360)
	await Kit.wait_phase(self, m, "match_over", 240)
	t.check(ended.size() == 1 and int(ended[0][0]) == -1 and ended[0][1] == [0, 0], "three drawn rounds: a drawn match at 0-0 (%s)" % str(ended))
	t.eq(m.rounds.map(func(i: Dictionary) -> String: return String(i.cause)), ["draw", "draw", "draw"], "three time-out draws")
	t.eq(m.round_i, Tuning.i("duel.max_rounds"), "it ends after duel.max_rounds")
	await Kit.close(self, m)


## A physics world of its own for each round, as the runner gives each test and duel_core.md each round of a bot series: the
## engine works contacts and joints in the order of the bodies' slots, and the first match's freed bodies leave them in another
## order. In one shared world the second man's pose left the first's on the very first tick.
func _one_round(sd: int) -> Array:
	var before := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	before = null
	await get_tree().process_frame
	await get_tree().physics_frame
	var m := Kit.start(self, {"seed": sd, "round_s": 1.5, "final_test_at_s": 1.0, "max_rounds": 1})
	await Kit.fight(self, m)
	await Kit.steps(self, 30)
	Kit.cut((m.wizard(1) as Wizard).f, "L")
	await Kit.steps(self, 10)
	Kit.cut((m.wizard(0) as Wizard).f, "R", 18.0)
	await Kit.wait_phase(self, m, "match_over", 600)
	var out := [JSON.stringify(m.round_log), JSON.stringify(m.rounds), _poses(m)]
	await Kit.close(self, m)
	return out


## Every part of both bodies where the round left it, bit for bit.
func _poses(m: DuelMatch) -> PackedByteArray:
	var all := []
	for seat in 2:
		for p: VoxelPart in m.wizard(seat).f.parts:
			if is_instance_valid(p):
				all.append([p.part_name, p.alive_count, p.global_transform, p.linear_velocity, p.angular_velocity])
	return var_to_bytes(all)


func test_the_same_seed_gives_the_same_round_log() -> void:
	var a: Array = await _one_round(11)
	var b: Array = await _one_round(11)
	print("   %s" % a[1])
	t.check(a.slice(0, 2) == b.slice(0, 2), "the same seed, the same round: the same log and the same voxels lost")
	t.check((a[2] as PackedByteArray).size() > 1000 and a[2] == b[2], "and both men stand in the same pose, bit for bit")
	if a != b:
		print("   a: %s\n   b: %s" % [a.slice(0, 2), b.slice(0, 2)])
	t.check(String(a[1]).contains("\"time\"") or String(a[1]).contains("\"draw\""), "the round went to the time")


func test_offline_hitstop_holds_the_bodies_networked_never() -> void:
	var m := Kit.start(self, {"drive_time_scale": true})
	await Kit.fight(self, m)
	var fs := m._feel()
	t.check(fs != null and fs.mode == FeelService.Mode.OFFLINE and fs.drive_time_scale, "offline: FeelService drives the time scale")
	var frames := fs.hit(Tuning.f("cover.strong_hit_J") * 4.0, {"great": true})
	var klass := int((fs.stops[-1] as Dictionary).klass)
	print("   offline stop: class %d, %d frames, time scale %.3f" % [klass, frames, Engine.time_scale])
	t.check(frames > 0 and Engine.time_scale < 0.5, "a great hit stops both bodies: the physics' time scale dips (%.3f)" % Engine.time_scale)
	for i in 40:
		await get_tree().process_frame
	t.check(absf(Engine.time_scale - 1.0) < 1e-3, "and comes back (%.3f)" % Engine.time_scale)
	# The round's end: slow motion through base_time_scale, then back.
	(m.wizard(1) as Wizard).f.die("decap")
	await _round_over(m, 10)
	t.check(absf(fs.base_time_scale - Tuning.f("duel.round_end_slowmo_scale")) < 1e-4, "the round's end runs slow through base_time_scale (%.2f)" % fs.base_time_scale)
	await Kit.steps(self, int(Tuning.f("duel.round_end_slowmo_s") * 120.0) + 4)
	t.check(absf(fs.base_time_scale - 1.0) < 1e-4, "then back to 1")
	await Kit.close(self, m)
	var n := Kit.start(self, {"mode": "net", "drive_time_scale": true})
	await Kit.fight(self, n)
	var fn := n._feel()
	t.check(fn.mode == FeelService.Mode.NETWORKED and not fn.drive_time_scale, "networked: FeelService never drives the time scale")
	var nframes := fn.hit(Tuning.f("cover.strong_hit_J") * 4.0, {"great": true})
	t.check(nframes == 0 and not fn.frozen and fn.stops.is_empty(), "networked: no stop in the picture or the simulation")
	await get_tree().process_frame
	t.check(absf(Engine.time_scale - 1.0) < 1e-4, "a hit never stops the simulation (%.3f)" % Engine.time_scale)
	(n.wizard(1) as Wizard).f.die("decap")
	await _round_over(n, 10)
	t.check(absf(fn.base_time_scale - 1.0) < 1e-4, "and no slow motion")
	await Kit.close(self, n)


func test_no_stroke_or_charge_survives_the_round() -> void:
	var m := Kit.start(self)
	await Kit.fight(self, m)
	await Kit.steps(self, 20)
	var ci: CasterInput = m.inputs[0]
	var cs: Caster = m.casters[0]
	ci.press(ci.wand_hand())
	for i in 6:
		ci.look(Vector2(12, 4))
		await get_tree().physics_frame
	t.check(ci.drawing, "he is drawing")
	var mana := cs.pool.mana
	(m.wizard(1) as Wizard).f.die("decap")
	await _round_over(m, 10)
	await Kit.steps(self, 2)
	t.check(not ci.drawing and ci.cancel_reason == "round", "the round's end cancels his stroke (%s)" % ci.cancel_reason)
	t.check(Caster.FREE_CANCEL.has("round") and absf(cs.pool.mana - mana) < 1e-3, "for free")
	t.check(cs.charge == null and (m.casters[1] as Caster).charge == null, "no charged spell is left")
	t.check(ci.holds.has("round_over") and not ci.can_begin(ci.wand_hand()), "and nothing begins until the next round")
	await Kit.close(self, m)


func test_the_replay_tape() -> void:
	var m := Kit.start(self, {"round_s": 4.5, "final_test_at_s": 4.0, "max_rounds": 1})
	await Kit.fight(self, m)
	# Record more than a full tape so that this tests the rolling window.
	await Kit.steps(self, int(ceil(Tuning.f("duel.replay_s") * Engine.physics_ticks_per_second)))
	var ci: CasterInput = m.inputs[0]
	ci.press(ci.wand_hand())
	for i in 30:
		ci.look(Vector2(10, 6) if i < 15 else Vector2(-6, 10))
		await get_tree().physics_frame
	ci.unpress(ci.wand_hand())
	var tape: Array = []
	await Kit.steps(self, 30)
	(m.wizard(1) as Wizard).f.die("heart")
	await _round_over(m, 10)
	var rp := m.replay
	tape = rp.tape
	var keep := Tuning.f("duel.replay_s")
	var dt := 1.0 / Tuning.f("duel.replay_hz")
	print("   tape: %d samples over %.2f s" % [tape.size(), rp.tape_s()])
	t.check(rp.tape_s() >= keep - 2.0 * dt and rp.tape_s() <= keep + 1e-3, "it holds duel.replay_s (%.2f s)" % rp.tape_s())
	var parts_ok := true
	for fr: Dictionary in tape:
		for s in 2:
			if (fr.bodies[s] as Array).size() != (m.wizard(s) as Wizard).f.parts.size():
				parts_ok = false
	t.check(parts_ok, "every sample holds both bodies, every part")
	var traced := tape.filter(func(fr: Dictionary) -> bool: return not (fr.traces[0] as Dictionary).is_empty())
	t.check(traced.size() > 0, "and the player's trace while it showed (%d samples)" % traced.size())
	t.check(tape.all(func(fr: Dictionary) -> bool: return fr.cams[0] is Transform3D and fr.cams[1] is Transform3D), "and both duellists' cameras (the loser's view)")
	t.check(not rp.playing, "headless: recorded, never played")
	await Kit.close(self, m)


func test_replay_uses_the_whole_intermission() -> void:
	var m := Kit.start(self, {"between_s": Tuning.f("duel.between_rounds_s")})
	var rp := m.replay
	var start := Transform3D(Basis.IDENTITY, Vector3(1, 2, 3))
	var finish := Transform3D(Basis.IDENTITY, Vector3(5, 2, 3))
	var span := Tuning.f("duel.replay_s")
	# A nonzero recording start and two known samples isolate playback from
	# the clock that collected the tape. Slot 1 is the losing camera.
	rp.tape.clear()
	for i in 2:
		rp.tape.append({"t": 12.0 + i * span, "bodies": [[], []], "traces": [{}, {}],
			"cams": [Transform3D.IDENTITY, start if i == 0 else finish]})
	rp.play(1, {})
	for i in range(1, 5):
		rp._process(m.between_s() / 4.0)
		var expected := start.origin.lerp(finish.origin, i / 4.0)
		t.check(rp._cam.global_position.is_equal_approx(expected), "loser's view at quarter %d" % i)
	rp.stop_playback()
	await Kit.close(self, m)
