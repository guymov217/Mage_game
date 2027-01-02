extends RefCounted
## Ordered, reliable duel input. One instance per peer per round. On the host
## gameplay always goes through the assigned seat's CasterInput, including drawing, tremor,
## cancellation, bow, Ward, dodge, a charge's second click and beam button-up.
## The wire contains no clock, spell, cost, world target or damage.

enum { LOOK, DOWN, UP, CANCEL, DODGE, JUMP, SWAP, AIM, PEN, HAT, BOOK }
const LIMIT := 48  # one batch, below NetMsg.MAX_STROKE_POINTS
const RESERVE := 8     # leave room for a mouse-up even on a high-rate mouse
const RATE := 60.0
const BURST := 12.0
const MAX_REL := 8192.0
const MAX_DRAW := 2048
const OPENING_LIMIT_S := 1.0 / 30.0  # One DuelPair input dispatch.

# Guest presentation only. These hints cannot change how the host routes a press.
var wand: int = Stroke.Hand.RIGHT
var charged := false
var playing := true
var _keys := {}
var _axis := Vector2.ZERO
var _batch := PackedVector3Array()
var _seq := 0
var _pen := -1
var _raw_pen := Vector2.ZERO
var _canvas := Vector2.ZERO
var _ink: Line2D
var _scripted: Stroke
var _cursor := 0
var _start := 0

# Host. Limits and sample times are measured on the host's physics clock.
var _last := 0
var _tick := 0
var _credit := BURST
var _down := {}
var _dispatch := 0.0
# A group server may receive several 30 Hz pen batches in one physics step.
# Use accepted batch order to spread samples across the actual host draw.
var _batch_index := 0
var _pen_order := PackedFloat32Array()


func _push(op: int, value := Vector2.ZERO) -> void:
	if _batch.size() >= LIMIT:
		return
	if op == AIM and not _batch.is_empty() and int(_batch[-1].x) == AIM:
		_batch[-1] = Vector3(op, value.x, value.y)
		return
	if _batch.size() >= LIMIT - RESERVE and op in [LOOK, AIM, PEN]:
		var last := _batch.size() - 1
		if _batch[last].x == float(op):
			if op != AIM:
				value = (value + Vector2(_batch[last].y, _batch[last].z)).limit_length(8.0 if op == PEN else MAX_REL)
			_batch[last] = Vector3(op, value.x, value.y)
		return
	_batch.append(Vector3(op, value.x, value.y))


func look(rel: Vector2) -> void:
	_push(LOOK, rel.limit_length(MAX_REL))


# As in Stroke.to_net(), measure the pen in screen heights so two window
# sizes can play together. Send the original motion, never a display scale.
func _draw(delta: Vector2, height: float) -> void:
	_push(PEN, (delta / maxf(1.0, height)).limit_length(8.0))


func aim(yaw: float, pitch: float) -> void:
	_push(AIM, Vector2(wrapf(yaw, -PI, PI), clampf(pitch, -PI / 2.0, PI / 2.0)))


func move(axis: Vector2) -> void:
	_axis = axis.limit_length(1.0)


func press(hand: int) -> void:
	_push(DOWN, Vector2(hand, 0))


func unpress(hand: int) -> void:
	_push(UP, Vector2(hand, 0))


func dodge() -> void:
	_push(DODGE)


func jump() -> void:
	_push(JUMP)


func swap() -> void:
	_push(SWAP)


func hat() -> void:
	_push(HAT)


## His book opened or was put away. Never which page: that stays on his own screen.
func book(open: bool) -> void:
	_push(BOOK, Vector2(float(open), 0.0))


func cancel() -> void:
	_push(CANCEL)


func resume_movement(ci: CasterInput) -> void:
	_keys = ci.held_directions()
	_update_axis()


func _update_axis() -> void:
	move(Vector2(_keys.get(KEY_D, 0) - _keys.get(KEY_A, 0), _keys.get(KEY_W, 0) - _keys.get(KEY_S, 0)))


func clear_input(ci: CasterInput) -> void:
	# Mouse focus loss can swallow button-up and key-up events.
	_keys.clear()
	_axis = Vector2.ZERO
	_scripted = null
	_batch.clear()
	cancel()
	unpress(Stroke.Hand.LEFT)
	unpress(Stroke.Hand.RIGHT)
	if is_instance_valid(ci):
		ci.off_hand_gone()
		ci.book(false)   # (always: a "put away" may have been in the batch that is thrown away here)
	_pen_up(ci)


func _pen_up(ci: CasterInput) -> void:
	_pen = -1
	if is_instance_valid(_ink):
		_ink.queue_free()
		_ink = null
	if not is_instance_valid(ci) or not is_instance_valid(ci.cam):
		return
	ci.cam.overlay.end_pen()


## Caller owns mouse capture and invokes this in place of the guest controller.
## A local crosshair and camera react immediately. Only the host actually casts.
func input(ev: InputEvent, ci: CasterInput) -> bool:
	if not ci.book_asked.is_connected(book):
		ci.book_asked.connect(book)
	if ev is InputEventMouseMotion:
		# Author and preview the same calibrated movement. The host receives
		# normalized pen samples or absolute aim, as before.
		var rel := ci.mouse_delta((ev as InputEventMouseMotion).relative, _pen>=0)
		if not rel.is_finite():
			return true
		if _pen >= 0:
			var ov := ci.cam.overlay
			var previous := ov.pen_fit
			_raw_pen += rel
			ov.move_pen(_raw_pen)
			if is_instance_valid(_ink) and _ink.get_point_count() < MAX_DRAW:
				# Once the authoritative coloured trace arrives, let it take
				# the lead. A faint local tip still tracks this frame's motion.
				_ink.modulate.a = 0.22 if ci.drawing else 1.0
				_ink.add_point(_raw_pen)
				if ov.pen_fit != previous:
					_ink.position = _canvas * 0.5 * (1.0 - ov.pen_fit)
					_ink.scale = Vector2.ONE * ov.pen_fit
					_ink.width = maxf(1.5, _canvas.y / 350.0) / ov.pen_fit
			_draw(rel, _canvas.y)
		else:
			ci.cam.turn(rel)
			aim(ci.cam.yaw, ci.cam.pitch)
		return true
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_MIDDLE:
			if ev.pressed:
				cancel()
				_pen_up(ci)
			return true
		if ev.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			return playing and ci.read_book(ev)
		var hand := ci.mouse_hand(ev, wand)
		if hand != wand and _pen < 0:
			ci.off_hand_down(hand, ev.pressed and playing)
		if ev.pressed:
			press(hand)
			if playing and hand == wand and not charged and not ci.charged() and not ci.ward_held() and _pen < 0:
				_pen = hand
				ci.book_key.emit(false)   # (the book held up close comes down, as at stroke_started on his own machine)
				_canvas = ci.get_viewport().get_visible_rect().size
				_raw_pen = _canvas * 0.5
				ci.cam.overlay.begin_pen(_canvas)
				_ink = Line2D.new()
				_ink.width = maxf(1.5, _canvas.y / 350.0)
				_ink.default_color = VfxData.col("vfx.ref_chalk")
				_ink.add_point(_raw_pen)
				ci.cam.overlay.add_child(_ink)
		else:
			unpress(hand)
			if hand == _pen:
				_pen_up(ci)
		return true
	if playing and ci.read_book(ev):
		return true
	if ev is InputEventKey and not ev.echo:
		var key: int = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
		if key in [KEY_W, KEY_A, KEY_S, KEY_D]:
			_keys[key] = int(ev.pressed)
			_update_axis()
			return true
		if ev.pressed:
			match key:
				KEY_SHIFT:
					dodge()
					_pen_up(ci)
				KEY_SPACE:
					jump()
				KEY_J:
					swap()
				KEY_H:
					hat()
				KEY_ESCAPE:
					clear_input(ci)
					return false  # session handles cursor capture
				_:
					return false
			return true
	return false


## A probe can give the guest a real StrokeSynth path. It drives the exact same
## sequence of button and mouse motions over time as the human. Never sent whole.
func stroke(s: Stroke) -> bool:
	if s == null or s.size() < 2 or _scripted != null:
		return false
	_scripted = s
	_cursor = 1
	_start = Engine.get_physics_frames()
	press(s.hand)
	return true


func stroke_running() -> bool:
	return _scripted != null


func sample(round_i: int) -> Dictionary:
	if _scripted != null:
		var age := float(Engine.get_physics_frames() - _start) / Engine.physics_ticks_per_second
		while _cursor < _scripted.size() and _scripted.times[_cursor] <= age:
			_draw(_scripted.points[_cursor] - _scripted.points[_cursor - 1], _scripted.screen_height())
			_cursor += 1
		if _cursor == _scripted.size() and age >= _scripted.duration():
			unpress(_scripted.hand)
			_scripted = null
	_seq += 1
	var packet := {"round": round_i, "seq": _seq, "move": _axis, "ops": _batch}
	_batch = PackedVector3Array()
	return packet


static func _valid(packet: Dictionary) -> bool:
	if packet.size() != 4 or not packet.get("round") is int or not packet.get("seq") is int:
		return false
	if not packet.get("move") is Vector2 or not packet.get("ops") is PackedVector3Array:
		return false
	var axis: Vector2 = packet.move
	if not axis.is_finite() or axis.length_squared() > 1.0001 or packet.ops.size() > LIMIT:
		return false
	var actions := 0
	for e: Vector3 in packet.ops:
		if not e.is_finite() or e.x < LOOK or e.x > BOOK or e.x != floorf(e.x):
			return false
		if int(e.x) not in [LOOK, AIM, PEN]:
			actions += 1
			if actions > RESERVE:
				return false
		match int(e.x):
			LOOK:
				if absf(e.y) > MAX_REL or absf(e.z) > MAX_REL:
					return false
			PEN:
				if Vector2(e.y, e.z).length_squared() > 64.001:
					return false
			DOWN, UP, BOOK:
				if e.y not in [0.0, 1.0] or e.z != 0.0:
					return false
			AIM:
				if absf(e.y) > PI + 0.001 or absf(e.z) > PI / 2.0 + 0.001:
					return false
			_:
				if e.y != 0.0 or e.z != 0.0:
					return false
	return true


## The transport supplies the seat from the connection. A packet cannot
## specify one. DuelPair uses the default seat for its single remote player.
func apply(m: DuelMatch, packet: Dictionary, slot: int = 1) -> bool:
	if not is_instance_valid(m) or not m.networked or m._building or m.decided or m.phase not in ["bow", "fight", "final_test"]:
		return false
	if not is_instance_valid(m.court) or slot < 0 or slot >= m.inputs.size() or slot >= m.court.wizards.size():
		return false
	if not _valid(packet) or packet.round != m.round_i or packet.seq <= _last:
		return false
	var ci: CasterInput = m.inputs[slot]
	if not is_instance_valid(ci) or ci.human or not is_instance_valid(ci.wizard) or ci.wizard.slot != slot or m.bot != null:
		return false
	if m.court.rules.out.has(ci.wizard.get_instance_id()):
		return false
	_credit = minf(BURST, _credit + maxf(0.0, m.step_n - _tick) * RATE / Engine.physics_ticks_per_second)
	_tick = m.step_n
	if _credit < 1.0:
		return false
	_credit -= 1.0
	_last = packet.seq
	ci.move_axis = (packet.move as Vector2).limit_length(1.0)
	var count := 0
	for op: Vector3 in packet.ops:
		if int(op.x) in [LOOK, PEN]:
			count += 1
	var group := m.inputs.size() > 2
	if group and ci.drawing:
		_batch_index += 1
	var start := _dispatch
	var index := 0
	for e: Vector3 in packet.ops:
		var value := Vector2(e.y, e.z)
		match int(e.x):
			AIM:
				if not ci.drawing and not ci.held_from("turn"):
					var delta := Vector2(wrapf(value.x - ci.cam.yaw, -PI, PI), value.y - ci.cam.pitch)
					var k := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
					if k > 0.0:
						ci.look(-delta / k)
			LOOK, PEN:
				index += 1
				if e.x == PEN:
					if not ci.drawing:
						continue
					value *= ci.stroke.screen_height()
				if (ci.drawing and ci.stroke.size() >= MAX_DRAW) or (not ci.drawing and ci.held_from("turn")):
					continue
				ci.look(value)
				if ci.drawing:
					# Spread the host's batch just like CasterInput._spread_batch.
					# A pause consumes packets with zero samples. No guest clock.
					var i := ci.stroke.size() - 1
					ci.stroke.times[i] = maxf(ci.stroke.times[i - 1], lerpf(start, ci.stroke_time(), float(index) / count))
					if group:
						_pen_order.append(_batch_index + float(index) / count)
			DOWN:
				var h := int(e.y)
				if not _down.has(h):
					_down[h] = true
					var was_drawing := ci.drawing
					ci.press(h)
					if group and ci.drawing and not was_drawing:
						_pen_order.clear()
						_batch_index = 0 if count > 0 else -1
					if ci.drawing and ci.stroke.size() == 1:
						start = 0.0
			UP:
				var h := int(e.y)
				if _down.erase(h):
					if ci.drawing and ci.stroke.hand == h:
						if group:
							_spread_group_ink(ci, count > 0)
						elif ci.caster != null:
							_spread_held_opening(ci.stroke, ci.caster.recognizer)
					ci.unpress(h)
			CANCEL:
				ci.cancel("button")
			DODGE:
				ci.dodge()
			JUMP:
				ci.jump()
			SWAP:
				ci.swap_hand()
			HAT:
				ci.hat()
			BOOK:
				ci.book(e.y == 1.0)
	_dispatch = ci.stroke_time()
	return true


## DOWN and the first PENs can share one dispatch. All those points then
## have time zero and the uniform reader loses the start of a clean glyph.
## Repair one side of a confirmed held Nova at most. No change to
## coordinates, either boundary of the stop or release.
static func _spread_held_opening(s: Stroke, reader: Recognizer) -> void:
	if reader == null or s.size() < 10 or s.times[1] != 0.0:
		return
	var last := 1
	while last + 1 < s.size() and s.times[last + 1] - s.times[last] < 2.0 * OPENING_LIMIT_S:
		last += 1
	if last + 1 >= s.size() or s.times[last + 1] - s.times[last] < Tuning.f("casting.comma_pause_s"):
		return
	# Four dispatch periods, averaging at least two motions per period.
	var span := s.times[last]
	if span < 4.0 * OPENING_LIMIT_S or span / last > 0.5 * OPENING_LIMIT_S:
		return
	var stop := _nova_stop(s, reader, true)
	if stop.is_empty():
		_recover_held_ring(s, reader, last + 1)
		return
	# A packet can arrive one physics step early. Allow that timing error
	# for at most one dispatch worth of samples, independent of mouse Hz.
	# This tolerance only decides eligibility, never how far points move.
	var tick := minf(1.0 / Engine.physics_ticks_per_second, OPENING_LIMIT_S * 0.25)
	# Both stored times are Float32. At exactly one dispatch, their
	# combined rounding error can otherwise count an entire run of samples
	# as late. Allow one Float32 step at this scale, at most a microsecond.
	var boundary := OPENING_LIMIT_S + minf(span / (1 << 23), 0.000001)
	var outside := 0
	for i in range(1, last):
		var drift := absf(s.times[i] - span * i / last)
		if drift > boundary:
			outside += 1
		if drift > boundary + tick or outside * span / last > boundary:
			return
	var original := s.times.duplicate()
	# Clamp between two monotone bounds. Leave a microsecond for the
	# Float32 store and verify the stored points, including ties.
	var limit := OPENING_LIMIT_S - 0.000001
	for i in range(1, last):
		s.times[i] = clampf(span * i / last, original[i] - limit, original[i] + limit)
		if s.times[i] <= s.times[i - 1] or s.times[i] >= span or absf(s.times[i] - original[i]) > OPENING_LIMIT_S:
			s.times = original
			return
	# The host's regular reader must find the same enclosing gesture and
	# hold boundaries. No confidence comparison or choice of cheaper cast.
	if _nova_stop(s, reader) != stop:
		s.times = original


## A real loop can move one sample beyond the reader's leading fifth
## during uniform resampling. Require an enclosing turn in BOTH the
## original and the canonical points, before any temporal interpolation.
static func _ring_at(s: Stroke, first: int, reader: Recognizer) -> bool:
	var glyph := s.points.slice(0, first)
	var ring := s.points.slice(first)
	return reader._held_nova(ring, glyph) and reader._clears(ring, Recognizer._bbox(glyph)) \
			and Recognizer._final_loop(ring, Recognizer.NOVA_FINAL_LOOP_DEG) >= 0


static func _recover_held_ring(s: Stroke, reader: Recognizer, first: int) -> void:
	# The last glyph point can arrive alone in a late packet just before
	# the pause. Keep it fixed and require the rest of the glyph to stay
	# within one dispatch of regular sampling too. A broken opening must
	# never become eligible just because the ring itself is regular.
	var penultimate := first - 2
	if penultimate < 2 or s.times[penultimate] <= 0.0:
		return
	for i in range(1, penultimate):
		if absf(s.times[i] - s.times[penultimate] * i / penultimate) > OPENING_LIMIT_S:
			return
	# Leave both points defining the direction out of the stop in place.
	var anchor := first + 1
	var steps := s.size() - anchor - 1
	if steps < 8 or s.times[anchor] <= s.times[first] or s.times[anchor] - s.times[first] > OPENING_LIMIT_S:
		return
	var span := s.times[-1] - s.times[anchor]
	if span < 4.0 * OPENING_LIMIT_S or span / steps > 0.5 * OPENING_LIMIT_S:
		return
	# A dense, uninterrupted ring. Preserve its first and last movement.
	for i in range(1, steps + 1):
		var gap := s.times[anchor + i] - s.times[anchor + i - 1]
		var ideal := s.times[anchor] + span * i / steps
		if gap <= 0.0 or gap > 2.0 * OPENING_LIMIT_S or absf(s.times[anchor + i] - ideal) > OPENING_LIMIT_S:
			return
	var wire := Stroke.from_net(s.to_net(), Recognizer.READ_H)
	if wire.times[1] != 0.0:
		return
	var f := StrokeFeatures.new(wire)
	if f.stops.size() != 1:
		return
	var stop: Dictionary = f.stops[0]
	if stop.dur < Tuning.f("casting.comma_pause_s") or stop.k0 <= f.first_k or stop.k1 >= f.last_k:
		return
	var head := f.path(f.first_k, stop.k0 - 1)
	var tail := f.path(stop.k1 + 1, f.last_k)
	var ring: PackedVector2Array = tail.pts
	var turn := Recognizer._final_loop(ring, Recognizer.NOVA_FINAL_LOOP_DEG)
	if turn != floori(ring.size() * 0.2) + 1 or not reader._encloses(ring, head.pts) \
			or not reader._clears(ring, Recognizer._bbox(head.pts)) or reader._is_tail_only(tail, head, wire) \
			or reader._tick_corner_stop(f, f.first_k, stop, wire):
		return
	var cut := 1
	while cut < wire.size() and wire.times[cut] - wire.times[cut - 1] < Tuning.f("casting.comma_pause_s"):
		cut += 1
	if cut == wire.size() or not _ring_at(wire, cut, reader) or not _ring_at(s, first, reader):
		return
	var original := s.times.duplicate()
	for i in range(1, steps):
		var k := anchor + i
		s.times[k] = original[anchor] + span * i / steps
		if s.times[k] <= s.times[k - 1] or s.times[k] >= original[-1] or absf(s.times[k] - original[k]) > OPENING_LIMIT_S:
			s.times = original
			return
	if _nova_stop(s, reader, false, head.pts) != [stop.k0, stop.k1, f.final_hold]:
		s.times = original


static func _nova_stop(s: Stroke, reader: Recognizer, require_collapsed := false,
		fixed_glyph := PackedVector2Array()) -> Array:
	var wire := Stroke.from_net(s.to_net(), Recognizer.READ_H)
	# A dense hand can lose every duplicated timestamp in the reader's
	# 64-point sample. Only repair a collapse that the reader still sees.
	if require_collapsed and wire.times[1] != 0.0:
		return []
	var f := StrokeFeatures.new(wire)
	if f.stops.size() != 1:
		return []
	var stop: Dictionary = f.stops[0]
	if stop.dur < Tuning.f("casting.comma_pause_s") or stop.k0 <= f.first_k or stop.k1 >= f.last_k:
		return []
	var glyph: PackedVector2Array = f.path(f.first_k, stop.k0 - 1).pts
	var tail: PackedVector2Array = f.path(stop.k1 + 1, f.last_k).pts
	if not fixed_glyph.is_empty():
		if glyph.size() != fixed_glyph.size() or not reader._classify_tail(tail, glyph, Recognizer._bbox(glyph), wire.caster_screen).is_empty():
			return []
		for i in glyph.size():
			if not glyph[i].is_equal_approx(fixed_glyph[i]):
				return []
	if not reader._held_nova(tail, glyph) or not reader._clears(tail, Recognizer._bbox(glyph)):
		return []
	return [stop.k0, stop.k1, f.final_hold]


func _spread_group_ink(ci: CasterInput, moving: bool) -> void:
	if _pen_order.is_empty() or _pen_order.size() != ci.stroke.size() - 1:
		return
	# Empty batches keep pauses, including a pause before button-up.
	# Neither a guest clock nor a sequence gap grants extra drawing time.
	var spans := maxf(_pen_order[-1], _batch_index + (1 if moving else 0))
	var unit := ci.stroke_time() / spans
	for i in _pen_order.size():
		ci.stroke.times[i + 1] = minf(ci.stroke_time(), unit * _pen_order[i])
	_pen_order.clear()
