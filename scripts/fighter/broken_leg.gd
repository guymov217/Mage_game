extends RefCounted
## A leg breaking, as it is seen and heard, for whoever breaks one: a short dry crack, blood out of the place, the robe torn open there,
## and the floor under it. The state itself is Fighter's own (Fighter._fracture, leg_broken: his walk, his kick, his healing go by it). The
## host calls show() when the bone goes, a guest when he is told of it (DuelPose): the same picture on both. Changes nothing of the body.
## And how a wizard walks on it (Fighter.control, `lame`): the good leg steps and carries him, the other hangs from the hip and drags,
## and each time the good one leaves the floor he drops on that side and heaves himself on. As fast as the game lets him go on one leg.
const UP := Vector3.UP
const CRACK := "body.bone_crack"
const STEP_MPS := 0.4            ## (he lifts his feet no slower than at this pace while he wants to go)
static var seen := 0             ## (tests)


## The shin breaks through (the host; then show): its lower half stands out to the side and a little forward, as no knee and no ankle bends a
## leg, the same way every time. False when the bone did not go.
static func snap(f: Fighter, p: VoxelPart, J: float, level: int, bend: float) -> bool:
	# (In its own space, x his left.)
	var side := String(p.part_name).right(1)
	var ld := Vector3(0.95 if side == "L" else -0.95, 0.0, 0.35).normalized()
	f._fracture(p, -ld * p.half_ext, J, {}, level, ld)
	if not f.leg_broken(side):
		return false
	if not p.kink.is_empty() and float(p.kink[5]) < bend:
		var at := Vector3.ZERO
		at[int(p.kink[0])] = float(p.kink[1])
		p.set_kink(at, bend, int(p.kink[4]))
		p.show_bone(at)
	return true


## Where on that shin it goes through, on its outer side (in the world): where the flesh is opened too.
static func spot(p: VoxelPart) -> Vector3:
	var out := Vector3(0.95 if String(p.part_name).right(1) == "L" else -0.95, 0.0, 0.35).normalized()
	return p.global_transform * (out * p.half_ext)


static func show(f: Fighter, p: VoxelPart) -> void:
	seen += 1
	if f == null or not is_instance_valid(p) or not p.is_inside_tree():
		return
	var ex := p.break_exit()
	var at := p.global_position
	var out := UP
	if not ex.is_empty():
		out = (p.global_basis * (ex[1] as Vector3)).normalized()
		at = p.global_transform * (ex[0] as Vector3) + out * minf(p.half_ext.x, p.half_ext.z)
	rip(f, p)
	if SoundDirector.current != null and is_instance_valid(SoundDirector.current):
		SoundDirector.current.play(CRACK, at, "", float(Tuning.value("lab.freefall").crack_db))
	var fx := Fx.current
	if fx == null or not is_instance_valid(fx) or fx.headless:
		return
	fx.burst("blood", at, 34, (out + UP * 0.55).normalized(), 0.85)
	fx.burst("spurt", at, 14, (out * 0.6 + UP).normalized(), 0.8)
	fx.blood_at(at + out * 0.22, 0.5)


## The robe comes away below the knees in rags, highest over that leg: the bend beside the sound shin is there to be seen, now and for as
## long as he drags it. (The cloth of the shin would turn with the bend and hide it. The
## skirt is one cloth round him, ClothLayout: its bins go round him from behind his right, x his left, z ahead.)
static func rip(f: Fighter, p: VoxelPart) -> void:
	if not ClothLayer.on() or f is Creature:
		return
	var side := String(p.part_name).right(1)
	var surf := ClothLayer.surface(f.by_name["thigh" + side])
	if surf == null:
		return
	var c: Dictionary = Tuning.value("lab.freefall").break_robe
	var mid := atan2(float(c.ahead), 1.0 if side == "L" else -1.0)
	# (In rags four bins wide: ClothLayer draws a piece of no more than so many cells and thins out a larger one.)
	var rags := {}
	for b in ClothLayout.BINS:
		var off := absf(angle_difference((b + 0.5) / float(ClothLayout.BINS) * TAU - PI, mid))
		if off < float(c.wide):
			var bt: PackedInt32Array = rags.get_or_add(b / 4, PackedInt32Array())
			bt.append(b)
			bt.append(roundi(255.0 * (float(c.from) + float(c.rag) * float(hash([b, side]) & 255) / 255.0 + 0.2 * pow(off / float(c.wide), 3.0))))
			rags[b / 4] = bt
	for k: int in rags:
		ClothLayer.current._op(f, surf, "drop", {"fam": "skirt", "r": ClothLayout.R_HEM, "bt": rags[k], "burn": false, "scrap": roundi(255.0 * float(c.scrap))})


## His legs that are broken now, "L", "R" (a brace does not mend a bone: it only lets him walk on it).
static func broken(f: Fighter) -> Array:
	var out := []
	for side: String in ["L", "R"]:
		for n: String in ["thigh", "shin"]:
			var p: VoxelPart = f.by_name.get(n + side)
			if p != null and is_instance_valid(p) and not p.severed and p.fractured and side not in out:
				out.append(side)
	return out


## Whether this leg may be the one to go: both of them there, of flesh and whole, and the other sound enough that he stands on it after.
static func may_break(f: Fighter, side: String) -> bool:
	if side not in ["L", "R"] or f is Creature or not f.alive or not broken(f).is_empty():
		return false
	for s: String in ["L", "R"]:
		for n: String in ["thigh", "shin"]:
			var p: VoxelPart = f.by_name.get(n + s)
			if p == null or not is_instance_valid(p) or p.severed or p.missing or p.hanging or p.stone:
				return false
	# (Fighter.can_stand asks half of both legs' strength together, and a broken one gives next to nothing.)
	return f.leg_func("R" if side == "L" else "L") > float(Tuning.value("lab.freefall").other_leg_min)


# ------------------------------------------------------------------------------------------------ the limp (Fighter.control)

## The side he is lame on: one leg broken and still his, the other sound enough to walk on. "" else.
static func lame_side(f: Fighter) -> String:
	var l := f.leg_broken("L")
	return "" if l == f.leg_broken("R") else ("L" if l else "R")


## Which half of his stride this is: true while the good leg is off the floor and his weight comes down on the broken one.
## (Fighter._leg_plant: the left foot steps in the even halves of gait_phase.)
static func _on_it(f: Fighter) -> bool:
	return (int(floor(f.gait_phase / PI)) % 2 == 0) == (f.lame == "R")


## 0..1: how far down on the broken side he is now.
static func dip(f: Fighter) -> float:
	if not _on_it(f):
		return 0.0
	return sin(PI * fposmod(f.gait_phase / PI, 1.0)) * smoothstep(0.08, 0.25, Vector2(f.v_smooth.x, f.v_smooth.z).length())


## How much higher than a man crouched over one leg he rides (m): up on the good one, down at every step on the other.
static func ride(d: float) -> float:
	var c: Dictionary = Tuning.value("injury.limp")
	return float(c.lift_m) - float(c.dip_m) * d


## He hurries off the broken leg and stays on the good one.
static func haste(f: Fighter) -> float:
	return float((Tuning.value("injury.limp").haste as Array)[0 if _on_it(f) else 1])


## How much more than Fighter's own pace for one leg he asks of himself, by the way he goes (ahead, sideways, back): the dragged foot and the
## one he stands on hold him back by about as much.
static func pace(way: Vector3) -> float:
	var c: Array = Tuning.value("injury.limp").pace
	var l := Vector2(way.x, way.z).length()
	if l < 0.05:
		return 1.0
	return lerpf(float(c[0] if way.z > 0.0 else c[2]), float(c[1]), absf(way.x) / l)


## What his feet push with: next to nothing off the broken one.
static func push(_f: Fighter, d: float) -> float:
	var c: Array = Tuning.value("injury.limp").push
	return lerpf(float(c[0]), float(c[1]), d)


## His trunk: over the broken side as it gives, back over the good leg between, and bent forward all the time.
static func lean(f: Fighter, d: float, h_speed: float) -> Quaternion:
	var c: Dictionary = Tuning.value("injury.limp")
	var s := 1.0 if f.lame == "L" else -1.0
	var going := clampf(h_speed / 0.4, 0.0, 1.0)
	var roll := lerpf(-float(c.good_lean), lerpf(-float(c.good_lean), float(c.lean), d), going) * s
	# (x is his left: over to the left is a turn about his own forward line, against the clock.)
	return Quaternion(Vector3(0, 0, 1), -roll) * Quaternion(Vector3(1, 0, 0), float(c.stoop) + 0.08 * d)


# ------------------------------------------------------------------------------------------------ getting up on the other

## A rise on one good leg that is over and has not brought him up (Fighter: rise_stall), or has just brought him up.
static func unsteady(f: Fighter) -> bool:
	return (f.rise_stall > 0.05 if f.state == "rising" else f.time - f.stood_at < 0.9) and lame_side(f) != ""


## His trunk comes over the leg that holds him.
static func steady(f: Fighter) -> void:
	var t := f.torso
	t.angular_velocity += (t.global_basis.y.normalized().cross(UP) * 6.0 - t.angular_velocity) * 0.15


## Most of the way up, one leg under him: that is standing.
static func stands_up(f: Fighter) -> bool:
	return f.rise_stall > 0.2 and lame_side(f) != "" and f.torso.global_basis.y.y > 0.4 and f.can_stand()
