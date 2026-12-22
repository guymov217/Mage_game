extends "res://scripts/duel/school_resonance_art.gd"
## Reuse the depth-tested spar and strip renderer. The yellow fork
## collapses into a single advancing crest. Static stays on the coat.
const INDIGO := Color("3436a8")
const ARC := Color("8cb7ff")


func paint(stage: String, t: float, radius: float, limits: PackedFloat32Array) -> void:
	if not _begin(stage, floori(t * 36.0)):
		return
	if stage == "charged":
		_bristle(t, clampf(1.0 - t / Tuning.f("combo.static.hold_s"), 0.0, 1.0))
	elif stage == "flash":
		_fork(t / Tuning.f("combo.thunder.warning_s"))
	else:
		_thunder(t, radius, limits)
	pen.surface_end()


func _fork(u: float) -> void:
	var strength := 1.0 - clampf(u, 0.0, 1.0) * 0.65
	for i in 6:
		var d := X.rotated(U, float(i) * TAU / 6.0)
		var reach := 0.42 * strength
		var knee := (U * 0.33 + d * 0.53) * reach
		var hip := (U * 0.59 + d * 0.31) * reach
		_spar(U * 0.025, knee, 0.026, FOAM)
		_spar(knee, hip, 0.025, SUN)
		_spar(hip, (d * 0.93 + U * (0.78 if i % 2 == 0 else 1.62)) * reach, 0.017, SUN)
		_spar(knee, (d + U * 0.11) * reach, 0.015, HONEY)
	_grain(U * 0.085, strength * 0.12, FOAM)


func _thunder(t: float, r: float, limits: PackedFloat32Array) -> void:
	# Thin high crests and a broken low echo make the direction of
	# travel legible even at eye level. Clip both to the same cover.
	var tint := Color(MINT, 0.52)
	var gain := clampf(r * 3.0, 0.12, 1.0)
	for i in N:
		var j := (i + 1) % N
		var a := X.rotated(U, i * TAU / N)
		var b := X.rotated(U, j * TAU / N)
		var left := minf(r, limits[i])
		var right := minf(r, limits[j])
		var h := gain * (0.21 + 0.13 * sin(i * TAU * 4.0 / N - t * 15.0))
		var k := gain * (0.21 + 0.13 * sin(j * TAU * 4.0 / N - t * 15.0))
		var crest_a := a * left + U * h
		var crest_b := b * right + U * k
		_strip(a * left, b * right, crest_a, crest_b, tint)
		_spar(crest_a, crest_b, 0.023, FOAM if i % 4 == 0 else MINT)
		_spar(a * left, b * right, 0.022, BLUE)
		if i % 4 != 3 and r > 0.22:
			_spar(a * maxf(0.0, left - 0.19), b * maxf(0.0, right - 0.19), 0.012, MINT)
		if i % 4 == 0 and r <= limits[i]:
			_grain(crest_a + U * 0.13, 0.027, FOAM)


func _bristle(t: float, remaining: float) -> void:
	# The blue-white comb travels up the robe, shedding its gold
	# sparks one at a time as the window for contact runs out.
	for i in 18:
		var d := X.rotated(U, i * 2.40 + t * 1.6)
		var u := fposmod(t * 1.25 + i * 0.618, 1.0)
		var flick := 0.5 + 0.5 * sin(i * 1.73 + t * 31.0)
		var spark := U * (u - 0.51) + d * (0.31 + 0.05 * flick)
		var corner := spark + U * 0.06 + d * 0.08
		var bend := corner + U * 0.037 - d * 0.046
		_spar(spark, corner, 0.017, INDIGO)
		_spar(corner, bend, 0.016, ARC)
		_spar(bend, bend + (U + d) * (0.038 + 0.068 * flick), 0.011, FOAM)
		if i < ceili(remaining * 18.0):
			_grain(d * 0.42 + U * 0.53, 0.019, SUN)
