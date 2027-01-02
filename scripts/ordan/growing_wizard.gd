extends RefCounted
## THE WIZARD WHO TRULY GROWS: the one place that makes a living wizard larger or smaller while he stands, walks, draws, flies or lies
## (docs/tech/growing_wizard.md: how a spell asks for it, what it refuses). Every number: data/tuning.json "growing.*".
##
##   const Growing := preload("res://scripts/ordan/growing_wizard.gd")
##   Growing.grow(wizard, 2.9, {"by": self})            # to 2.9 m, in growing.seconds; null when refused (Growing.why says for what)
##   Growing.let_go(wizard, self)                       # back to what he was
##   Growing.hand(wizard, "L", 5.0, {"by": self})       # one hand, five times its size; Growing.swat(wizard, "L") swings it
##   Growing.metres(f), f.grown                         # how tall he is now, and how many times his own size
##
## How: his physics bodies THEMSELVES are scaled (Jolt scales a body's shapes and where its joints hold it), about the lowest point of
## him, so his soles stay where they stand. Whatever is told in a part's own frame (voxels, wounds, what sticks in him, his robe, his
## hat, the joints) goes with it and is never written again: nothing of it can be lost. Fighter reads lengths of the world by S and
## lengths of a part's own by Sb (S / grown); his weight, his strength, his stride and his reach go by S already.
## The host's alone. A guest is told each part's size with its place (DuelPose).
const UP := Vector3.UP
static var why := ""             ## what the last refusal was for
static var spent_usec := 0       ## (tests: the time it took, all told)


const LargeHand := preload("res://scripts/ordan/large_hand.gd")


static func cfg() -> Dictionary:
	return Tuning.value("growing.body")


## How tall he is built: from his soles to the crown of his head, without the hat (m).
static func built(f: Fighter) -> float:
	return f.torso_y / f.grown + f.head.pa.y - f.head.ca.y + f.head.half_ext.y


static func metres(f: Fighter) -> float:
	return built(f) * f.grown


## What makes him grow, or null while he is as he was born.
static func of(w: Wizard) -> Man:
	return w.f.growing as Man if w != null and is_instance_valid(w) and is_instance_valid(w.f) else null


## The whole of him to `metres_` tall. `o`: by (who asks: the same may ask again, another is refused while this one has him),
## s (how long it takes), hold_s (then back by itself; 0: until let_go). Null when it is refused.
static func grow(w: Wizard, metres_: float, o := {}) -> Man:
	var man := _man(w, o)
	if man == null:
		return null
	var c := cfg()
	var k := clampf(metres_, float(c.metres[0]), float(c.metres[1])) / built(w.f)
	man.by = _id(o)
	man.hold = float(o.get("hold_s", 0.0))
	man.aim(k, float(o.get("s", 0.0)))
	return man


## By how many times his own size instead.
static func grow_by(w: Wizard, k: float, o := {}) -> Man:
	return grow(w, k * built(w.f), o) if w != null and is_instance_valid(w) and is_instance_valid(w.f) and w.f.head != null else null


## Back to what he was (only for who asked; null: whoever did).
static func let_go(w: Wizard, by: Object = null) -> void:
	var man := of(w)
	if man == null or not w.f.alive or (by != null and man.by != by.get_instance_id()):
		return      # (a dead man stays as large as he died)
	man.by = 0
	man.hold = 0.0
	man.aim(1.0, 0.0)


## One hand of his, `k` times its size, on the arm he has. `o` as for grow. Refused for a hand that is gone.
static func hand(w: Wizard, side: String, k: float, o := {}) -> Man:
	var man := _man(w, o, side)
	if man == null:
		return null
	var h: Dictionary = man.hands.get(side, {})
	if h.is_empty():
		h = man.take_hand(side)
	h.by = _id(o)
	h.hold = float(o.get("hold_s", 0.0))
	h.from = h.k
	h.to = clampf(k, 1.0, float(Tuning.value("growing.hand").most_k))
	h.u = 0.0
	h.s = float(o.get("s", Tuning.value("growing.hand").s))
	return man


static func hand_go(w: Wizard, side: String, by: Object = null) -> void:
	var man := of(w)
	if man == null or not w.f.alive or not man.hands.has(side) or (by != null and man.hands[side].by != by.get_instance_id()):
		return
	var h: Dictionary = man.hands[side]
	h.merge({"by": 0, "hold": 0.0, "from": h.k, "to": 1.0, "u": 0.0, "s": float(Tuning.value("growing.hand").s)}, true)


## The large hand swings across in front of him, from its own side: at a man's chest, or `high` up (1) or down (-1, a table). False while it cannot.
static func swat(w: Wizard, side: String, high := 0.0) -> bool:
	var man := of(w)
	if man == null or not man.hands.has(side) or man.hands[side].swing >= 0.0 or w.f.state != "stand" or w.f.arm_broken(side):
		return false
	man.hands[side].merge({"swing": 0.0, "aim": Vector2.ZERO, "at": null}, true)
	man.hands[side].act = "swat"
	man.hands[side].high = clampf(high, -1.0, 1.0)
	(man.hands[side].met as Dictionary).clear()
	return true


## What the large hand's fingers do until they are told otherwise: "rest", "slap" (flat), "fist", "grab" (growing.poses).
static func pose(w: Wizard, side: String, what: String) -> void:
	var man := of(w)
	if man != null and man.hands.has(side) and LargeHand.NAMES.has(what):
		man.hands[side].pose = what


## It is held out before him, a finger drawn back behind the thumb, and let go: who stands before it flies. False while it cannot.
static func flick(w: Wizard, side: String) -> bool:
	if not swat(w, side):
		return false
	of(w).hands[side].act = "flick"
	return true


static func _id(o: Dictionary) -> int:
	return (o.by as Object).get_instance_id() if o.get("by") is Object else 0


## His Man, made now if he has none; null, with `why`, when he may not.
static func _man(w: Wizard, o: Dictionary, side := "") -> Man:
	why = ""
	if w == null or not is_instance_valid(w) or not is_instance_valid(w.f) or w.f is Creature or not is_instance_valid(w.f.torso):
		why = "not a wizard"
	elif not w.f.alive:
		why = "dead"
	elif w.f.torso.freeze or w.f.petrified:
		why = "a guest's puppet, or stone"
	elif side != "" and (not CastBody.hand_there(w, side) or w.f.arm_broken(side)):
		why = "that hand is gone or broken"
	if why != "":
		return null
	var man := of(w)
	if man == null:
		man = Man.new(w)
		w.f.growing = man
	var has := man.by if side == "" else int(man.hands.get(side, {}).get("by", 0))
	if has != 0 and has != _id(o) and is_instance_id_valid(has) and not o.get("replace", false):
		why = "another spell has him"
		return null
	return man


## The large hand's box in its forearm's own frame, at his own size, with the fingers bent so.
static func hand_box(w: Wizard, side: String, curl: PackedFloat32Array) -> AABB:
	var fo: VoxelPart = w.f.arm[side].fore
	var b := LargeHand.box(curl, side, fo.part_scale)
	b.position.y += Tuning.f("wizard.wrist_y_m") * fo.part_scale
	return b


# ------------------------------------------------------------------------------------------------ what a guest is told (DuelPose)

## [the whole of him, a large right hand, a large left one, what the fingers of each do (LargeHand.NAMES), then each part's own size], or nothing while all of it is 1.
static func told(w: Wizard) -> PackedFloat32Array:
	var f := w.f
	var out := PackedFloat32Array([f.grown, 1.0, 1.0, 0.0, 0.0])
	var any := f.growing != null
	for i in 2:
		var side: String = ["R", "L"][i]
		if f.growing != null and f.growing.hands.has(side):
			out[1 + i] = f.growing.hands[side].k
			out[3 + i] = LargeHand.NAMES.find(f.growing.now(f.growing.hands[side]))
		else:
			var mi: Variant = w.hands.get(side)
			if mi != null and is_instance_valid(mi) and mi.has_meta("large_k"):
				out[1 + i] = mi.get_meta("large_k")
				out[3 + i] = LargeHand.NAMES.find(mi.get_meta("large_pose", "rest"))
				any = true
	for p: VoxelPart in f.parts:
		var k := p.size_now() if is_instance_valid(p) and p.is_inside_tree() else 1.0
		out.append(k)
		any = any or k != 1.0
	return out if any else PackedFloat32Array()


## A guest's: drawn as the host says he is. What is missing or makes no sense is his own size.
static func hear(w: Wizard, said: Variant) -> void:
	var f := w.f
	var fits: bool = said is PackedFloat32Array and said.size() == f.parts.size() + 5
	var most := float(cfg().metres[1]) / built(f) * 1.05
	var size := func(i: int, top: float) -> float:
		return clampf(said[i], 0.2, top) if fits and is_finite(said[i]) else 1.0
	f.grown = size.call(0, most)
	f.S = f.Sb * f.grown
	f.torso_y = Fighter.TORSO_Y * f.S
	f.arm_reach = Fighter.ARM_REACH * f.S
	if fits:
		for i in f.parts.size():
			var p: VoxelPart = f.parts[i]
			var k: float = size.call(i + 5, most)
			if is_instance_valid(p) and k != 1.0:     # (DuelPose has just put it there, its own size)
				p.global_transform = Transform3D(Basis(PD.quat_of(p)) * k, p.global_position)
	for i in 2:
		var mi: Variant = w.hands.get(["R", "L"][i])
		if mi == null or not is_instance_valid(mi):
			continue
		var k: float = size.call(1 + i, float(Tuning.value("growing.hand").most_k))
		if k > 1.01:
			mi.set_meta("large_k", k)
			mi.set_meta("large_pose", LargeHand.NAMES[clampi(int(said[3 + i]) if is_finite(said[3 + i]) else 0, 0, LargeHand.NAMES.size() - 1)])
		elif mi.has_meta("large_k"):
			mi.remove_meta("large_k")


class Man extends RefCounted:
	const Growing := preload("res://scripts/ordan/growing_wizard.gd")
	var w: Wizard
	var f: Fighter
	var by := 0                  ## who asked (an instance's id; 0: nobody any more)
	var hold := 0.0              ## so long from now until he goes back by himself (0: until he is let go)
	var k := 1.0                 ## how many times his own size he is now
	var to := 1.0                ## and is to be
	var from := 1.0
	var u := 1.0                 ## how far on the way
	var s := 1.0
	var stuck := ""              ## what does not let him grow on: "ceiling", "wall" or ""
	var stuck_t := 0.0
	var _had := 0.0              ## how far a joint of his stood open when he began to grow (m, by his size): what presses him already does not keep him small
	var hands := {}              ## side -> {k, from, to, u, s, by, hold, shape, box, swing, met, was}
	var knocks := []             ## (tests, films) what his head or his hand struck: {what, J, at, broke}
	var _mass := {}              ## body -> [mass, nominal mass or -1, inertia] as they were when he began, and what of each is his growth's: another spell's own weight on him stays
	var _knock_t := 0.0
	var _space: PhysicsDirectSpaceState3D
	var _mine: Array[RID] = []


	func _init(w_: Wizard) -> void:
		w = w_
		f = w.f
		for b in _bodies():
			_take(b)


	func _take(b: RigidBody3D) -> void:
		_mass[b] = [b.mass, (b as VoxelPart).nominal_mass if b is VoxelPart else -1.0, b.inertia, 0.0, 0.0, Vector3.ZERO]
		_mine.append(b.get_rid())


	## Every body that is his to grow: what of him is on him, his wand wherever it is, his hat once it has flown.
	func _bodies() -> Array:
		var out := []
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				out.append(p)
		if is_instance_valid(w._wand):
			out.append(w._wand)
		if is_instance_valid(w.hat) and is_instance_valid(w.hat.body_):
			out.append(w.hat.body_)
		return out


	func aim(k_: float, secs: float) -> void:
		if is_equal_approx(k_, to) and u < 1.0:
			return
		from = k
		to = k_
		_had = _widest()
		u = 0.0 if not is_equal_approx(from, to) else 1.0
		var c: Array = Growing.cfg().seconds
		s = secs if secs > 0.0 else lerpf(float(c[0]), float(c[1]), clampf(absf(log(to / from)) / log(2.0), 0.0, 1.0))
		_sound(to > from)


	func _sound(up: bool) -> void:
		if u < 1.0 and SoundDirector.current != null and is_instance_valid(SoundDirector.current):
			SoundDirector.current.play("spell.size.cast" if up else "spell.size.impact", f.torso.global_position)


	func quiet() -> bool:
		return k == 1.0 and to == 1.0 and by == 0 and hands.is_empty()


	## Before his own step (Wizard._physics_process).
	func step(dt: float) -> void:
		var t0 := Time.get_ticks_usec()
		_space = Match.dss(f.torso)
		_knock_t = maxf(0.0, _knock_t - dt)
		if not f.alive:
			# As large as he died he lies there, until the next round has him new.
			to = k
			u = 1.0
			_keep()
			_land()
			for h: Dictionary in hands.values():
				h.merge({"to": h.k, "u": 1.0, "swing": -1.0}, true)
			if quiet():
				_done()
			Growing.spent_usec += Time.get_ticks_usec() - t0
			return
		if by != 0 and not is_instance_id_valid(by):
			by = 0
			aim(1.0, 0.0)
		if hold > 0.0 and u >= 1.0:
			hold -= dt
			if hold <= 0.0:
				hold = 0.0
				by = 0
				aim(1.0, 0.0)
		if f.petrified or f.torso.freeze:
			return
		if u < 1.0:
			var next_u := minf(1.0, u + dt / s * (_pace() if to > k else 1.0))
			var e := next_u * next_u * (3.0 - 2.0 * next_u)
			var next := to if next_u >= 1.0 else from * pow(to / from, e)
			if next_u == u and to > k:
				# (Still open, pressed between two walls: he gives back what was too much.)
				stuck_t += dt
				if stuck == "wall" and k > maxf(from, 1.0):
					_scale(maxf(maxf(from, 1.0), k * (1.0 - float(Growing.cfg().give_back) * dt)))
					u = minf(u, _way(k))
			elif next <= k or _room(next, dt):
				u = next_u
				stuck = ""
				stuck_t = 0.0
				_scale(next)
			else:
				stuck_t += dt
		_keep()
		if k != 1.0:
			_land()
		for side: String in hands.keys():
			_hand(side, dt)
		if quiet():
			_done()
		Growing.spent_usec += Time.get_ticks_usec() - t0


	## How far on his way he is at that size (step's own sum, backwards).
	func _way(size: float) -> float:
		var e := clampf(log(size / from) / log(to / from), 0.0, 1.0) if not is_equal_approx(from, to) else 1.0
		return clampf(0.5 - sin(asin(1.0 - 2.0 * e) / 3.0), 0.0, 1.0)


	# ---------------------------------------------------------------------------------------- the body

	## From where he grows: the lowest point of him, when it is near the floor; in the air his middle, as far as the floor lets him.
	func _pivot(r: float) -> Vector3:
		var at := f.torso.global_position
		var low := INF
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				low = minf(low, p.low_y())
		var ray := PhysicsRayQueryParameters3D.create(at, at - UP * 4.0 * f.S, VoxelPart.LAYER_WORLD)
		var hit := _space.intersect_ray(ray)
		var floor_ := float((hit.position as Vector3).y) if not hit.is_empty() else -INF
		if f.state == "stand" and f.on_ground:
			return Vector3(at.x, f.ground_level, at.z)
		if low - floor_ < float(Growing.cfg().near_floor_m) * f.S:
			return Vector3(at.x, low, at.z)
		var mid := Knockback.com(f)
		# (never through the floor: low' = y - (y - low) r >= floor)
		if r > 1.0:
			mid.y = minf(mid.y, (low * r - floor_) / (r - 1.0))
		return mid


	## A limb that something holds off its place, a wall at his side or its own swing, is put back into its socket before he grows on, and all that
	## hangs on it with it: a joint that is let open for the time he grows is a hole in him.
	func _close() -> void:
		var moved := {}
		for p: VoxelPart in f.parts:       # (each after what it hangs on)
			var on := p.parent_part if is_instance_valid(p) else null
			if on == null or p.severed or p.missing or on.severed or on.missing:
				continue
			var d: Vector3 = moved.get(on, Vector3.ZERO)
			var gap := on.global_transform * p.pa - (p.global_transform * p.ca + d)
			d += gap
			if d.length_squared() > 1e-7:
				moved[p] = d
				p.global_position += d
				# (and it goes on with him there, not away from him)
				var at := on.global_transform * p.pa
				var apart := (on.velocity_at(at) - p.velocity_at(at)).dot(gap.normalized())
				if apart > 0.0:
					p.linear_velocity += gap.normalized() * apart
		var held: Variant = w.held_wand()
		for side: String in ["R", "L"]:
			var fo: VoxelPart = f.arm[side].fore
			if moved.has(fo) and is_instance_valid(held) and f.weapons.get(side) == held:
				held.global_position += moved[fo]


	func _scale(next: float) -> void:
		_close()
		var r := next / k
		var c := _pivot(r)
		var held: Variant = w.held_wand()
		for b in _bodies():
			var at: Vector3 = b.global_position
			var about := c
			if (b is Weapon and b != held) or not (b is VoxelPart or b is Weapon):
				about = at - UP * _half_low(b)     # (let go of, it grows where it lies)
			b.global_transform = Transform3D(Basis(PD.quat_of(b)) * next, about + (at - about) * r)
		for side in ["L", "R"]:
			var ft: Variant = f.feet.get(side)
			if ft != null:
				for key: String in ["anchor", "from", "land"]:
					if ft.get(key) is Vector3:
						ft[key] = c + ((ft[key] as Vector3) - c) * r
		for side in ["R", "L"]:
			if f.hand_lead[side] is Vector3:
				f.hand_lead[side] = c + ((f.hand_lead[side] as Vector3) - c) * r
			f.prev_target[side] = c + ((f.prev_target[side] as Vector3) - c) * r
		if f.stance_h != 0.0:
			f.stance_h = c.y + (f.stance_h - c.y) * r
		k = next
		_lengths()
		_weigh()


	static func _half_low(b: Node3D) -> float:
		return 0.02 if b is Weapon else 0.0


	## What Fighter goes by, for the size he is.
	func _lengths() -> void:
		f.grown = k
		f.S = f.Sb * k
		f.MS = pow(f.S, 2.5)
		f.shoulder = {"R": Fighter.SHOULDER_R * f.S, "L": Fighter.SHOULDER_L * f.S}
		f.arm_reach = Fighter.ARM_REACH * f.S
		f.torso_y = Fighter.TORSO_Y * f.S


	## His weight goes as his strength does (Fighter.MS: size to the 2.5), what holds it back from turning by his lengths besides.
	func _weigh() -> void:
		var m := pow(k, 2.5)
		for b in _mass:
			if not is_instance_valid(b) or (b is VoxelPart and (b.severed or b.missing)):
				continue
			var was: Array = _mass[b]
			var h: Dictionary = {}
			for side: String in hands:
				if b == f.arm[side].fore:
					h = hands[side]
			var more := _hand_kg(h)
			_add(b, float(was[0]) * (m - 1.0) + more, float(was[1]) * (m - 1.0) + more, \
				(was[2] as Vector3) * (m * k * k - 1.0) + Vector3.ONE * more * float(Growing.cfg().hand_r2) * k * k)


	func _add(b: RigidBody3D, kg: float, nominal: float, turn: Vector3) -> void:
		var was: Array = _mass[b]
		b.mass = maxf(0.001, b.mass + kg - float(was[3]))
		b.inertia = (b.inertia + turn - (was[5] as Vector3)).max(Vector3.ONE * 1e-6)
		if b is VoxelPart:
			(b as VoxelPart).nominal_mass += nominal - float(was[4])
		was[3] = kg
		was[4] = nominal
		was[5] = turn


	static func _hand_kg(h: Dictionary) -> float:
		if h.is_empty():
			return 0.0
		var most: Dictionary = Tuning.value("growing.hand")
		return float(most.kg) * (float(h.k) - 1.0) / (float(most.most_k) - 1.0)


	## Whoever puts a part of him somewhere by hand (a door, a getting up, a grip) gives it no size: it has his again here.
	func _keep() -> void:
		for b in _bodies():
			if not _mass.has(b):       # (his hat, flown since)
				_take(b)
			var l: float = b.global_basis.x.length_squared()
			if absf(l - k * k) > 1e-3 * k * k:
				b.global_transform = Transform3D(Basis(PD.quat_of(b)) * k, b.global_position)


	## He comes down as fast at any size, and a dwarf's legs are short: what of a landing his knees do not take, all of him is stopped by, so that
	## no leg goes into the floor by itself and is pulled out of its knee again (Fighter._lift_out).
	func _land() -> void:
		if f.state != "stand":
			return
		var deep := 0.0
		for side in ["L", "R"]:
			var sh: VoxelPart = f.by_name["shin" + side]
			if not sh.severed and not sh.missing:
				deep = maxf(deep, f.ground_level - sh.low_y())
		deep -= float(Growing.cfg().land_deep) * f.S
		if deep <= 0.0:
			return
		for b in _bodies():
			if b is VoxelPart or b == w.held_wand():
				b.global_position.y += deep
				b.linear_velocity.y = maxf(b.linear_velocity.y, 0.0)


	## All as it was: the sizes, the weights, to the last digit.
	func _done() -> void:
		for b in _mass:
			if not is_instance_valid(b) or (b is VoxelPart and (b.severed or b.missing)):
				continue
			b.global_transform = Transform3D(Basis(PD.quat_of(b)), b.global_position)
			_add(b, 0.0, 0.0, Vector3.ZERO)
			if absf(b.mass - _mass[b][0]) < 1e-3:
				b.mass = _mass[b][0]
			if (b.inertia - _mass[b][2]).length() < 1e-3 * (_mass[b][2] as Vector3).length():
				b.inertia = _mass[b][2]
			if b is VoxelPart and absf(b.nominal_mass - _mass[b][1]) < 1e-3:
				b.nominal_mass = _mass[b][1]
		k = 1.0
		_lengths()
		f.growing = null


	# ---------------------------------------------------------------------------------------- what is in his way

	## Whether he may be `next` times his size where he is. His head meets what is over him: what breaks there breaks, what holds
	## stops him. A wall at his side moves him over.
	func _room(next: float, _dt: float) -> bool:
		var r := next / k
		var c := _pivot(r)
		var side := Vector3.ZERO     # (the wall he was moved from)
		for p: VoxelPart in [f.head, f.torso, f.arm.R.upper, f.arm.L.upper, f.arm.R.fore, f.arm.L.fore]:
			if p.severed or p.missing:
				continue
			var hit := _meets(p, c + (p.global_position - c) * r, next)
			if hit.is_empty():
				continue
			var n: Vector3 = hit.normal
			var thing: Object = hit.collider
			var at: Vector3 = hit.point
			if n.y > 0.5 and at.y < p.global_position.y:
				continue     # (the floor he lies on)
			if p != f.head and p != f.torso:     # (his shoulders: a wall at one side moves him over, between two he is as wide as they let him)
				if absf(n.y) > 0.5 or _loose_thing(thing):
					continue
				n = n.slide(UP).normalized()
				var hand_: bool = p == f.arm.R.fore or p == f.arm.L.fore
				if not hand_ and n.dot(side) < -0.5 or not _aside(n * (next - k) * (0.5 if hand_ else absf(p.pa.x) * 2.0)) and not hand_:
					stuck = "wall"
					return false
				if hand_:
					continue
				side = n
				continue
			if thing is Breakable and not (thing as Breakable).broken:
				if _knock_t <= 0.0:
					_knock_t = float(Growing.cfg().knock_every_s)
					if _strike(thing, at, UP if at.y > p.global_position.y else -n, "head"):
						continue
				stuck = "ceiling" if at.y > p.global_position.y else "wall"
				return false
			if absf(n.y) > 0.5:
				stuck = "ceiling"
				return false
			if not _aside(n.slide(UP).normalized() * (next - k) * p.half_ext.length() * 1.5):
				stuck = "wall"
				return false
		return true


	## The widest any joint of his stands open (m, by his size).
	func _widest() -> float:
		var wide := 0.0
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and p.parent_part != null:
				wide = maxf(wide, (p.global_transform * p.ca).distance_to(p.parent_part.global_transform * p.pa))
		return wide / k


	## Furniture, not a block of a wall or a column: it breaks before it stops him.
	static func _loose_thing(b: Object) -> bool:
		return b is Breakable and not (b as Breakable).masonry and not (b as Breakable).topples


	## How fast he may grow on now (0..1): an arm with a wall at it is given the time to go in before him, and while a joint of his stands open he waits.
	func _pace() -> float:
		var c := Growing.cfg()
		var wide := _widest()
		var open: Array = c.open_m
		var go := 1.0 - clampf((wide - maxf(_had, float(open[0]))) / (float(open[1]) - float(open[0])), 0.0, 1.0)
		if f.state != "stand":
			go = maxf(go, 0.3)     # (thrown or lying his joints work all the time)
		for side: String in ["R", "L"]:
			for p: VoxelPart in [f.arm[side].upper, f.arm[side].fore]:
				if p.severed or p.missing:
					continue
				var hit: Dictionary = _meets(p, p.global_position, k * 1.06)
				if hit.is_empty():
					continue
				f.slack_arms(0.05, 0.25, float(c.slack))     # (it gives way, and does not press itself off the wall)
				if _loose_thing(hit.collider):
					go = maxf(go, 0.3)      # (his head goes through that)
				else:
					go = minf(go, float(c.squeezed))
					if go <= 0.0:
						stuck = "wall"
		return go


	## What stands in the way of that part of him there, at that size, and does not touch him already: {collider, point, normal} or {}.
	func _meets(p: VoxelPart, at: Vector3, size: float) -> Dictionary:
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = p.half_ext * 2.0 * size * float(Growing.cfg().fit)
		q.shape = box
		q.transform = Transform3D(Basis(PD.quat_of(p)), at)
		q.collision_mask = VoxelPart.LAYER_WORLD
		q.exclude = _mine
		var hit := _space.get_rest_info(q)
		if hit.is_empty():
			return {}
		var thing := instance_from_id(int(hit.collider_id))
		if thing is RigidBody3D and not (thing as RigidBody3D).freeze:
			return {}     # (loose: it is pushed aside)
		return {"collider": thing, "point": hit.point, "normal": hit.normal}


	## Moved over by `d`, all of him, when there is nothing there.
	func _aside(d: Vector3) -> bool:
		for p: VoxelPart in [f.torso, f.head]:
			if p.severed or p.missing:
				continue
			var q := PhysicsRayQueryParameters3D.create(p.global_position, p.global_position + d + d.normalized() * p.half_ext.x * k, VoxelPart.LAYER_WORLD, _mine)
			if not _space.intersect_ray(q).is_empty():
				return false
		for b in _bodies():
			if b is VoxelPart or b == w.held_wand():
				b.global_position += d
		for side in ["L", "R"]:
			var ft: Variant = f.feet.get(side)
			if ft != null:
				for key: String in ["anchor", "from", "land"]:
					if ft.get(key) is Vector3:
						ft[key] = (ft[key] as Vector3) + d
		return true


	## His head, or that hand, into a thing that can break. True when it is gone.
	func _strike(b: Breakable, at: Vector3, way: Vector3, what: String, J := 0.0) -> bool:
		if J <= 0.0:
			J = float(Growing.cfg().head_J) * pow(k, 2.5)
		b.struck(at, J, way)
		knocks.append({"what": what, "on": b.get_instance_id(), "J": J, "at": at, "broke": b.broken})
		Sfx.play("thud", at, clampf(J / Tuning.f("knockback.prop_sound_J"), 0.4, 1.0))
		return b.broken


	# ---------------------------------------------------------------------------------------- one hand

	func take_hand(side: String) -> Dictionary:
		var fo: VoxelPart = f.arm[side].fore
		var curl := LargeHand.curl("rest")
		var box := Growing.hand_box(w, side, curl)
		var cs := CollisionShape3D.new()
		cs.name = "GrownHand"
		cs.shape = BoxShape3D.new()
		cs.disabled = true
		fo.add_child(cs)
		hands[side] = {"k": 1.0, "from": 1.0, "to": 1.0, "u": 1.0, "s": 0.4, "by": 0, "hold": 0.0, "shape": cs, "box": box, "swing": -1.0, "act": "swat", "pose": "rest", "curl": curl, "high": 0.0, "aim": Vector2.ZERO, "at": null, "met": {}, "was": Vector3.INF, "v": Vector3.ZERO}
		return hands[side]


	## The wrist, and how the hand is drawn and felt about it, in the forearm's own frame.
	func hand_xf(side: String) -> Transform3D:
		var fo: VoxelPart = f.arm[side].fore
		var wrist := Vector3(0.0, Tuning.f("wizard.wrist_y_m"), 0.0) * fo.part_scale
		var hk := float(hands[side].k)
		return Transform3D(Basis() * hk, wrist * (1.0 - hk))


	func _hand(side: String, dt: float) -> void:
		var h: Dictionary = hands[side]
		var fo: VoxelPart = f.arm[side].fore
		if fo.severed or fo.missing:     # (cut off as large as it was: it lies there so)
			var mi: Variant = w.hands.get(side)
			if mi != null and is_instance_valid(mi):
				mi.set_meta("large_k", float(h.k))
				mi.set_meta("large_pose", now(h))
			hands.erase(side)
			return
		if int(h.by) != 0 and not is_instance_id_valid(h.by) or not CastBody.hand_there(w, side) and h.to != 1.0:
			h.merge({"by": 0, "from": h.k, "to": 1.0, "u": 0.0}, true)
		if h.hold > 0.0 and h.u >= 1.0:
			h.hold -= dt
			if h.hold <= 0.0:
				h.merge({"by": 0, "hold": 0.0, "from": h.k, "to": 1.0, "u": 0.0}, true)
		if h.u < 1.0 or h.k != h.to:
			h.u = minf(1.0, h.u + dt / maxf(h.s, 0.05))
			h.k = lerpf(h.from, h.to, h.u * h.u * (3.0 - 2.0 * h.u)) if h.u < 1.0 else h.to
			_fit_hand(h, side)
			_weigh()
		if h.to == 1.0 and h.k == 1.0:
			h.shape.queue_free()
			hands.erase(side)
			_weigh()
			return
		var mid: Vector3 = fo.global_transform * h.shape.position
		h.v = (mid - h.was) / dt if (h.was as Vector3).is_finite() else Vector3.ZERO
		h.was = mid
		if h.swing >= 0.0:
			var was := float(h.swing)
			h.swing += dt / float(Tuning.value("growing.hand")["flick_s" if h.act == "flick" else "swing_s"])
			var go := float(Tuning.value("growing.hand").flick_go)
			if h.act == "flick" and h.swing < go:
				_point(h, side, fo, dt)
			if h.act == "flick" and was < go and h.swing >= go:
				_flick(h, side, fo)
			if h.swing >= 1.0:
				h.swing = -1.0
		if _bend(h, dt):
			h.box = Growing.hand_box(w, side, h.curl)
			_fit_hand(h, side)
		if h.swing < 0.0 or h.act != "flick":
			_sweep(h, side, fo)


	func _fit_hand(h: Dictionary, side: String) -> void:
		var box: AABB = h.box
		(h.shape.shape as BoxShape3D).size = box.size * h.k * float(Tuning.value("growing.hand").fit)
		h.shape.position = hand_xf(side) * box.get_center()
		h.shape.disabled = h.k <= 1.01


	## What its fingers do now.
	func now(h: Dictionary) -> String:
		if h.swing < 0.0:
			return h.pose
		if h.act == "flick":
			return "flick_load" if h.swing < float(Tuning.value("growing.hand").flick_go) else "flick_out"
		return "slap"


	## Its fingers on their way there; true while they move.
	func _bend(h: Dictionary, dt: float) -> bool:
		return LargeHand.bend(h.curl, now(h), dt)


	## Where the arm that carries it goes: held out at his side so as not to drag, and round before him in a swing.
	func mark(side: String) -> Dictionary:
		var h: Dictionary = hands[side]
		var c: Dictionary = Tuning.value("growing.hand")
		var on := clampf((float(h.k) - 1.0) / 1.5, 0.0, 1.0)
		if on <= 0.0:
			return {}
		var out := 1.0 if side == "R" else -1.0
		var rest: Array = c.rest
		var a: Array = c.swing_from
		var b: Array = c.swing_to
		var at := Vector2(rest[0], rest[1])
		if h.swing >= 0.0 and h.act == "flick":
			var up := clampf(minf(float(h.swing) / 0.35, (1.0 - float(h.swing)) / 0.2), 0.0, 1.0)
			at = at.lerp(Vector2(c.flick_at[0], c.flick_at[1]) + (h.aim as Vector2), smoothstep(0.0, 1.0, up))
		elif h.swing >= 0.0:
			var load_ := float(c.swing_load)
			var q := float(h.swing)
			if q < load_:
				at = at.lerp(Vector2(a[0], a[1]), smoothstep(0.0, 1.0, q / load_))
			else:
				var z := clampf((q - load_) / (0.75 - load_), 0.0, 1.0)
				at = Vector2(a[0], a[1]).lerp(Vector2(b[0], b[1]), z * z)
			at.y += float(h.high) * float(c.swing_high)
		return {"x": at.x * out, "y": at.y, "tuck": 0.0}


	## What the large hand runs into, at the speed it has: things break or fly, people go over.
	func _sweep(h: Dictionary, side: String, fo: VoxelPart) -> void:
		var c: Dictionary = Tuning.value("growing.hand")
		var v: Vector3 = h.v
		if h.swing >= 0.0:
			# (Drawn back it meets nobody; let go it has the swing's own speed along its round, whoever leans on it.)
			if h.swing < float(c.swing_load) or h.swing > 0.8:
				return
			var out := ((h.was as Vector3) - f.torso.global_position).slide(UP).normalized()
			var round_ := out.cross(UP) if side == "L" else UP.cross(out)
			if v.dot(round_) < float(c.swat_mps):
				v = round_ * float(c.swat_mps)
		if h.k < 1.5 or v.length() < float(c.least_mps):
			return
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = h.shape.shape
		q.transform = Transform3D(fo.global_basis.orthonormalized(), fo.global_transform * (h.shape as Node3D).position)
		q.margin = float(c.touch_m)      # (what stops the hand is touched, not entered)
		_hits(h, q, v, h.was)


	## The end of his fingers, as they are.
	func _tip(h: Dictionary, side: String, fo: VoxelPart) -> Vector3:
		var b: AABB = h.box
		return fo.global_transform * (hand_xf(side) * Vector3(b.get_center().x, b.position.y, b.get_center().z))


	## The finger drawn back is brought before the chest of who stands there, so that it is seen to touch him.
	func _point(h: Dictionary, side: String, fo: VoxelPart, dt: float) -> void:
		var c: Dictionary = Tuning.value("growing.hand")
		var ahead := Vector3(sin(f.yaw), 0.0, cos(f.yaw))
		var him: Variant = h.at
		if not (is_instance_valid(him) and him is Fighter):
			h.at = null
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = SphereShape3D.new()
			q.shape.radius = float(c.flick_see) * 0.5 * f.S
			q.transform.origin = f.torso.global_position + ahead * (q.shape.radius + 0.2)
			q.collision_mask = VoxelPart.LAYER_BODY
			q.exclude = _mine
			var near := INF
			for r: Dictionary in _space.intersect_shape(q, 24):
				var who: Fighter = (r.collider as VoxelPart).fighter if r.collider is VoxelPart else null
				if who != null and who != f and who.torso.global_position.distance_to(f.torso.global_position) < near:
					near = who.torso.global_position.distance_to(f.torso.global_position)
					h.at = who
			if h.at == null:
				return
		var him_: Fighter = h.at
		var off := him_.torso.global_position + him_.torso.global_basis.y * him_.torso.half_ext.y * 0.3 - _tip(h, side, fo)
		var out := 1.0 if side == "R" else -1.0
		var turn := Vector2(off.dot(ahead.cross(UP)) * out, off.y) * float(c.flick_aim) * dt
		h.aim = ((h.aim as Vector2) + turn).clamp(Vector2(-0.9, -0.9), Vector2(0.9, 0.5))


	## The finger let go: along the hand, over the room it opens into.
	func _flick(h: Dictionary, side: String, fo: VoxelPart) -> void:
		var c: Dictionary = Tuning.value("growing.hand")
		var b := Growing.hand_box(w, side, LargeHand.curl("flick_out"))
		var big := fo.global_basis.get_scale().x * float(h.k)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = BoxShape3D.new()
		q.shape.size = Vector3(b.size.x, b.size.y * float(c.flick_reach), b.size.z) * big
		var turn := fo.global_basis.orthonormalized()
		var at := fo.global_transform * (hand_xf(side) * Vector3(b.get_center().x, b.position.y, b.get_center().z))
		q.transform = Transform3D(turn, at)
		# (He flies where he who flicks looks, more than where the finger happens to point.)
		var ahead := Vector3(sin(f.yaw), 0.0, cos(f.yaw))
		_hits(h, q, (-turn.y).lerp(ahead, float(c.flick_ahead)).normalized() * float(c.flick_mps), at)
		Sfx.play("whoosh", at, 1.0)


	## The stones he is knocked off he leaves whole, and the next on his way, over which his feet trail; what he comes down on he breaks.
	func _leaves(who: Fighter, way: Vector3, met: Dictionary) -> void:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = BoxShape3D.new()
		q.shape.size = Vector3(2.0, 0.16, 2.0)
		q.transform.origin = Vector3(who.torso.global_position.x, who.ground_level, who.torso.global_position.z) + way.slide(UP) * 0.5
		q.collision_mask = VoxelPart.LAYER_WORLD
		for r: Dictionary in _space.intersect_shape(q, 16):
			if r.collider is Breakable and (r.collider as Breakable).family == "tile":
				met[r.collider.get_instance_id()] = true


	func _hits(h: Dictionary, q: PhysicsShapeQueryParameters3D, v: Vector3, at: Vector3) -> void:
		var c: Dictionary = Tuning.value("growing.hand")
		q.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY
		q.exclude = _mine
		var way := v.normalized()
		for r: Dictionary in _space.intersect_shape(q, 12):
			var b: Object = r.collider
			var who: Object = (b as VoxelPart).fighter if b is VoxelPart else b
			if who == null or who == f or (h.met as Dictionary).has(who.get_instance_id()):
				continue
			if who is Fighter:
				if h.act == "flick" and h.swing >= 0.0:
					# (A finger as thick as his chest: it takes the whole man, and not his head alone, whose neck it bent over his back.)
					b = (who as Fighter).torso
				var J := minf(float(c.man_J[1]), float(c.man_J[0]) * v.length() * h.k / float(c.most_k)) * pow(k, 2.5)
				h.met[who.get_instance_id()] = true
				Knockback.push_only(who as Fighter, J, (way + UP * float(c.lift)).normalized(), (b as VoxelPart).global_position, "", false, b as VoxelPart)
				var kb := Knockback.current      # (off his hand, the man does not fell him who swung it)
				if kb != null and is_instance_valid(kb) and kb.flights.has(who.get_instance_id()):
					var met: Dictionary = kb.flights[who.get_instance_id()].struck
					met[f.get_instance_id()] = true
					_leaves(who as Fighter, way, met)
				knocks.append({"what": "hand", "on": who.get_instance_id(), "J": J, "at": at, "broke": false})
				Sfx.play("thud", at, 1.0)
			elif b is Breakable and not (b as Breakable).broken:
				if (b as Breakable).family == "tile":
					continue
				h.met[who.get_instance_id()] = true
				_strike(b, at, way, "hand", float(c.thing_J) * v.length() * h.k / float(c.most_k) * pow(k, 2.5))
			elif b is RigidBody3D and not (b as RigidBody3D).freeze:
				h.met[who.get_instance_id()] = true
				(b as RigidBody3D).apply_central_impulse((way + UP * float(c.lift)) * v.length() * minf((b as RigidBody3D).mass, float(c.loose_kg)))
