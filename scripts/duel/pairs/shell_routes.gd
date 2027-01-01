extends RefCounted
## Preview the actual four mouths once. A blocked exit never rerolls into
## a safer one after a rival has already aimed at the dark centre.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const UP := Vector3.UP


const MOUTH := 1.91                 # the far mouth over the height he used to appear at: his own length


static func eligible(c: Node, f: Fighter) -> bool:
	if not c.home.can_hit(f) or f.in_air() or DuelDodge.passing(f) or Knockback.guarded(f) or c.home.room.yields(f) <= 0.0:
		return false
	if f is Creature:
		return not (f as Creature).boss and c.afloat(f).is_empty()
	return f.state == "stand" and f.jump_t <= 0.0 and f.holding == null and not is_instance_valid(f.grabbed_by) and "step" not in RuneTrap.takes(f)


static func clear_line(c: Node, a: Vector3, b: Vector3) -> bool:
	return c.sees(a + UP * 0.21, b + UP * 0.21) and c.sees(a + UP * 1.15, b + UP * 1.15)


static func exits(c: Node, f: Fighter) -> Dictionary:
	var base: Vector3 = c.ground(f.torso.global_position)
	if not base.is_finite() or not eligible(c, f) or not c.sees(f.torso.global_position, base + UP * 0.14):
		return {}
	var rise := float(c.cfg.escape_rise_m) if f == c.source else float(c.by_size("drop_m"))
	var choices := []
	var open := []
	# Four quadrants first, the gaps next. A false exit needs a floor,
	# but only a real one needs room for limbs, wand and the whole fall.
	var start: Vector3 = c.flat_aim().rotated(UP, PI * 0.25)
	for i: int in [0, 3, 6, 9, 1, 4, 7, 10, 2, 5, 8, 11]:
		var d := start.rotated(UP, TAU * i / 12.0)
		var spot := Path._floor(c, base + d * float(c.cfg.spread_m) * (0.93 if i % 3 == 0 else 0.69))
		if not spot.is_finite() or not clear_line(c, base, spot):
			continue
		if not c.sees(spot + UP * 0.12, spot + UP * (rise + 1.96)):
			continue
		if Path.clear(c, f, base, spot, rise):
			open.append(choices.size())
		choices.append(spot)
		if choices.size() >= 4 and not open.is_empty():
			break
	if open.is_empty() or choices.size() < 4:
		return {}
	# If all four initial offers were blocked, the fifth usable mouth
	# replaces one phantom. Selection uses this cast's seeded stream.
	var index := int(open[c.rng.randi_range(0, open.size() - 1)])
	var destination: Vector3 = choices[index]
	choices.resize(4)
	if index >= 4:
		index = c.rng.randi_range(0, 3)
		choices[index] = destination
	# With room for the whole of him over the mouth he comes out of it part by part. The choice of the exit never asks.
	var tall := not f is Creature and Path.clear(c, f, base, destination, rise + MOUTH)
	return {"f": f, "base": base, "to": destination, "rise": rise, "bone": {}, "tall": tall,
		"choices": choices, "index": index, "born": c.age, "passed": false}


static func mouth(g: Dictionary, i: int) -> Vector3:
	return g.choices[i] + UP * (float(g.rise) + MOUTH)


static func cross(c: Node, g: Dictionary) -> String:
	var f: Fighter = g.f
	if g.passed or not eligible(c, f) or c.flat_gap(f, g.base) > float(c.cfg.mouth_m):
		return "escaped"
	var base: Vector3 = c.ground(f.torso.global_position)
	if not base.is_finite() or not clear_line(c, base, g.to) or not Path.available(c, g):
		return "blocked"
	if f != c.source and not RuneTrap.claim_control(f, float(c.cfg.fall_s) * float(c.home.room.dazes(f))):
		return "immune"
	g.passed = true
	g.born = c.age
	if g.tall:
		c.falls_out(g)
	else:
		Path.move(c, g)
	return "blink" if f == c.source else "drop"
