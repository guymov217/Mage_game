extends RefCounted
## One optional, local, post-match archive. It plays only when a player
## opens it. Nothing here retains a body, caster, court or effect.
## Poses use seven floats per transform: where, how turned, and how many times its built size (a grown wizard's parts) as the
## quaternion's length. Even at both trace limits
## and eight simultaneous missiles, packed payload stays below 30 MiB.
## The frame, event and channel caps also bound container overhead.

const MAX_ROUNDS := 3
const MAX_FRAMES := 3 * (90 * 30 + 2)
const MAX_EVENTS := 512
const MAX_PARTS := 24
const MAX_SHOTS := 8
const MAX_POINTS := 64
const MAX_NAME := 96
const SHOT_SIZE := 8
const EXTRA := 3  # camera, wand and hat
const Growing := preload("res://scripts/ordan/growing_wizard.gd")

var reels: Array = []
var frames := 0
var exhausted := false
var _previous := {}
var _last_effect := -1
var _palette := {}


func begin_round(m: DuelMatch) -> void:
	if exhausted:
		return
	if reels.size() >= MAX_ROUNDS or m.round_i != reels.size() + 1:
		_discard()
		return
	var stride := maxi(m.wizard(0).f.parts.size(), m.wizard(1).f.parts.size())
	if stride > MAX_PARTS:
		_discard()
		return
	reels.append({"frames": [], "casts": [[], []], "stride": stride + EXTRA,
		"torso": [m.wizard(0).f.parts.find(m.wizard(0).f.torso), m.wizard(1).f.parts.find(m.wizard(1).f.torso)]})
	_previous.clear()
	_last_effect = -1
	for cs: Caster in m.casters:
		cs.cast.connect(_cast.bind(m))


func _discard() -> void:
	# Refuse a partial replay instead of silently dropping round one.
	exhausted = true
	reels.clear()
	_previous.clear()
	frames = 0


func complete(round_count: int) -> bool:
	if exhausted or reels.is_empty() or reels.size() != round_count:
		return false
	for r: Dictionary in reels:
		if r.frames.size() < 2:
			return false
	return true


func _cast(ev: CastEvent, m: DuelMatch) -> void:
	if exhausted or ev == null or ev.slot not in [0, 1] or m.phase not in ["fight", "final_test"]:
		return
	var tint := ev.spec.color if ev.spec != null else Color.WHITE
	var glyph := PackedVector2Array()
	if ev.stroke != null:
		var line := ev.stroke.points
		var count := mini(MAX_POINTS, line.size())
		for i in count:
			glyph.append(line[roundi(float(i) * (line.size() - 1) / maxi(1, count - 1))])
	add_spell(ev.slot, m.clock, ev.name_local, tint, glyph)


func add_spell(slot: int, at: float, title: String, tint: Color, glyph := PackedVector2Array()) -> void:
	if exhausted or reels.is_empty() or slot not in [0, 1]:
		return
	var events: Array = reels[-1].casts[slot]
	if events.size() < MAX_EVENTS:
		events.append({"t": at, "title": title.left(MAX_NAME), "color": tint, "glyph": glyph.slice(0, MAX_POINTS)})


static func _put(buf: PackedFloat32Array, index: int, x: Transform3D) -> void:
	var q := x.basis.get_rotation_quaternion() * x.basis.x.length()
	var k := index * 7
	buf[k] = x.origin.x
	buf[k+1] = x.origin.y
	buf[k+2] = x.origin.z
	buf[k+3] = q.x
	buf[k+4] = q.y
	buf[k+5] = q.z
	buf[k+6] = q.w


static func unpack(buf: PackedFloat32Array, index: int) -> Transform3D:
	var k := index * 7
	var q := Quaternion(buf[k+3], buf[k+4], buf[k+5], buf[k+6])
	var size := q.length()
	var b := Basis(q / size) if size > 0.1 else Basis.IDENTITY
	if size > 0.1 and absf(size - 1.0) > 0.001:
		b = b * size
	return Transform3D(b, Vector3(buf[k], buf[k+1], buf[k+2]))


func capture(m: DuelMatch, sample: Dictionary) -> void:
	if exhausted or reels.is_empty() or m.phase not in ["fight", "final_test"]:
		return
	if frames >= MAX_FRAMES:
		_discard()
		return
	var reel: Dictionary = reels[-1]
	var stride: int = reel.stride
	var poses := PackedFloat32Array()
	poses.resize(2 * stride * 7)
	var traces := []
	var flags := 0
	var large := {}   # (slot -> how large his right and left hand are and what their fingers do: only while one is)
	for s in 2:
		var said := Growing.told(m.wizard(s))
		if not said.is_empty() and (said[1] > 1.01 or said[2] > 1.01):
			large[s] = said.slice(1, 5)
		var base := s * stride
		var w := m.wizard(s)
		var parts: Array = sample.bodies[s]
		for j in mini(parts.size(), stride - EXTRA):
			_put(poses, base + j, parts[j])
		var extra := base + stride - EXTRA
		if sample.cams[s] is Transform3D:
			_put(poses, extra, sample.cams[s])
			flags |= 1 << (s * EXTRA)
		if is_instance_valid(w._wand_draw) and w._wand_draw.visible:
			_put(poses, extra+1, w._wand_draw.global_transform)
			flags |= 2 << (s * EXTRA)
		if is_instance_valid(w.hat) and is_instance_valid(w.hat.mi) and w.hat.mi.visible:
			_put(poses, extra+2, w.hat.mi.global_transform)
			flags |= 4 << (s * EXTRA)
		var tr: Dictionary = sample.traces[s]
		var pts: PackedVector3Array = tr.get("pts", PackedVector3Array())
		traces.append({} if pts.size() < 2 else {"pts": pts.slice(0, MAX_POINTS), "color": tr.get("color", Color.WHITE)})
	var frame := {"t": float(sample.t), "pose": poses, "flags": flags, "traces": traces, "shots": _shots(m)}
	if not large.is_empty():
		frame.large = large
	reel.frames.append(frame)
	frames += 1


## Sample the live projectile, including bounces and bends. Replaying
## a ray to the caster's lock point would teach the wrong trajectory.
func _shots(m: DuelMatch) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var director := m.court.get_node_or_null("VfxDirector") as VfxDirector
	if director == null:
		return out
	var current := {}
	for fx: SpellFx in director.effects:
		if not is_instance_valid(fx) or fx.done or not fx.has_meta("spell_form") or not fx.has_meta("caster_fighter"):
			continue
		var owner_f: Variant = fx.get_meta("caster_fighter")
		var s := 0 if owner_f == m.wizard(0).f else 1 if owner_f == m.wizard(1).f else -1
		if s < 0:
			continue
		if m.opts.get("replica", false) and fx.id > _last_effect:
			# Remote clients receive school, payload and form in the
			# already validated world stream, never a raw spell name.
			_last_effect = fx.id
			if not _palette.has(fx.school):
				_palette[fx.school] = Wizard.school_color(fx.school)
			var words := Grammar.name_parts(fx.school, fx.school2, fx.form, false)
			add_spell(s, m.clock, SpellNames.render(words, Loc.code()), _palette[fx.school])
		if out.size() >= MAX_SHOTS * SHOT_SIZE:
			continue
		var a := fx.from
		var b := fx.to
		var kind := 0
		if fx is BeamFx and fx.front > 0.0 and fx.phase not in ["charge", "tail"]:
			a = m.wizard(s).tip()
			b = a + fx.beam_dir * fx.front
			kind = 1
		elif fx.form == "bolt" and fx.phase in ["travel", "impact"]:
			if fx.phase == "travel":
				if not is_instance_valid(fx._body):
					continue
				b = fx._body.global_position
			elif not _previous.has(fx.id):
				continue
			else:
				kind = 2
			a = _previous.get(fx.id, a)
			if kind != 2:
				current[fx.id] = b
		else:
			continue
		if a.is_finite() and b.is_finite():
			out.append_array(PackedFloat32Array([s, kind, a.x, a.y, a.z, b.x, b.y, b.z]))
	_previous = current
	return out


static func duration(reel: Dictionary) -> float:
	return float(reel.frames[-1].t) if not reel.frames.is_empty() else 0.0


## Scrubbing never replays events. The selected frame and its neighbor
## suffice for all poses, and the timeline can jump backwards at any time.
static func at(reel: Dictionary, seconds: float) -> Dictionary:
	var tape: Array = reel.frames
	var lo := 0
	var hi := tape.size() - 1
	while lo < hi:
		var mid := (lo + hi + 1) >> 1
		if float(tape[mid].t) <= seconds:
			lo = mid
		else:
			hi = mid - 1
	var a: Dictionary = tape[lo]
	var b: Dictionary = tape[mini(lo + 1, tape.size() - 1)]
	var alpha := clampf((seconds - float(a.t)) / maxf(float(b.t) - float(a.t), 0.00001), 0.0, 1.0)
	return {"a": a, "b": b, "alpha": alpha, "index": lo}


static func pose(pair: Dictionary, k: int) -> Transform3D:
	return unpack(pair.a.pose, k).interpolate_with(unpack(pair.b.pose, k), pair.alpha)


static func spell_at(reel: Dictionary, slot: int, seconds: float, drawing: bool) -> Dictionary:
	var spells: Array = reel.casts[slot]
	var lo := 0
	var hi := spells.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if float(spells[mid].t) <= seconds:
			lo = mid + 1
		else:
			hi = mid
	if drawing and lo < spells.size() and float(spells[lo].t) - seconds < 1.4 \
			and (lo == 0 or seconds - float(spells[lo - 1].t) > 0.4):
		return spells[lo]
	if lo > 0 and seconds - float(spells[lo - 1].t) < 1.55:
		return spells[lo - 1]
	return {}
