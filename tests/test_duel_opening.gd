extends "res://tests/duel_a_kit.gd"
## Two seats, the same hand and the same payment rules, at every sender phase.
const Commands := preload("res://scripts/duel/duel_commands.gd")
const MatchKit := preload("res://tests/duel_c_kit.gd")
const Pair := preload("res://scripts/duel/duel_pair.gd")


func _hand(extra := {}) -> Stroke:
	var spec := {"symbol": "M", "ending": "nova", "noise": 0.0, "events": true, "charge_s": 0.65}
	spec.merge(extra, true)
	var s := StrokeSynth.new(94023).draw(spec)
	var delta := s.crosshair - s.points[0]
	for i in s.size():
		s.points[i] += delta
	return s


## Model the existing 30 Hz receiver just before UP. Only the number of
## motions per batch and the host's dispatch clock determine their times.
func _received(s: Stroke, phase: int, shifts := {}) -> Stroke:
	var out := Stroke.new()
	out.screen_size = s.screen_size
	out.crosshair = s.crosshair
	out.caster_screen = s.caster_screen
	out.points = s.points.duplicate()
	out.times.append(0.0)
	var previous := 0.0
	for j in 200:
		var age := float(phase + 4 * j) / 120.0
		var tick := (4.0 * j + float(shifts.get(j, 0))) / 120.0
		var k := out.times.size()
		while k < s.size() and s.times[k] <= age:
			k += 1
		var n := k - out.times.size()
		for i in range(1, n + 1):
			out.times.append(lerpf(previous, tick, float(i) / n))
		previous = tick
		if age >= s.duration():
			break
	out.released_at = previous
	return out


func test_held_nova_keeps_the_same_perfect_factor_at_each_dispatch_phase() -> void:
	var reader := Recognizer.new()
	var clean := _hand()
	var ref := Grammar.compose(reader.recognize(clean))
	t.check(ref.perfect and ref.form == "nova" and is_equal_approx(1.0 / Pair.SEND_HZ, Commands.OPENING_LIMIT_S), "reference and sender rate")
	# Idle and the actual host tick offsets from three paired loopback duels.
	var arrivals := [{}, {13: -3, 14: -2, 36: -1}, {2: 1, 29: -1, 36: -1, 38: -1}, {13: -3}]
	for schedule in arrivals:
		for phase in 4:
			var s := _received(clean, phase, schedule)
			var before := s.times.duplicate()
			var up := s.released_at
			var raw := reader.recognize(s)
			Commands._spread_held_opening(s, reader)
			var r := reader.recognize(s)
			var spec := Grammar.compose(r)
			var valid := spec.subject == "fire" and spec.form == "nova" and spec.perfect
			t.check(valid and Grammar.extras(spec).cost_parts.perfect == Grammar.extras(ref).cost_parts.perfect,
					"phase %d  accuracy %.4f to %.4f" % [phase, raw.accuracy, r.accuracy])
			t.check(s.points == clean.points and s.released_at == up and r.charge_s == raw.charge_s, "same coordinates, hold and release")
			var safe := true
			for i in range(1, s.size()):
				if s.times[i] < s.times[i - 1] or absf(s.times[i] - before[i]) > Commands.OPENING_LIMIT_S + 0.000001:
					safe = false
				if before[i] - before[i - 1] > 0.5 and s.times.slice(i - 1) != before.slice(i - 1):
					safe = false
			t.check(safe and (s.times == before if phase < 2 else s.times[1] > 0.0), "only collapsed openings, within one dispatch")


func test_one_tick_early_motion_batch_keeps_the_real_hold_and_bounded_opening() -> void:
	var reader := Recognizer.new()
	var clean := _hand()
	# All non-zero host delivery offsets from the 120 ms local duel.
	# DOWN carried two movements. The five-point fourth batch arrived on
	# tick 11, leaving just points 15 and 16 outside the nominal envelope.
	var arrivals := {3: -1, 13: -1, 17: 1, 20: 1, 23: 1, 27: 1, 29: 1, 30: 1, 32: 1, 35: 1, 38: 1}
	var s := _received(clean, 3, arrivals)
	var original := s.times.duplicate()
	var up := s.released_at
	var raw := reader.recognize(s)
	if not t.check(s.size() == 79 and roundi(s.duration() * 1000) == 1300 and roundi(raw.charge_s * 1000) == 610
			and original[2] == 0.0 and is_equal_approx(original[15], 11.0 / 120.0), "replay of the measured delivery"):
		return
	Commands._spread_held_opening(s, reader)
	var result := reader.recognize(s)
	var spec := Grammar.compose(result)
	t.check(spec.form == "nova" and spec.subject == "fire" and spec.perfect
			and Grammar.extras(spec).cost_parts.perfect == Tuning.f("quality.perfect_cost"),
			"ordinary price determination on a recovered glyph, %.5f -> %.5f" % [raw.accuracy, result.accuracy])
	t.check(s.points == clean.points and s.times.slice(47) == original.slice(47) and up == s.released_at
			and result.charge_s == raw.charge_s, "fixed stop, ring, duration and power")
	var limited := []
	for i in range(1, 47):
		var target := original[47] * i / 47
		var change := absf(s.times[i] - original[i])
		t.check(s.times[i] > s.times[i - 1] and change <= Commands.OPENING_LIMIT_S, "strict and bounded at %d" % i)
		if absf(target - original[i]) > Commands.OPENING_LIMIT_S:
			limited.append(i)
			t.check(change > Commands.OPENING_LIMIT_S - 0.000002, "clipped to one dispatch")
		else:
			t.check(is_equal_approx(s.times[i], target), "regular sample")
	t.eq(limited, [15, 16], "two points clamped")


func test_persistent_or_large_timing_errors_preserve_the_raw_reading() -> void:
	var reader := Recognizer.new()
	# The earlier local run with two batches on one tick would require
	# 56 ms of adjustment. A persistent 34 ms discrepancy is also unsafe.
	var large := _received(_hand(), 3, {1:-1, 2:-1, 4:-1, 5:-1, 7:-1, 8:-1, 10:-1, 11:-1,
			12:2, 13:-2, 14:2, 15:1, 18:1, 21:1, 24:1, 31:-1, 36:1, 39:1})
	var persistent := _received(_hand(), 3)
	for i in range(20, 24):
		persistent.times[i] = persistent.times[47] * i / 47 - Commands.OPENING_LIMIT_S - 0.001
	for s: Stroke in [large, persistent]:
		var original := s.times.duplicate()
		Commands._spread_held_opening(s, reader)
		t.check(s.times == original, "no reconstruction beyond a short one-tick excursion")


func test_dense_nova_only_repairs_a_collapse_retained_by_compression() -> void:
	var reader := Recognizer.new()
	var source := Stroke.from_net(_hand().to_net(), Recognizer.READ_H)
	var stop := 0
	for i in range(1, source.size()):
		if source.times[i] - source.times[i - 1] > 0.5:
			stop = i - 1
			break
	if not t.check(stop > 4 and source.size() == 64, "canonical held Nova with a real gap"):
		return
	# Insert one mouse sample between every two retained ones. On a
	# 127-point stroke the wire keeps precisely the even-numbered samples.
	var dense := Stroke.new()
	dense.screen_size = source.screen_size
	dense.crosshair = source.crosshair
	dense.caster_screen = source.caster_screen
	dense.released_at = source.released_at
	dense.add(source.points[0], 0.0)
	for i in range(1, source.size()):
		var at := source.times[stop] * i / stop if i <= stop else source.times[i]
		var extra := at - minf(0.004, (at - dense.times[-1]) * 0.5)
		dense.add(source.points[i-1].lerp(source.points[i], 0.5), extra)
		dense.add(source.points[i], at)
	dense.times[1] = 0.0
	for retained: bool in [false, true]:
		if retained:
			dense.times[2] = 0.0
		var wire := Stroke.from_net(dense.to_net(), Recognizer.READ_H)
		var times := dense.times.duplicate()
		var points := dense.points.duplicate()
		var release := dense.released_at
		var before := reader.recognize(dense)
		t.check(dense.size() == 127 and times[1] == 0.0 and (wire.times[1] == 0.0) == retained \
				and before.ending == "nova", "only the second hand still starts at zero on the wire")
		Commands._spread_held_opening(dense, reader)
		var after := reader.recognize(dense)
		var fixed := Stroke.from_net(dense.to_net(), Recognizer.READ_H)
		t.check((dense.times != times) == retained and fixed.times[1] > 0.0,
				"leave a readable opening untouched and recover a retained collapse")
		t.check(dense.points == points and dense.released_at == release and after.duration_s == before.duration_s \
				and after.charge_s == before.charge_s and after.ending == "nova" \
				and dense.times.slice(2 * stop) == times.slice(2 * stop), "same stroke, hold, ring and release")


func test_unheld_sparse_broken_and_comma_strokes_get_no_timing_help() -> void:
	var reader := Recognizer.new()
	var broken := _received(_hand(), 3)
	for i in range(4, 35, 2):
		broken.points[i] += Vector2(0.65, -0.43) * broken.screen_height()
	var irregular := _received(_hand(), 3)
	for i in range(1, 24):
		irregular.times[i] = maxf(0.0, irregular.times[i] - 0.004 * mini(i, 24 - i))
	var sparse := _received(_hand({"hz": 45}), 3)
	t.check(sparse.times[1] == 0.0, "even the sparse hand started in the press packet")
	var cases := [broken, irregular, sparse, _received(_hand({"hz": 30}), 3),
			_received(_hand({"charge_s": 0.0}), 3), _received(_hand({"charge_s": 0.22}), 3),
			_received(_hand({"ending": "bolt", "charge_s": 0.0}), 3), _received(_hand({"ending": "imbue"}), 3),
			_received(_hand({"symbols": ["M", "C"], "ending": "burst", "charge_s": 0.0, "comma_s": 0.65}), 3),
			_received(_hand({"symbols": ["M", "wave"], "ending": "burst", "charge_s": 0.0, "comma_s": 0.65}), 3)]
	for s: Stroke in cases:
		var before := s.times.duplicate()
		var raw := Grammar.compose(reader.recognize(s))
		Commands._spread_held_opening(s, reader)
		var spec := Grammar.compose(reader.recognize(s))
		t.check(s.times == before and spec.form == raw.form and spec.perfect == raw.perfect and spec.mana_cost == raw.mana_cost,
				"unchanged %s, %d points" % [raw.form, s.size()])
	var clean := _received(_hand(), 3)
	Commands._spread_held_opening(clean, reader)
	var inked := Grammar.compose(reader.recognize(clean, {"ink": 0.40}))
	t.check(not inked.perfect and Grammar.extras(inked).cost_parts.perfect == 1.0, "ink still spoils the discount")


func test_real_guest_colliding_press_still_pays_once_on_the_host() -> void:
	var m := MatchKit.start(self, {"mode": "net", "round_s": 24.0, "final_test_at_s": 18.0})
	var guest := Commands.new()
	var host := Commands.new()
	await MatchKit.fight(self, m)
	await MatchKit.steps(self, 50)
	var ci: CasterInput = m.inputs[1]
	var casts: Array[CastEvent] = []
	ci.caster.cast.connect(func(ev: CastEvent): casts.append(ev))
	var hand := _hand()
	t.check(guest.stroke(hand), "start remote hand")
	await MatchKit.steps(self, 3)
	for j in 60:
		var wire := guest.sample(m.round_i)
		t.check(host.apply(m, wire) and not host.apply(m, wire), "one accepted packet")
		if j == 0:
			t.check(ci.drawing and ci.stroke.size() >= 3 and ci.stroke.times[2] == 0.0, "DOWN and PEN arrive in one batch")
		if not guest.stroke_running():
			break
		await MatchKit.steps(self, 4)
	if t.check(casts.size() == 1 and ci.caster.events.size() == 1, "one release"):
		var ev := casts[0]
		t.check(ev.slot == 1 and ev.stroke.size() == hand.size() and ev.stroke.times[1] > 0.0, "host reconstructed the lead")
		t.check(ev.spec.form == "nova" and ev.spec.subject == "fire" and ev.spec.perfect, "Fire Nova qualifies on the host")
		t.check(Grammar.extras(ev.spec).cost_parts.perfect == Tuning.f("quality.perfect_cost")
				and is_equal_approx(ev.mana_before - ev.mana_after, ev.spec.mana_cost), "paid the normal Perfect price once")
	await MatchKit.close(self, m)
