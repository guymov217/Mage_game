extends "res://scripts/duel/pairs/pair_cast.gd"
## Telekinesis then Life: THE BONESETTER. A closed violet hand flies out, takes ONE limb and pulls it straight; the bone
## clicks and green matter knits along it. It is the only spell that mends a broken bone (broken to cracked, cracked to whole).
## The setting needs a moment of stillness: a blow on the patient, arcane on the hand or fire on the knitting spoils it.
## On a foe the same hand closes on the joint it touched: the blow of the grip, and living vines that drag at that limb.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const KNIT := [Color("7dffa0"), Color("3fd46a"), Color("c9ffd0")]
const BONE := Color("fff6e0")
var jobs: Array = []                 # {f, part, t, need, hand, from, state, was}
var stands: Array = []               # {kind, at, r, seen, born, spent}
var grips: Array = []
var pod: SolidPieces.Piece
var beam_t := -1.0
var beam_contact := {}
var _claimed := 0
var vox: VoxelShape


func start() -> void:
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)
	court.hits.landed.connect(_struck)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Color("5a22a8"), Color("9b4dff"), Color("7d3ce0")], "sparks": KNIT, "shape": "block", "light": Color("9b4dff"), "n": 6 if spec.form == "imbue" else 22}


func bolt() -> void:
	pod = throw_body("telekinesis", budget, _touched, _fist_cubes)
	cue("hand_out", ev.tip)


func _touched(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p.ward_hit or not hit.get("first", false) or hit.get("curtain", false):
		return
	if hit.body and (home.can_hit(hit.fighter) or friend(hit.fighter)):
		_lay(hit.fighter, hit.part, hit.at, p.pos, false)
	note("touched", hit.at)


func beam() -> void:
	beam_t = 0.0
	cue("hand_out", ev.tip)


func burst() -> void:
	_reach_round(ev.tip, by_size("fan_m"), 3, 38.0)


func nova() -> void:
	_reach_round(source.torso.global_position, spec.radius_m * float(cfg.nova_k), 99, 180.0)


## One bone each for up to `most` friends in reach (himself last, when nobody needs it more); foes there are gripped.
func _reach_round(at: Vector3, r: float, most: int, half_deg: float) -> void:
	var n := 0
	for f: Fighter in Growth.bodies():
		if n >= most or not f.alive or not is_instance_valid(f.torso) or f.torso.global_position.distance_to(at) > r:
			continue
		if f != source and (not sees(at, f.torso.global_position) or rad_to_deg((f.torso.global_position - at).slide(UP).angle_to(flat_aim())) > half_deg):
			continue
		if friend(f):
			if _worst(f) == null:
				continue
			_lay(f, null, f.torso.global_position, at, false)
		elif home.can_hit(f):
			var way := at.direction_to(f.torso.global_position)
			if warded(f, way, f.torso.global_position, "telekinesis"):
				continue
			_lay(f, Growth.lowest(f), Growth.lowest(f).global_position, at, true)
		n += 1
	if n == 0:
		note("nobody")
		_ghost(at + flat_aim() * r * 0.5)
	cue("hand_out", at)


func wall() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if not spot.is_finite():
		return
	lasting = true
	var side := flat_aim().cross(UP).normalized()
	for i in int(cfg.wall_hands):
		var foot := ground(spot + side * lerpf(-1.0, 1.0, float(i) / (int(cfg.wall_hands) - 1)) * spec.radius_m * float(cfg.wall_k))
		if foot.is_finite():
			stands.append({"kind": "wall", "at": foot, "r": float(cfg.wall_reach_m), "seen": {}, "born": 0.05 * i, "turn": i * 1.7})
	cue("hand_out", spot)


func rune() -> void:
	_stand("rune", spec.radius_m)


func raise() -> void:
	_stand("raise", by_size("post_m"))


func _stand(kind: String, r: float) -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		stands.append({"kind": kind, "at": spot, "r": r, "seen": {}, "born": 0.0, "turn": 0.0})
		cue("hand_out", spot)


func imbue() -> void:
	# His own limb is held straight while he fights: slower, and a blow does not spoil it.
	_lay(source, null, source.torso.global_position, source.torso.global_position + UP * 0.6, true)
	for j: Dictionary in jobs:
		j.need = float(j.need) * float(cfg.self_k)
		j.firm = true
	if jobs.is_empty():
		note("nobody")
		_ghost(source.torso.global_position + UP * 0.5 + flat_aim() * 0.5)


# ------------------------------------------------------------------------------------------------ the hand on a limb

static func worst_bone(f: Fighter) -> VoxelPart:
	var best: VoxelPart
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.hp <= 0.0 or p == f.head:
			continue
		var level := maxi(p.fracture, 2 if p.fractured else 0)
		if level > 0 and (best == null or level > maxi(best.fracture, 2 if best.fractured else 0)):
			best = p
	return best


func _worst(f: Fighter) -> VoxelPart:
	return worst_bone(f)


func _lay(f: Fighter, part: VoxelPart, at: Vector3, from: Vector3, quiet: bool) -> void:
	if jobs.any(func(j): return j.f == f and j.state == "set"):
		return
	if friend(f):
		var bone := _worst(f)
		if bone == null:
			note("whole", f)
			return
		jobs.append({"f": f, "part": bone, "t": 0.0, "need": float(cfg.set_s), "from": from, "state": "set", "was": bone.fracture, "hand": from})
		note("setting", String(bone.part_name))
		cue("hand_close", bone.global_position)
		return
	var way := (at - from).normalized()
	part = _limb_near(f, part, at)
	if quiet:
		strike(f, part, at, way, budget * float(cfg.touch_k), "telekinesis")
	var g := hold(f, at, float(cfg.foe_s), {"limbs": [part], "slow": float(cfg.limb_slow), "colors": KNIT + [Color("1d7a3f")], "turns": 3.2, "width_m": 0.055, "emit": 0.35, "wrap_s": 0.3})
	if g != null:
		grips.append(g)
	jobs.append({"f": f, "part": part, "t": 0.0, "need": float(cfg.foe_s) if g != null else 0.35, "from": from, "state": "grip", "was": 0, "hand": from, "grip": g})
	note("gripped", String(part.part_name))
	cue("hand_close", at)
	if f != source and home.can_hit(f):
		# The hand has him by the joint and tugs: he is pulled off his balance toward the caster.
		pay_off(f, (source.torso.global_position - f.torso.global_position).slide(UP).normalized(), float(cfg.tug_mps), {"kind": "smoulder", "linger_s": 0.1}, "telekinesis")


## The hand takes a limb. Touching his trunk, it shuts on the arm that hangs nearest.
func _limb_near(f: Fighter, part: VoxelPart, at: Vector3) -> VoxelPart:
	if f is Creature or part not in [f.torso, f.head]:
		return part
	var best := part
	for n: String in ["forearmL", "forearmR"]:
		var p: VoxelPart = f.by_name.get(n)
		if p != null and is_instance_valid(p) and not p.severed and not p.missing \
				and (best == part or p.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = p
	return best


func _ghost(at: Vector3) -> void:
	jobs.append({"f": null, "part": null, "t": 0.0, "need": 0.5, "from": at, "state": "empty", "was": 0, "hand": at})


## A blow on the patient while the bone is in the hand: it slips, and the bone stays as it was.
func _struck(h: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	for j: Dictionary in jobs:
		if j.state == "set" and j.f == f and not j.get("firm", false) and h.caster_id != source.slot:
			_spoil(j, "jolted")


func _spoil(j: Dictionary, why: String) -> void:
	j.state = "lost"
	j.t = 0.0
	note("spoiled", why)
	cue("hand_open", j.hand)


func _mend(j: Dictionary) -> void:
	var p: VoxelPart = j.part
	var f: Fighter = j.f
	var broken: bool = p.fracture >= 2 or p.fractured
	f._unbreak(p)
	if broken:
		p.fracture = 1
	if not preload("res://scripts/duel/pairs/life_suture.gd").extract(p):
		p.bleed = 0.0
		p.artery = 0.0
	j.state = "done"
	j.t = 0.0
	note("mended", {"part": String(p.part_name), "from": j.was, "to": p.fracture})
	cue("bone_click", p.global_position)


func step(dt: float) -> void:
	var met := meet_friend(pod)
	if not met.is_empty():
		_touched(pod, met)
	if beam_t >= 0.0:
		_hold_beam(dt)
	for s: Dictionary in stands:
		_watch_stand(s)
	for k in range(jobs.size() - 1, -1, -1):
		var j: Dictionary = jobs[k]
		j.t = float(j.t) + dt
		if j.state != "grip":
			_let_arm(j)
		if j.state in ["set", "grip"]:
			if not source.alive:
				if j.get("grip") != null and is_instance_valid(j.grip):
					j.grip.release("let_go")
				_spoil(j, "let_go")
				continue
			if not is_instance_valid(j.part) or j.part.severed or not is_instance_valid(j.f) or not j.f.alive:
				_spoil(j, "gone")
				continue
			j.hand = (j.hand as Vector3).lerp(j.part.global_position, minf(1.0, dt * 16.0))
		if j.state == "grip" and j.f != source and home.can_hit(j.f):
			_drag(j, dt)
		if j.state == "set":
			var p: VoxelPart = j.part
			if ClothLayer.on_fire(j.f):   # (living matter will not knit in a fire)
				_spoil(j, "burnt")
			elif float(j.t) >= float(j.need) and not SpellHits.cauterized(p):
				_mend(j)
				if beam_t >= 0.0 and _worst(j.f) != null and j.f.parts.has(p) and p.fracture == 1:
					# Held on, it goes on to the end: the same limb, cracked to whole.
					j.state = "set"
					j.t = 0.0
					j.was = 1
		elif j.state == "grip" and (float(j.t) >= float(j.need) or (j.grip != null and (not is_instance_valid(j.grip) or j.grip.done))):
			j.state = "lost"
			j.t = 0.0
		elif j.state in ["done", "lost", "empty"] and float(j.t) > 0.7:
			jobs.remove_at(k)


## The hand hauls the limb it holds toward the caster, out of his pose, and at every beat the man himself comes after it.
func _drag(j: Dictionary, dt: float) -> void:
	var f: Fighter = j.f
	var part: VoxelPart = j.part
	var way := (source.torso.global_position - f.torso.global_position).slide(UP)
	if way.length() < float(cfg.drag_near_m):
		return
	way = way.normalized()
	var w := f.get_parent() as Wizard
	var arm := String(part.part_name).right(1) if String(part.part_name).contains("arm") or String(part.part_name).begins_with("hand") else ""
	if w != null and arm != "":
		# The arm is stretched out toward the caster and down, whatever its owner wants of it.
		w.hauled[arm] = f.torso.global_position + way * float(cfg.arm_out_m) - UP * float(cfg.arm_down_m)
		j.arm = [w, arm]
	if not part.freeze and part != f.torso:
		var want := (way - UP * float(cfg.arm_down_m)).normalized()
		var dv := minf(float(cfg.limb_mps2) * dt, maxf(0.0, float(cfg.limb_mps) - (part.linear_velocity - f.torso.linear_velocity).dot(want)))
		part.apply_central_impulse(want * dv * part.mass)
	var n := int(float(j.t) / float(cfg.drag_beat_s))
	if n == int(j.get("beat", -1)):
		return
	# A tug: his hands answer less, his trunk is bent over the arm and turned by it, and his feet stumble after.
	j.beat = n
	var beat := float(cfg.drag_beat_s)
	f.daze(beat)
	if f.state == "stand" and f.on_ground and thing_ahead(f, way, float(cfg.drag_look_m)).is_empty():
		var hand_side := signf((part.global_position - f.torso.global_position).dot(way.cross(UP)))
		f.reel(way * float(cfg.drag_mps), beat, -hand_side * deg_to_rad(float(cfg.drag_turn_deg)), UP.cross(way) * deg_to_rad(float(cfg.drag_lean_deg)), beat * 1.1, 0.35)
	note("dragged", n)
	if n > 0:
		cue("vine_haul", part.global_position)


func _let_arm(j: Dictionary) -> void:
	if j.has("arm") and is_instance_valid(j.arm[0]):
		(j.arm[0] as Wizard).hauled.erase(j.arm[1])
	j.erase("arm")


func _hold_beam(dt: float) -> void:
	beam_t += dt
	if beam_t > spec.duration_s or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())) or not source.alive:
		beam_t = -1.0
		for j: Dictionary in jobs:
			if j.state == "set":
				_spoil(j, "let_go")
		return
	if not jobs.is_empty():
		return
	var hand := ev.caster.tip()
	var aim: Vector3 = ((ev.aim_fn.call() as Vector3) - hand).normalized() if ev.aim_fn.is_valid() else ev.aim_dir
	beam_contact = SpellPhysics.beam_contact(hand, hand + aim * minf(by_size("reach_m"), beam_t * float(cfg.beam_mps)), source)
	var part := beam_contact.get("collider") as VoxelPart
	if part != null and is_instance_valid(part.fighter) and (friend(part.fighter) or home.can_hit(part.fighter)):
		if friend(part.fighter) or not warded(part.fighter, aim, beam_contact.at, "telekinesis"):
			if not told.has("gripped"):
				_lay(part.fighter, part, beam_contact.at, hand, true)


func _watch_stand(s: Dictionary) -> void:
	if s.has("spent") or retired or age < float(cfg.root_s) + float(s.born) or age > spec.duration_s:
		return
	for f: Fighter in Growth.bodies():
		var id := f.get_instance_id()
		if s.seen.has(id) or not f.alive or not is_instance_valid(f.torso) or not (friend(f) or home.can_hit(f)):
			continue
		if flat_gap(f, s.at) > float(s.r) or f.in_air():
			continue
		if friend(f) and _worst(f) == null:
			continue
		for other: Dictionary in stands:
			other.seen[id] = true
		_lay(f, Growth.lowest(f), Growth.lowest(f).global_position, s.at + UP * 0.5, true)
		note("sprung", f)
		if s.kind == "rune":
			s.spent = age
			return


# ------------------------------------------------------------------------------------------------ counters

func arcane(at: Vector3, r: float) -> void: _break_near(at, r, "opened")


func flame(at: Vector3, r: float) -> void:
	_break_near(at, r, "burnt")


func blade(_a: Vector3, _b: Vector3, _r: float) -> void:
	pass


func _break_near(at: Vector3, r: float, why: String) -> void:
	for j: Dictionary in jobs:
		if j.state in ["set", "grip"] and (j.hand as Vector3).distance_to(at) <= r:
			if j.get("grip") != null and is_instance_valid(j.grip):
				j.grip.release(why)
			_spoil(j, why)
	for s: Dictionary in stands:
		if not s.has("spent") and (s.at as Vector3).distance_to(at) <= r:
			s.spent = age
			note("spoiled", why)


func retire() -> void:
	super()
	for s: Dictionary in stands:
		if not s.has("spent"):
			s.spent = age


func over() -> bool:
	return age > 0.4 and beam_t < 0.0 and jobs.is_empty() and (pod == null or not pod.in_flight()) \
		and not grips.any(func(g): return is_instance_valid(g)) \
		and stands.all(func(s): return age > spec.duration_s + 0.6 or (s.has("spent") and age - float(s.spent) > 0.7))


# ------------------------------------------------------------------------------------------------ the look

func _fist_cubes(t: float, _v: float) -> Array:
	var out := []
	var s := by_size("hand_m")
	Hand.cubes(out, Transform3D(Basis(Vector3.FORWARD, t * 1.2), Vector3.ZERO), s, 0.30 + 0.30 * smoothstep(0.0, 0.5, t), 1.2)
	# A still ring of matter closes round the wrist and the thread runs back to the wand: held, never blown.
	for i in 18:
		var a := TAU * i / 18.0 - t * 2.5
		out.append(VoxelShape.cube(Vector3(cos(a), sin(a), 0) * s * 0.42 + Vector3(0, 0, s * 0.55), s * 0.09, Hand.RIM if i % 3 == 0 else Hand.MAIN, 1.0))
	for i in 12:
		out.append(VoxelShape.cube(Vector3(0, 0, s * 0.7 + i * 0.13), s * 0.10 * (1.0 - i / 14.0), Hand.DEEP if i % 2 else KNIT[1], 0.7))
	return out


func _process(_dt: float) -> void:
	if vox == null:
		return
	var out := []
	var s := by_size("hand_m")
	for j: Dictionary in jobs:
		var t: float = j.t
		if j.state == "empty":
			Hand.cubes(out, Hand.facing(j.hand, flat_aim()), s, clampf(t * 2.5, 0.0, 0.9), 1.0 - t)
			continue
		if not is_instance_valid(j.part) or not is_instance_valid(j.f):
			continue
		_limb(out, j, t, s)
	if beam_t >= 0.0:
		_beam_cubes(out, s)
	for st: Dictionary in stands:
		_stand_cubes(out, st, s)
	vox.set_cubes(out)


## The hand round the limb, a splint of light down the bone's line, and the knitting that climbs it.
func _limb(out: Array, j: Dictionary, t: float, s: float) -> void:
	var p: VoxelPart = j.part
	var tr := p.global_transform.orthonormalized()
	var half: Vector3 = p.half_ext
	var out_way: Vector3 = (p.global_position - j.f.torso.global_position).slide(UP)
	out_way = out_way.normalized() if out_way.length() > 0.05 else flat_aim()
	var u := clampf(t / float(j.need), 0.0, 1.0)
	# It arrives open, palm to whoever watches, swings round the limb and only then shuts, fingers first and the thumb over them.
	var came := clampf(t / (float(j.need) * float(cfg.arrive_k if j.state == "set" else cfg.arrive_foe_k)), 0.0, 1.0) if j.state in ["set", "grip"] else 1.0
	var shut := smoothstep(0.45, 1.0, came)
	var fade := 1.0 if j.state in ["set", "grip"] else clampf(1.0 - t / 0.5, 0.0, 1.0)
	var open: float = 0.0 if j.state in ["set", "grip"] else 0.7 * clampf(t / 0.25, 0.0, 1.0)
	# It shakes as it pulls and then goes still on the click.
	var strain := sin(age * 52.0) * 0.014 * (1.0 - u) if j.state == "set" else 0.0
	if fade > 0.05:
		var from_way := out_way
		var eye := get_viewport().get_camera_3d()
		if eye != null and came < 1.0:
			var away := (p.global_position - eye.global_position).slide(tr.basis.y).normalized()
			from_way = out_way.slerp(away, 1.0 - smoothstep(0.2, 0.9, came)).normalized() if away.length() > 0.5 and out_way.dot(away) > -0.95 else out_way
		var seat: Vector3 = (j.hand as Vector3) + from_way * open * 0.3 + out_way * (1.0 - came) * 0.62 + UP * (strain + (1.0 - came) * 0.34)
		Hand.cubes(out, Hand.round_limb(seat, tr.basis.y, from_way, half.x, s), s * (0.6 + 0.4 * fade), 0.92 * shut - open, (1.0 + 0.6 * u) * fade)
	var n := 13
	var r := maxf(half.x, half.z) * 1.35 + 0.05
	var full: float = u if j.state == "set" else (1.0 if j.state == "done" else 0.0)
	for i in n:
		var v := float(i) / (n - 1)
		if v > full:
			break
		var y := lerpf(-half.y * 1.05, half.y * 1.05, v)
		for k in 3:
			var a := v * 9.0 + TAU * k / 3.0 + age * 0.8
			out.append(VoxelShape.cube(tr * Vector3(cos(a) * r, y, sin(a) * r), 0.066 * (fade if j.state == "done" else 1.0), KNIT[(i + k) % 3], 0.9))
	if j.state == "done":
		# The click: a ring of bone-white chips jumps off the mended place and falls.
		for i in 20:
			var a := TAU * i / 20.0
			var d := Vector3(cos(a), 0.6 + 0.4 * sin(i * 2.7), sin(a))
			out.append(VoxelShape.cube(p.global_position + d * (0.2 + t * 1.5) - UP * 3.2 * t * t, 0.07 * maxf(0.0, 1.0 - t * 1.5), BONE if i % 2 == 0 else KNIT[2], 1.6 * (1.0 - t)))
	elif j.state == "lost":
		for i in 14:
			var a := i * 2.4
			out.append(VoxelShape.cube((j.hand as Vector3) + Vector3(cos(a), 0.3, sin(a)) * (0.15 + t * 0.9) - UP * 4.0 * t * t, 0.08 * maxf(0.0, 1.0 - t * 1.6), Hand.MAIN if i % 2 else Hand.DEEP, 0.7))
	var d := VfxDirector.current
	if is_instance_valid(d) and not j.has("lamp"):
		j.lamp = d.lights.request("travel", KNIT[0] if friend(j.f) else Hand.MAIN, float(cfg.lamp), float(cfg.lamp_m), p.global_position)
	if is_instance_valid(d):
		d.lights.move(j.lamp, p.global_position + out_way * 0.45 - UP * 0.1)     # (outside the sleeve: it lights the hand, not the inside of his arm)
		if j.state not in ["set", "grip"]:
			d.lights.release(j.lamp)


func _beam_cubes(out: Array, s: float) -> void:
	var a := ev.caster.tip()
	var b: Vector3 = jobs[0].hand if not jobs.is_empty() else (beam_contact.at if not beam_contact.is_empty() else a + ev.aim_dir * minf(by_size("reach_m"), beam_t * float(cfg.beam_mps)))
	var run := a.distance_to(b)
	var way := a.direction_to(b)
	var side := way.cross(UP).normalized()
	var lift := side.cross(way)
	var n := int(run / 0.13)
	for i in n:
		var u := float(i) / maxf(1, n)
		var p := a + way * run * u
		# A chain of closed links, violet, with the green of life beading down it to the limb.
		var ang := (0.0 if i % 2 == 0 else PI * 0.5)
		for k in 4:
			var th := ang + PI * 0.5 * k
			out.append(VoxelShape.cube(p + (side * cos(th) + lift * sin(th)) * 0.06, 0.055, Hand.MAIN if i % 2 == 0 else Hand.DEEP, 0.8))
		if fposmod(u * 6.0 - age * 2.2, 1.0) < 0.28:
			out.append(VoxelShape.cube(p, 0.085, KNIT[0], 1.5))
	if jobs.is_empty():
		Hand.cubes(out, Hand.facing(b, way), s, 0.15, 1.1)


func _stand_cubes(out: Array, st: Dictionary, s: float) -> void:
	var grow := clampf((age - float(st.born)) / float(cfg.root_s), 0.0, 1.0)
	grow = 1.0 - pow(1.0 - grow, 3.0)
	var going := maxf(age - spec.duration_s, age - float(st.spent) if st.has("spent") else 0.0)
	var k := grow * clampf(1.0 - going / 0.6, 0.0, 1.0)
	if k <= 0.02:
		return
	var at: Vector3 = st.at
	if st.kind == "rune":
		# Two closed bands of violet stone, a bone laid across them, an open palm under it.
		for i in 52:
			var a := TAU * i / 52.0
			out.append(VoxelShape.cube(at + Vector3(cos(a), 0, sin(a)) * float(spec.radius_m) * k + UP * 0.03, 0.10, Hand.MAIN if i % 4 else Hand.RIM, 0.5 if i % 4 else 1.3))
			if i % 2 == 0:
				out.append(VoxelShape.cube(at + Vector3(cos(a), 0, sin(a)) * float(spec.radius_m) * 0.72 * k + UP * 0.03, 0.08, KNIT[i % 3], 0.5))
		for i in 15:
			var x := (i / 14.0 - 0.5) * float(spec.radius_m) * 1.1 * k
			var fat := 2 if i in [0, 1, 13, 14] else 1
			for j in fat:
				out.append(VoxelShape.cube(at + Vector3(x, 0.10 + 0.02 * sin(age * 2.0), (j - 0.5 * (fat - 1)) * 0.13), 0.11, BONE, 0.6))
		Hand.cubes(out, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + UP * 0.09), float(spec.radius_m) * 0.6 * k, 0.1 + 0.1 * sin(age * 1.6), 0.8)
		return
	var tall := (1.55 if st.kind == "raise" else 0.75 + 0.3 * sin(float(st.turn))) * k
	var n := int(tall / 0.09)
	for i in n:
		var u := float(i) / maxf(1.0, n)
		for j in 3:
			var a := TAU * j / 3.0 + u * 5.0
			out.append(VoxelShape.cube(at + Vector3(cos(a), 0, sin(a)) * 0.085 + UP * tall * u, 0.12, KNIT[1] if (i + j) % 4 == 0 else (Hand.DEEP if st.kind == "wall" else BONE.darkened(0.15)), 0.3))
	var way := Vector3(sin(float(st.turn) + age * 0.5) * 0.5, 1.0, cos(float(st.turn) + age * 0.6) * 0.5)
	Hand.far_cubes(out, Hand.facing(at + UP * (tall + s * 0.35), way), s * k * (1.0 if st.kind == "wall" else 1.2), 0.18 + 0.16 * sin(age * 2.0 + float(st.turn)), 1.0)


func _exit_tree() -> void:
	for j: Dictionary in jobs:
		_let_arm(j)
	if is_instance_valid(VfxDirector.current):
		for j: Dictionary in jobs:
			if j.has("lamp"):
				VfxDirector.current.lights.release(j.lamp)


## Where a bot at `at` would be caught (see UniquePairs.hazard).
func hazard(at: Vector3) -> Vector3:
	for s: Dictionary in stands:
		if not s.has("spent") and near_flat(s.at, at, float(s.r)):
			return s.at
	return Vector3.INF
