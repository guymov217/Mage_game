extends "res://tests/duel_a_kit.gd"
## Shared by the unique-pair suites and films: an offline School Lab, a pair DRAWN with the wand hand, one manual fire.
const Kit := preload("res://tests/duel_c_kit.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Pairs := preload("res://scripts/duel/pairs/unique_pairs.gd")
const HZ := 120
const UP := Vector3.UP


func lab_match(symbols: Array, o := {}) -> DuelMatch:
	var opts := {"mode": "bot", "party": true, "school_lab": true, "school_symbols": symbols, "arena": "courtyard",
		"players": 2, "round_s": 90.0, "final_test_at_s": 80.0}
	opts.merge(o, true)
	var m := Kit.start(self, opts)
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
	await Kit.fight(self, m)
	await Kit.steps(self, 30)
	return m


## The hook of an Imbue points at the caster where he stands on this screen.
var first_hand := 13                 # (which of the practised hands draws a Mantle)


class HookPen extends StrokeSynth:
	var body := Vector2.ZERO

	func _tail(ending: String, glyph: PackedVector2Array, pen: Vector2, gbox: Rect2, st: Stroke, hand: int, noise: float) -> PackedVector2Array:
		st.caster_screen = body
		var path := super(ending, glyph, pen, gbox, st, hand, noise)
		if ending == "imbue":
			_orient(path, pen, body - st.crosshair)
		return path

	# draw() anchors the first point at the crosshair. After several signs
	# the pen can be far from it. If the planned return misses the body,
	# rotate the whole U about its start, preserving the hand's variation.
	func _orient(path: PackedVector2Array, pen: Vector2, target: Vector2) -> void:
		var tip: Vector2 = last_info.hook_tip
		if absf((path[-1] - tip).angle_to(target - tip)) <= deg_to_rad(Tuning.f("ending.imbue_aim_deg")):
			return
		var angle := target.angle_to(target - pen)
		for i in range(1, path.size()):
			path[i] = pen + (path[i] - pen).rotated(angle)
		last_info.hook_tip = pen + (tip - pen).rotated(angle)


## The clear lane beside the courtyard's fountain.
func lane(m: DuelMatch, gap := 10.0, z := 2.6) -> void:
	for i in 2:
		m.wizard(i).f.teleport(Vector3((i - 0.5) * gap, 0.0, z), true)
	await Kit.steps(self, 40)
	aim_at(m, m.wizard(1).f.torso.global_position)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	await Kit.steps(self, 4)


func pairs_of(m: DuelMatch) -> Node:
	return m.court.get_node_or_null(Pairs.NAME)


func aim_at(m: DuelMatch, at: Vector3, slot := 0) -> void:
	var cam: Variant = m.inputs[slot].cam
	for i in 7:
		var d: Vector3 = at - cam.global_position
		cam.yaw = atan2(d.x, d.z)
		cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		cam.place(0.0)
	m.wizard(slot).face_yaw = cam.yaw


func pair_stroke(m: DuelMatch, symbols: Array, ending: String, size := 0.23, first := 0, seat := 0) -> Stroke:
	var pen: StrokeSynth = StrokeSynth.new(12 + first)
	if ending == "bolt":
		pen = Guide.GuidePen.new(12 + first)
		pen.direction = Picker.flick(symbols[-1])
	var how := {"symbols": symbols, "ending": ending, "noise": 0.0, "size": minf(size, 0.2) if ending == "imbue" else size, "speed": 1.2, "comma_s": 0.55,
		"events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	if ending != "imbue":
		return practised(m.casters[seat], symbols, ending, how, pen, first)
	# The hook toward one's own body is the hardest ending to draw: this hand, like a player's, has several tries at it.
	var cam: Camera3D = m.inputs[seat].cam
	var st: Stroke
	for hand in 16:
		var hook := HookPen.new(first_hand + hand)
		hook.body = cam.unproject_position(m.wizard(seat).f.torso.global_position)
		st = hook.draw(how)
		# (read where the live pen puts it: it begins on the crosshair, and the way to the body is measured from there)
		var shift := st.crosshair - st.points[0]
		for i in st.points.size():
			st.points[i] += shift
		var read: RecognitionResult = m.casters[seat].recognizer.recognize(st, m.casters[seat].read_opts())
		if read.ending == "imbue" and read.glyphs.map(func(g): return g.symbol) == symbols:
			if hand > 0:
				print("imbue read on try ", hand + 1, " ", symbols)
			break
	return st


## The first of a dozen hands whose sheet the game reads as meant: a drawing that is misread is tried again, as a player would.
static func practised(c: Caster, symbols: Array, ending: String, how: Dictionary, pen: StrokeSynth, first := 0) -> Stroke:
	var st: Stroke
	for hand in range(first, first + 12):
		if hand > first:
			var next := StrokeSynth.new(12 + hand)
			if pen is Guide.GuidePen:
				next = Guide.GuidePen.new(12 + hand)
				next.direction = pen.direction
			pen = next
		st = pen.draw(how)
		var read: RecognitionResult = c.recognizer.recognize(st, c.read_opts())
		if read.quality == RecognitionResult.Quality.CLEAN and read.ending == ending and read.glyphs.map(func(g): return g.symbol) == symbols:
			break
	return st


## Draws it with one hand after another until the live pen reads what was meant: it samples a drawing a little differently
## from the sheet. What it misread goes out unfired.
func draw_until(court: Node, c: Caster, symbols: Array, ending: String, sheet: Callable) -> void:
	var ci: CasterInput = court.caster
	# Both the duel and creature sweeps must send the same initial sheet on its
	# intended physics ticks. Keep the actual live payment, never redraw a miss.
	var timed_wall := ending == "wall" and symbols in [["less_than", "three_loops"], ["three_loops", "less_than"]]
	var timed_nova := ending == "nova" and symbols in [["question", "triangle"], ["question", "horseshoe"]]
	var timed_raise := ending == "raise" and symbols == ["Y", "barb"]
	var timed_coat := ending == "imbue" and symbols in [["square","T"], ["omega","plus"]]
	if timed_wall or timed_nova or timed_raise or timed_coat:
		var path: Stroke = sheet.call(0)
		var first_event := c.events.size()
		await draw_wall_grid([ci], [path])
		var valid := _grid_receipt(ci, path, symbols, 0, first_event, ending)
		if t != null:
			t.check(valid, "%s %s on the initial live stroke" % [symbols, ending.capitalize()])
		if not valid and ci.charged():
			c.drop_charge("dropped")
		return
	for first in 4 if ending != "imbue" else 1:
		var old := c.last_event
		await draw(court, sheet.call(first * 12), ci.wand_hand())
		var ev: CastEvent = c.charge.ev if c.charge != null else (c.last_event if c.last_event != old else null)
		var got: SpellSpec = ev.spec if ev != null else null
		if ending == "imbue" or (got != null and got.quality == RecognitionResult.Quality.CLEAN and got.form == ending and [got.subject, got.payload].filter(func(x): return x != "") == symbols.map(func(s): return GlyphBank.school_of(s))):
			return
		print("misread %s %s as %s: drawn again" % [symbols, ending, [got.subject, got.payload, got.form, "quality %d" % got.quality] if got != null else []])
		c.drop_charge("dropped")
		c.pool.mana = Tuning.f("mana.max")
		await Kit.steps(self, 40)


## Draws, charges, aims at `at` and fires. Returns the live PairCast, or null when the drawing did not become one.
func cast_pair(m: DuelMatch, symbols: Array, ending: String, at: Vector3, size := 0.23, wait := 6) -> Node:
	var ci := m.court.caster
	m.casters[0].pool.mana = Tuning.f("mana.max")
	var before: Variant = pairs_of(m).last if pairs_of(m) != null and is_instance_valid(pairs_of(m).last) else null
	var trace_first: int = m.casters[0].events.size()
	aim_at(m, m.wizard(1).f.torso.global_position)
	await draw_until(m.court, m.casters[0], symbols, ending, func(first: int) -> Stroke: return pair_stroke(m, symbols, ending, size, first))
	if ci.charged():
		await Kit.steps(self, wait)
		aim_at(m, at)
		if ending == "beam":
			ci.press(ci.wand_hand())     # (held: `ci.unpress` lets the Beam go)
			await frames(1)
		else:
			await tap(m.court, ci.wand_hand())
	await Kit.steps(self, 1)
	var u := pairs_of(m)
	if ending == "imbue" and symbols == ["question","T"] and OS.get_environment("ORDAN_CD_FORMS")=="still_life/duel/imbue":
		var sent := {"events":m.casters[0].events.size()-trace_first,"physics_hz":Engine.physics_ticks_per_second,"input_frame_clock":ci.frame_clock,"camera_frame_clock":ci.cam.frame_clock}
		if m.casters[0].events.size()>trace_first:
			var paid: CastEvent = m.casters[0].events[trace_first]
			var ink := paid.stroke
			var packet: Dictionary = ink.to_net()
			packet.q = Array(packet.q)
			var points := []
			for i in ink.points.size():
				points.append([ink.points[i].x,ink.points[i].y,ink.times[i]])
			var raw := ink.to_dict()
			raw.points = points
			sent["raw"] = raw
			sent["packet"] = packet
			sent["paid"] = [paid.mana_before,paid.mana_after]
			sent["resolved"] = [paid.spec.subject,paid.spec.payload,paid.spec.form,paid.spec.quality]
			if paid.result != null:
				var seen := paid.result
				sent["recognition"] = [seen.ending,seen.ending_confidence,seen.ending_runner_up,seen.ending_margin,seen.unclear,seen.quality]
		print("STILL_FIRST ",JSON.stringify(sent,"",true,true))
		return u.last if u != null and is_instance_valid(u.last) and u.last != before else null
	if ending == "imbue" and first_hand < 20 and (u == null or not is_instance_valid(u.last) or u.last == before or u.last.spec.form != "imbue"):
		# The live pen samples the hook a little differently from the sheet it was practised on: he draws it again.
		print("imbue drawn again after hand ", first_hand)
		first_hand += 1
		var again := await cast_pair(m, symbols, ending, at, size, wait)
		first_hand -= 1
		return again
	return u.last if u != null and is_instance_valid(u.last) and u.last != before else null


func until(n: int, done_fn: Callable) -> bool:
	for i in n:
		if done_fn.call():
			return true
		await Kit.steps(self, 1)
	return bool(done_fn.call())


## The rival draws, charges and fires at the player (a match with `pairs_both_seats`).
func rival_casts(m: DuelMatch, symbols: Array, form := "bolt", limb := "") -> Node:
	var ci: CasterInput = m.inputs[1]
	var me := m.wizard(0).f
	m.casters[1].pool.mana = Tuning.f("mana.max")
	m.casters[1].symbols = symbols.duplicate()     # (his book holds this pair's two symbols, as the player's desk gives the player)
	for gate: StringName in [&"mark_gate", &"tether_gate"]:     # (the lab opens the designed endings on the player's Caster only)
		if m.casters[0].has_meta(gate) and not m.casters[1].has_meta(gate):
			m.casters[1].set_meta(gate, m.casters[0].get_meta(gate))
	aim_at(m, me.torso.global_position, 1)
	var before: CastEvent = m.casters[1].last_event
	var st := pair_stroke(m, symbols, form, 0.23, 0, 1) if form == "imbue" else pair_stroke(m, symbols, form)
	ci.press(ci.wand_hand())
	var i := 1
	var fr := 0
	while true:     # (the timing of the kit's own `draw`, with the rival's pen)
		fr += 1
		while i < st.size() and st.times[i] <= float(fr) / HZ:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await frames(1)
		if float(fr) / HZ >= maxf(st.released_at, st.times[-1]) and i >= st.size():
			break
	ci.unpress(ci.wand_hand())
	await frames(1)
	# Imbue fires on pen release. A previous actor or the other
	# wizard's cast can never stand in for this rival's hook.
	if form == "imbue" and not ci.charged():
		var paid: CastEvent = m.casters[1].last_event
		var actors := pairs_of(m)
		if paid != null and paid != before and paid.spec != null and paid.spec.form == form and paid.mana_after < paid.mana_before:
			if actors != null and is_instance_valid(actors.last) and actors.last.ev == paid:
				return actors.last
		print("rival hook missed: ", paid.spec.form if paid != null and paid.spec != null else "no form")
		return null
	if not ci.charged():
		print("the rival's ", symbols, " did not charge")
		return null
	await Kit.steps(self, 6)
	var mark: VoxelPart = me.by_name.get(limb, me.torso)
	aim_at(m, mark.global_position + me.torso.linear_velocity.slide(UP) * 0.3, 1)
	ci.press(ci.wand_hand())
	await frames(2)
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 2)
	return pairs_of(m).last if pairs_of(m) != null else null


## Motion-only StrokeSynth samples are generated on integral physics ticks.
## A packed float just above n/HZ is still the sample for n, not n + 1.
## A release between ticks must wait for the first tick at or after it.
static func _wall_release_tick(path: Stroke) -> int:
	return maxi(roundi(path.times[-1]*HZ)+1,ceili(path.released_at*HZ))


## Send the exact mouse deltas, including both glyphs, their comma and the final
## sweep. Synchronise the releases when two hands draw in the same match.
func draw_wall_grid(pens: Array, paths: Array) -> void:
	var stop := 0
	var cursor := []
	for path: Stroke in paths:
		stop = maxi(stop,_wall_release_tick(path))
		cursor.append(1)
	for frame in range(stop+1):
		if frame>0:
			await get_tree().physics_frame
		for seat in pens.size():
			var ci: CasterInput = pens[seat]
			var path: Stroke = paths[seat]
			var tick := frame-(stop-_wall_release_tick(path))
			if tick<0:
				continue
			if tick==0:
				ci.press(ci.wand_hand())
			var k: int = cursor[seat]
			while k<path.size() and roundi(path.times[k]*HZ)<=tick:
				ci.look(path.points[k]-path.points[k-1])
				k+=1
			cursor[seat] = k
	for ci: CasterInput in pens:
		ci.unpress(ci.wand_hand())
	await get_tree().physics_frame


## The former timing is read offline only. Never send a second stroke or
## replace the result on the charged spell. A failed real cast stays failed.
static func wall_grid_receipt(ci: CasterInput, path: Stroke, symbols: Array, seed_id: int, first_event := -1) -> bool:
	return _grid_receipt(ci, path, symbols, seed_id, first_event, "wall")


static func _grid_receipt(ci: CasterInput, path: Stroke, symbols: Array, seed_id: int, first_event: int, ending: String) -> bool:
	var label := "BQ_NOVA " if ending == "nova" else "AU_WALL "
	var actual := ci.last_stroke
	if actual==null or not ci.frame_clock or actual.size()!=path.size() or path.size()<3:
		print(label, "invalid input ",symbols)
		return false
	var stale := Stroke.new()
	stale.screen_size = actual.screen_size
	stale.crosshair = actual.crosshair
	stale.caster_screen = actual.caster_screen
	stale.hand = actual.hand
	stale.dominant_hand = actual.dominant_hand
	stale.add(actual.points[0],0.0)
	var drift := 0.0
	var clock_error := 0.0
	var old_ties := 0
	var ties := 0
	for k in range(1,path.size()):
		var old_tick := maxi(0,ceili(path.times[k]*HZ)-1)
		if old_tick==roundi(stale.times[-1]*HZ):
			old_ties+=1
		stale.add(actual.points[k],float(old_tick)/HZ)
		if actual.times[k]<=actual.times[k-1]:
			ties+=1
		drift = maxf(drift,(actual.points[k]-actual.points[0]).distance_to(path.points[k]-path.points[0]))
		clock_error = maxf(clock_error,absf(actual.times[k]-path.times[k]))
	stale.released_at = float(ceili(maxf(path.times[-1],path.released_at)*HZ))/HZ
	var caster := ci.caster
	var input_result: String = caster.read_as
	var opts := caster.read_opts()
	var sheet: RecognitionResult = caster.recognizer.recognize(path,opts)
	var former: RecognitionResult = caster.recognizer.recognize(stale,opts)
	var paid := false
	var order := GlyphBank.school_of(symbols[0])+"+"+GlyphBank.school_of(symbols[1])
	var charged := ""
	var instant := ""
	# Only the live sweep supplies a pre-draw event cursor. Films and
	# paired duel hands still require the paid spell at the wand tip.
	var ev: CastEvent = caster.last_event
	var fresh := first_event == -1 or caster.events.size() == first_event + 1
	if fresh and ev!=null and not caster.events.is_empty() and caster.events[-1]==ev \
			and ev.caster==caster.wizard and ev.stroke==actual and ev.result!=null and ev.spec!=null:
		var name_on_cast := ev.spec.subject+"+"+ev.spec.payload+"/"+ev.spec.form
		# Only fired forms wait at the wand. Nova leaves on release in both control modes.
		var waits_for_aim := caster.draw_then_aim and Caster.is_fired_form(ending)
		if waits_for_aim and ci.charged() and caster.charge.ev==ev \
				and ev.charged_at==ev.time and ev.fired_at<0.0 and ev.out_time<0.0:
			charged = name_on_cast
		elif first_event>=0 and not waits_for_aim and not ci.charged() \
				and ev.charged_at<0.0 and not ev.auto_fired and ev.fired_at==ev.time and ev.out_time==ev.time:
			instant = name_on_cast
		paid = (ev.mana_after<ev.mana_before or ev.blood_debt>0.0) and not ev.result.echo \
			and ev.spec.quality==RecognitionResult.Quality.CLEAN and ev.result.ending==ending and not ev.spec.backfire
	var release_error := absf(actual.released_at*HZ-_wall_release_tick(path))
	print(label,JSON.stringify({"order":order,"seed":seed_id,"n":path.size(),"tied_old":old_ties,
		"tied_live":ties,"sheet":sheet.ending,"old_clock":former.ending,"live":input_result,
		"charged":charged,"instant":instant,"paid_clean":paid,"max_px":drift,"max_s":clock_error,"release_ticks":release_error}))
	return input_result==ending and (charged==order+"/"+ending or instant==order+"/"+ending) and paid and ties==0 \
		and clock_error<0.00001 and drift<0.02 and release_error<0.001
