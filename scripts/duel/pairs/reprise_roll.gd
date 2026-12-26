extends RefCounted
## No recursion, Blood wound, summon or control. The table is built from
## the plain, damaging Time rows and validated against the matrix in tests.
const UP := Vector3.UP


static func pick(pool: Array, dice: RandomNumberGenerator, avoid := "") -> String:
	var skip := pool.find(avoid)
	var i := dice.randi_range(0, pool.size() - (2 if skip >= 0 else 1))
	return pool[i + 1 if skip >= 0 and i >= skip else i]


static func opening(pool: Array, cast: int, seed_value: int, confidence: float) -> Dictionary:
	var dice := VfxSeed.rng(cast, "reprise", seed_value)
	var id := pick(pool, dice)
	var hint := id if dice.randf() < confidence else pick(pool, dice, id)
	return {"id": id, "hint": hint}


static func repeat(pool: Array, cast: int, seed_value: int, beat: int, avoid: String) -> String:
	return pick(pool, VfxSeed.rng(cast, "reprise %d" % beat, seed_value), avoid)


static func color(id: String) -> Color:
	return Color(String(Grammar.school(id).color))


static func axis(id: String, way: Vector3, again: bool) -> Vector3:
	var d := way.slide(UP).normalized()
	if d.is_zero_approx():
		d = Vector3.RIGHT
	var side := d.cross(UP)
	match id:
		"air": return (side + UP * 0.19).normalized()
		"blades": return (d - side * 0.78).normalized()
		"earth": return (d - UP * 0.44).normalized()
		"telekinesis": return -d
		"metal": return (d * 0.84 - UP * 0.15).normalized()
		"sound": return -d if again else d
		"arcane": return -d if again else (d + side * 0.41).normalized()
		"water": return (d + UP * 0.18).normalized()
		"lightning": return (d + side * 0.76).normalized()
	return way.normalized() if not way.is_zero_approx() else d


## Set physical material on the one contact already accepted by the hit
## queue. The director of a creature room reads the same values on landing.
static func dress(h: HitEvent, id: String, power: float) -> void:
	var element := Grammar.element(id)
	# Negative heat freezes a joint and applies a second control. Ice
	# keeps its sharp stab and crystal debris without a timed restraint.
	h.heat = clampf(float(element.heat) * power, 0.0, 0.43)
	h.wet = clampf(float(element.wet) * power, 0.0, 0.58)
	h.charge_e = clampf(float(element.charge) * power, -0.42, 0.42)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)


static func sound(id: String) -> String:
	match id:
		"earth", "metal": return "rock_knock"
		"water": return "rain_fall"
		"ice": return "ice_crack"
		"fire": return "fuse_spit"
		"blades": return "impact_blades_body"
		"air", "sound": return "impact_air_body"
	return "prism_split"
