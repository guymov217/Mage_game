class_name ChargeRules
extends RefCounted
## Draw-then-aim's pure rules (docs/DESIGN.md "צייר, ואז כוון"; docs/tech/duel_core.md 4.2 and 5A, package A): which forms
## charge at the tip, what the fire re-takes of a charged spell, the form reticles and the fuse ring. No node, no autoload:
## the Caster and the RuneCrosshair call these, and the pure suite tests/casting/test_charge_rules.gd runs them headless.


## Whether `form` waits charged at the tip for the fire click (casting.fired_forms) or leaves at the release.
static func is_fired_form(form: String) -> bool:
	return (Tuning.arr("casting.fired_forms") as Array).has(form)


## What the fire re-takes of a charged spell (DESIGN "רץ: הקליע מקבל את התנע שלך", "באוויר: יורה באלכסון למטה"; docs/tech/
## duel_core.md 4.2): the running momentum a Bolt carries and the airborne downward launch are his state AT THE FIRE,
## while the power (the standing +15%, the size, the perfect cast) stays what the release paid. The release composed the
## spec with no carried velocity (Caster._fill_ctx), so its momentum is the uncarried one; this lays the carry on it by
## the grammar's own law (Grammar.compose, "body physics": the carried speed boosts with the other channels up to
## casting.channel_power_cap, running away from the aim only slows it). Pure: tests/casting/test_charge_rules.gd.
static func retake_motion(spec: SpellSpec, stance: String, vel: Vector3, aim: Vector3) -> void:
	var ex := Grammar.extras(spec)
	if spec == null or ex.is_empty():
		return
	ex["launch"] = "diagonal_down" if stance == CastContext.AIRBORNE else ("low" if stance == CastContext.CROUCHING else "forward")
	ex["fire_stance"] = stance
	if spec.form != "bolt":
		return
	if not ex.has("speed0"):
		ex["speed0"] = spec.speed_mps
		ex["momentum0"] = float(ex.get("momentum", spec.mass_kg * spec.speed_mps))
	var speed0 := float(ex["speed0"])
	var mom0 := float(ex["momentum0"])
	var boosts := float(ex.get("power_channels", 1.0))
	var cap := Tuning.f("casting.channel_power_cap")
	ex.erase("carry")
	ex.erase("carry_velocity")
	ex.erase("carry_lateral")
	spec.speed_mps = speed0
	spec.mass_kg = mom0 / maxf(speed0, 1e-6)
	ex["momentum"] = mom0
	ex["channels"] = boosts
	ex["channels_capped"] = boosts > cap
	if stance != CastContext.RUNNING or not vel.is_finite() or vel.is_zero_approx():
		return
	var fwd := vel.length()
	var lateral := Vector3.ZERO
	if aim.is_finite() and not aim.is_zero_approx():
		var a := aim.normalized()
		fwd = vel.dot(a)
		lateral = vel - a * fwd
	var speed := maxf(0.0, speed0 + fwd)
	var vmag := sqrt(speed * speed + lateral.length_squared())
	var carry := vmag / maxf(speed0, 1e-6)
	var channels := boosts * maxf(carry, 1.0)
	var momentum := mom0 / maxf(minf(boosts, cap), 1e-6) * minf(channels, cap) * minf(carry, 1.0)
	spec.speed_mps = speed
	if vmag > 1e-6:
		spec.mass_kg = momentum / vmag
	ex["momentum"] = momentum
	ex["channels"] = channels
	ex["channels_capped"] = channels > cap
	ex["carry"] = carry
	ex["carry_velocity"] = vel
	ex["carry_lateral"] = lateral


## The reticle a form shows while charged (docs/style/hud_hub.md A4).
static func reticle_of(form_: String) -> String:
	match form_:
		"beam":
			return "beam"
		"wall":
			return "wall"
		"rune":
			return "rune"
		"raise":
			return "summon"
		"":
			return ""
	return "bolt"


## The lines and circles of reticle `r` at `c`, `k` px per 900-high px: [[a, b], ...] and [[centre, radius, arc_from, arc_to]].
static func reticle_shapes(r: String, c: Vector2, k: float, crosshair_px: float) -> Dictionary:
	var R: Dictionary = Tuning.value("hud.reticle_px")
	var lines := []
	var arcs := []
	var dots := []
	match r:
		"":
			for ln: Array in rune_lines(crosshair_px * k):
				lines.append([c + (ln[0] as Vector2), c + (ln[1] as Vector2)])
			dots.append(c)
		"bolt":
			var tk: Array = R.tick
			for d: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				lines.append([c + d * float(tk[0]) * k, c + d * float(tk[1]) * k])
			dots.append(c)
		"beam":
			# (open: two arcs with gaps left and right)
			var g := deg_to_rad(float(R.beam_gap_deg)) * 0.5
			arcs.append([c, float(R.beam_r) * k, -PI * 0.5 + g, PI * 0.5 - g])
			arcs.append([c, float(R.beam_r) * k, PI * 0.5 + g, PI * 1.5 - g])
			dots.append(c)
		"wall":
			var b: Array = R.bar
			lines.append([c + Vector2(-float(b[0]) * 0.5, 0.0) * k, c + Vector2(float(b[0]) * 0.5, 0.0) * k])
			lines.append([c + Vector2(-float(b[0]) * 0.5, -float(b[1])) * k, c + Vector2(-float(b[0]) * 0.5, float(b[1])) * k])
			lines.append([c + Vector2(float(b[0]) * 0.5, -float(b[1])) * k, c + Vector2(float(b[0]) * 0.5, float(b[1])) * k])
		"rune":
			arcs.append([c, float(R.rune_r) * k, 0.0, TAU])
			dots.append(c)
		"summon":
			var h := float(R.chevron) * k
			lines.append([c + Vector2(-h, h * 0.5), c + Vector2(0.0, -h * 0.5)])
			lines.append([c + Vector2(0.0, -h * 0.5), c + Vector2(h, h * 0.5)])
			dots.append(c)
	return {"lines": lines, "arcs": arcs, "dots": dots}


## Which of the fuse's ticks are still lit at `frac` left (index 0 at the top, clockwise): they go out clockwise from the top.
static func fuse_lit(frac: float, n: int) -> Array:
	var lit := int(ceil(clampf(frac, 0.0, 1.0) * float(n) - 1e-6))
	var out := []
	for i in n:
		out.append(i >= n - lit)
	return out


## The strokes of the rune, centred on the origin, for a crosshair `s` pixels across.
static func rune_lines(s: float) -> Array:
	var h := s * 0.5
	var g := s * 0.13                     # the gap at each corner
	var out := []
	var corners := [Vector2(0, -h), Vector2(h, 0), Vector2(0, h), Vector2(-h, 0)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var d := (b - a).normalized()
		out.append([a + d * g, b - d * g])
	out.append([Vector2(0, -h - s * 0.12), Vector2(0, -h - s * 0.34)])   # the tick above
	return out
