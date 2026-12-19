class_name HandTremor
extends RefCounted
## The shake of a hurt or tired hand on the wand (docs/DESIGN.md "מאנה, ריכוז וסיכון": "ריכוז נמוך מוסיף רעידה לקו";
## "פציעות משנות את ההטלה": a cracked bone in the casting arm a light tremor, a broken one a strong tremor; "בדיקת חורים":
## "המזהה מסנן חצי מהרעד"). CasterInput adds offset(t) to every pen sample of the stroke (the line drawn, the trace in
## the world, what the recognizer reads and what goes on the net), never to the cursor itself, so the shake does not walk
## the pen away.
## The shake is a physiological tremor: three sines per axis in the injury.tremor_hz band with seeded frequencies, phases
## and weights, scaled so its RMS is the amplitude asked for. Pure and deterministic: the same seed, the same times and
## amplitudes give the same offsets (a replay or the host re-drawing the stroke gets the same line).

const WAVES := 3

var _f := PackedFloat64Array()     ## Hz, per axis (x then y)
var _ph := PackedFloat64Array()
var _w := PackedFloat64Array()
var _norm := 1.0


func _init(seed_value: int = 1) -> void:
	reseed(seed_value)


## A new hand for the next stroke: frequencies, phases and weights from `seed_value`.
func reseed(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var band := Tuning.arr("injury.tremor_hz")
	var lo := float(band[0])
	var hi := float(band[1])
	_f.resize(WAVES * 2)
	_ph.resize(WAVES * 2)
	_w.resize(WAVES * 2)
	var sq := 0.0
	for k in WAVES * 2:
		_f[k] = rng.randf_range(lo, hi)
		_ph[k] = rng.randf_range(0.0, TAU)
		_w[k] = rng.randf_range(0.5, 1.0)
		sq += _w[k] * _w[k] * 0.5
	# the RMS of one axis' sum of sines with incommensurate frequencies: sqrt(sum w^2 / 2)
	_norm = 1.0 / sqrt(maxf(sq * 0.5, 1e-9))


## The hand's offset at stroke time `t` (s) for an RMS amplitude of `amp_px` per axis (px).
func offset(t: float, amp_px: float) -> Vector2:
	if not (amp_px > 0.0) or not is_finite(t):
		return Vector2.ZERO
	var o := Vector2.ZERO
	for k in WAVES:
		o.x += _w[k] * sin(TAU * _f[k] * t + _ph[k])
		o.y += _w[WAVES + k] * sin(TAU * _f[WAVES + k] * t + _ph[WAVES + k])
	return o * _norm * amp_px
