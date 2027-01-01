extends "res://scripts/duel/pairs/pair_forms.gd"
## Gravity then Space: FREEFALL. The floor tears open under him and hangs, still torn, three metres over his head. He sinks into
## the one and comes out of the other in the same instant, again and again, each time faster, with nothing under him; then the
## slabs ram shut and the last fall is stopped by the stone, at all the speed he gained. The shadow stays where it was drawn.
## The mouths are the shared passage (scripts/duel/passage.gd). This file owns who falls, how fast, and what the floor does to him.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Art := preload("res://scripts/duel/pairs/freefall_art.gd")
const Passage := preload("res://scripts/duel/passage.gd")
const BrokenLeg := preload("res://scripts/fighter/broken_leg.gd")
const FIRST := &"freefall_first"
const COUNT := &"freefall_passes"
const EYE_Y := &"passage_y"          # the height his own camera keeps while he falls round (MagisterCam.pivot)
const AREA := ["burst", "nova", "wall", "raise"]
var wells := []
var falling := []
var settling := []                   # who left the line of the fall: he comes down gently {f, t}
var folding := []                    # who has just struck the stone: his limbs give under him {f, t, broken}
var spat := []                       # a hat that came back out of the far mouth and may lie on him a while {n, hat, f, t, still, mask}
var holes := []                      # every passage of this cast that is still drawn
var snapping := []                   # the leg he came down on, the step after the blow {f, p, J}
var kept := []                       # what fell off him and waits over the far mouth {n, hole, f, at, mask, hat}
var jet := {}
var height := 0.0
var delay := 0.0
var _next := 0.0
var _tried := {}
var _answer := -1


func start() -> void:
	height = Tuning.f("space.drop_height_m")
	delay = Tuning.f("combo.gravity_drop_delay_s")
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.SLATE, "sparks": [Art.MINT, Art.JADE], "light": Art.JADE, "n": 13}


func busy() -> bool:
	holes = holes.filter(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion())
	return not wells.is_empty() or not falling.is_empty() or not settling.is_empty() or not kept.is_empty() or not snapping.is_empty() or not folding.is_empty() or not spat.is_empty() or not holes.is_empty() or _answer >= 0


func _mark(at: Vector3, radius: float, k: float, span: float) -> void:
	if not at.is_finite():
		return
	# As high as the place allows: a man has to fit over the far mouth.
	var up := -1.0
	for h: float in cfg.heights_m:
		if sees(at + UP * 0.12, at + UP * (h + 1.95)):
			up = h
			break
	if up < 0.0:
		up = float((cfg.heights_m as Array)[-1])
		if not sees(at + UP * 0.12, at + UP * (up + 0.16)):
			return
	lasting = true
	var w := {"at": at, "r": radius, "k": k, "born": age, "due": age + delay,
		"end": age + delay + span, "open": false, "soft": false, "rock": 0, "next": age + delay, "h": up, "shut": false}
	w["hole"] = _tear_open(w)
	wells.append(w)
	height = up
	if wells.size() == 1:
		cue("passage_strain", at)
	note("marker", at)


## The opening of one well. Its slabs reach no further than the walls round it, and it lies on the highest of its flagstones.
func _tear_open(w: Dictionary) -> Node3D:
	var at: Vector3 = w.at
	var many: bool = spec.form in ["wall", "nova", "burst"]
	var r := float(w.r) * (0.66 if many else 1.0)
	var reach := []
	var top := at.y
	for s in Passage.N:
		var d := Vector3.RIGHT.rotated(UP, -(s + 0.5) / Passage.N * TAU)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + UP * 0.25, at + UP * 0.25 + d * (r + 0.15), MASK))
		reach.append(1.0 if hit.is_empty() else clampf((at.distance_to(hit.position - UP * 0.25) - 0.15) / r, 0.3, 1.0))
		var foot := ground(at + d * r * float(reach[-1]) * 0.8)
		if foot.is_finite() and foot.y - at.y < 0.12:
			top = maxf(top, foot.y)
	var p := Passage.open(self, {"at": Vector3(at.x, top + 0.012, at.z), "shift": UP * float(w.h), "r": r, "seed": cast_id * 7 + wells.size(),
		"warn_s": delay, "reach": reach, "late": many})
	holes.append(p)
	return p


func bolt() -> void:
	_mark(spot_ahead(), float(cfg.bolt_m), 1.0, float(cfg.open_s))


func burst() -> void:
	var middle := feet_point() + flat_aim() * float(cfg.ring_m)
	for i in [0, -1, 1]:
		var p := ground(middle + flat_aim().cross(UP) * (float(cfg.fan_m) * i))
		if p.is_finite() and sees(ev.tip, p + UP * 0.1):
			_mark(p, float(cfg.burst_m), 0.59, float(cfg.open_s))


func nova() -> void:
	for p: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		_mark(p, float(cfg.nova_m), 0.69, float(cfg.open_s))


func wall() -> void:
	var centre := spot_ahead()
	for p: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		if centre.is_finite() and sees(centre + UP * 0.15, p + UP * 0.15):
			_mark(p, float(cfg.wall_m), 0.77, spec.duration_s)


func beam() -> void:
	super()
	cue("prism_ray", ev.tip)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("rune_carve", spot)


func raise() -> void:
	_mark(spot_ahead(), float(cfg.raise_m), 0.79, spec.duration_s)


func imbue() -> void:
	set_coat(func(h: HitEvent, p: VoxelPart) -> void:
		if not retired and coat > 0.0:
			coat = 0.0
			_answer = h.caster_id
			note("shed", p))
	cue("charge_hum_rise", ev.tip)


func _write(dt: float) -> void:
	if _answer >= 0:
		for f: Fighter in others():
			if f.slot == _answer and flat_gap(f, feet_point()) < float(cfg.coat_m) and sees(source.torso.global_position, f.torso.global_position):
				_mark(ground(f.torso.global_position), float(cfg.bolt_m), 0.65, float(cfg.open_s))
				break
		_answer = -1
	if not trap.is_empty() and sprung() != null:
		_mark(trap.at, float(trap.r), 0.79, float(cfg.open_s))
		trap.clear()
	jet = stream(dt)
	if not jet.is_empty() and age >= _next and wells.size() < 2:
		var p := ground(jet.to)
		if p.is_finite() and not wells.any(func(w): return p.distance_to(w.at) < float(cfg.beam_spacing_m)):
			_next = age + float(cfg.beam_repeat_s)
			_mark(p, float(cfg.bolt_m), 0.68, float(cfg.open_s))


func work(dt: float) -> void:
	_settle(dt)
	_snap()
	_fold(dt)
	_give_back()
	_lie_on_him(dt)
	if retired:
		return
	_write(dt)
	for drop: Dictionary in falling.duplicate():
		if drop.f is Creature:
			_descent_of_a_beast(drop, dt)
		else:
			_descent(drop, dt)
	var targets := others()
	for w: Dictionary in wells.duplicate():
		if age >= float(w.end):
			wells.erase(w)
			w.hole.shut(0.22, false)
			w.hole.finish(0.7)
			continue
		if age < float(w.due) or w.shut:
			continue
		if not w.open:
			w.open = true
			w.hole.tear(_nearest(w, targets))
			if not told.has("open"):
				cue("passage_tear", w.at)
				_dust(w.at, 0.5)
			note("open", w.at)
		if spec.form == "raise" and age >= float(w.next) and w.rock < int(cfg.rock_n):
			_rubble(w)
		for f: Fighter in targets:
			if _tried.has(f.get_instance_id()) or not f.alive or (not f is Creature and friend(f)):
				continue
			if flat_gap(f, w.at) > float(w.r) or DuelDodge.passing(f):
				continue
			var contact := skin_at(f, w.at + UP * float(w.h))
			if absf(contact.y - w.at.y) > float(w.h) + 0.65 or not sees(w.at + UP * 0.18, contact):
				continue
			_begin(w, f)
		_hold_up(w)
	if not wells.is_empty():
		_sweep(dt)


func _nearest(w: Dictionary, among: Array) -> Vector3:
	var best := Vector3.INF
	for f: Fighter in among:
		if f.alive and flat_gap(f, w.at) <= float(w.r) and (not best.is_finite() or flat_gap(f, w.at) < (best - w.at).slide(UP).length()):
			best = f.torso.global_position
	return best


## Whom the hole does not take still has stone under his boots: a man on his guard, a friend, whoever lies there.
func _hold_up(w: Dictionary) -> void:
	var under := []
	for f: Fighter in Growth.bodies():
		if under.size() >= 3 or not is_instance_valid(f.torso) or falling.any(func(d): return d.f == f):
			continue
		var p := f.torso.global_position
		if flat_gap(f, w.at) < w.hole.r + 0.35 and p.y - w.at.y < 1.6:
			under.append(Vector4(p.x, 0.0, p.z, 0.52))
	w.hole.cover(under)


## Room for a man in the shaft and over it: his trunk all the way down, the whole of him, arms and all, where he comes out.
## A low wall beside the hole is no roof, and loose stones on the floor are no wall.
func _room(f: Fighter, base: Vector3, rise: float, first: bool) -> bool:
	if first:
		# (A floor, though an earlier fall may have broken it and a wall may stand close on one side of him.)
		var bad := 0
		for o: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var p := Path._floor(self, base + o * 0.53, true)
			print("DBG old ", Path._floor(self, base + o * 0.53))
			print("DBG probe ", o, " ", p)
			var dq := PhysicsRayQueryParameters3D.create(base + o * 0.53 + UP * 0.3, base + o * 0.53 - UP * 0.42, 1)
			dq.hit_from_inside = true
			print("DBG ray ", get_world_3d().direct_space_state.intersect_ray(dq))
			if not p.is_finite() or absf(p.y - base.y) > float(cfg.uneven_m):
				bad += 5 if o == Vector3.ZERO else 1
		print("DBG bad ", bad, " base ", base, " state ", f.state, " guarded ", Knockback.guarded(f), " tor ", f.torso.global_position)
		if bad > 1:
			return false
	var ext := Vector3(0.39, 1.92, 0.39)
	var skip: Array[RID] = []
	for item: RigidBody3D in Path.limbs(f):
		if item.freeze:
			return false
		skip.append(item.get_rid())
		var half: Vector3 = item.half_ext if item is VoxelPart else Vector3.ONE * 0.12
		var b := item.global_basis
		var off := (item.global_position - f.torso.global_position).abs()
		off.y = item.global_position.y - base.y
		ext = ext.max(off + b.x.abs() * half.x + b.y.abs() * half.y + b.z.abs() * half.z)
	if f.air != null:
		ext = f.air.room(ext, f.torso.global_position.y - base.y).max(Vector3(0.39, 1.92, 0.39))
	var here := Vector3(f.torso.global_position.x, base.y, f.torso.global_position.z)
	for part: Array in [[Vector3(0.4, rise + 1.0, 0.4), 0.5], [Vector3(ext.x * 2.0, ext.y - 0.35, ext.z * 2.0), rise + 0.35]]:
		var box := BoxShape3D.new()
		box.size = part[0]
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.exclude = skip
		q.collision_mask = Path.SOLID
		q.transform = Transform3D(Basis.IDENTITY, here + UP * (float(part[1]) + box.size.y * 0.5))
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 12):
			print("DBG hit ", hit.collider, " ", hit.collider.get_parent(), " at ", hit.collider.global_position, " box ", part, " layer ", hit.collider.collision_layer)
			var on: Object = hit.collider
			if on is RigidBody3D and not (on as RigidBody3D).freeze and not on is VoxelPart:
				continue
			return false
	return true


func _limit(f: Fighter) -> int:
	if f is Creature:
		return mini(2, int(cfg.pass_limit))
	return int(cfg.body_passes_area if spec.form in AREA else cfg.body_passes)


func _begin(w: Dictionary, f: Fighter) -> void:
	var base := ground(f.torso.global_position, float(w.h) + 1.6)
	if not base.is_finite() or absf(base.y - w.at.y) > 0.36:
		return
	_tried[f.get_instance_id()] = true
	var run := f.torso.linear_velocity.slide(UP)
	var flight := {"f": f, "w": w, "base": base, "y": f.torso.global_position.y, "passes": 0,
		"speed": float(cfg.drop_mps), "start": age, "soft": bool(w.soft), "last": bool(w.soft), "stuck": 0,
		"run": run, "tip": run.length() > float(cfg.tip_mps), "brushed": 0}
	# A raised Ward holds the floor under him: the slabs ram shut again, the Ward pays for it and he is only jolted.
	var pane := null if f is Creature else DuelWard.of_fighter(f)
	if pane != null and pane.up:
		DuelWard.take(f, Tuning.f("defense.ward_area_cost"), Vector3(f.torso.global_position.x, w.at.y + 0.1, f.torso.global_position.z), "space")
		note("floor_held", f)
		_land(flight, float(cfg.soft_k))
		_shut_empty(w)
		return
	var permitted := not Knockback.guarded(f) and f.state == "stand" and f.holding == null and not is_instance_valid(f.grabbed_by)
	if f is Creature:
		permitted = not (f as Creature).boss and float(home.room.yields(f)) > 0.0 and not (f as Creature).reactor().guarded()
	elif "step" in RuneTrap.takes(f) or f.in_air() or f.jump_t > 0.0:
		permitted = false
		flight.soft = true
	print("DBG permitted ", permitted, " ", f.state, " g ", Knockback.guarded(f), " air ", f.in_air(), " jump ", f.jump_t, " hold ", f.holding)
	# A blocked ceiling or an immovable boss receives only the weight at
	# ground level. The creature director still checks the actual body part.
	if not permitted or not (Path.clear(self, f, base, base, float(w.h)) if f is Creature else _room(f, base, float(w.h), true)):
		note("grounded", f)
		_land(flight, float(cfg.shallow_k))
		return
	if not RuneTrap.claim_control(f, float(cfg.limit_s) + float(cfg.down_s)):
		note("immune", f)
		_land(flight, float(cfg.shallow_k))
		return
	falling.append(flight)
	if f is Creature:
		_pass_a_beast(flight)
		return
	w.hole.enter(f)
	flight.speed = minf(float(cfg.fall_start_mps), float(cfg.drop_mps))
	f.set_meta(EYE_Y, f.torso.global_position.y)
	_pass(flight)


# ------------------------------------------------------------------------------------------------ the fall

## He is through once more: the length of the shaft, exactly, so the picture of him does not change in that step. The real
## wand and every joint go with him, and he keeps all the speed he has.
func _pass(drop: Dictionary) -> void:
	var f: Fighter = drop.f
	var w: Dictionary = drop.w
	drop.passes += 1
	Passage.carry(f, UP * float(w.h))
	f.jump_t = maxf(f.jump_t, 0.11)
	w.end = maxf(w.end, age + float(cfg.open_s))
	note("passes", drop.passes)
	note("exit_speed", drop.speed)
	var top: Vector3 = w.at + UP * float(w.h)
	if drop.passes == 1:
		f.set_meta(FIRST, flat_aim())
		cue("freefall_drop", top)
	else:
		f.remove_meta(FIRST)
		cue("freefall_wind_%d" % mini(4, drop.passes), top)
		# (Nothing carries him any more: his legs give up looking for the floor.)
		if f.state == "stand":
			f.fall(maxf(0.3, float(cfg.limit_s) + float(cfg.down_s) - (age - float(drop.start))))
	if drop.passes == 2:
		_lose_hat(drop)
	elif drop.passes == 3:
		_lose_hem(f)
	# (Every time round the slabs stand a little closer to him.)
	w.hole.narrow = float((cfg.narrow as Array)[mini(drop.passes, (cfg.narrow as Array).size()) - 1])
	w.hole.rush = 1.0 + 0.6 * drop.passes
	if drop.soft or drop.passes >= _limit(f):
		_last_time(drop)


## Nothing opens for him again. The slabs start together behind him and meet just before he does.
func _last_time(drop: Dictionary) -> void:
	drop.last = true
	var w: Dictionary = drop.w
	if w.shut:
		return
	w.shut = true
	var cap := _cap(drop)
	var t := _fall_s(float(drop.speed), maxf(0.1, _low(drop.f).y - float(drop.base.y)), cap)
	w.hole.shut(maxf(0.04, t - 0.025), not drop.soft, Passage.NEAR)
	w.end = maxf(w.end, age + t + float(cfg.keep_wait_s) + 1.0)
	for other: Dictionary in falling:
		if is_same(other.w, w) and not is_same(other, drop) and not other.f is Creature:
			other.last = true
			w.hole.hurry(other.f, 0.08)


func _cap(drop: Dictionary) -> float:
	return float(cfg.cap_mps) * float(cfg.soft_k) if drop.soft else float(cfg.fall_cap_mps)


## How long a fall of `m` metres takes from `v` (m/s), never faster than `cap`.
func _fall_s(v: float, m: float, cap: float) -> float:
	var g := float(cfg.fall_g)
	var t_cap := maxf(0.0, (cap - v) / g)
	var m_cap := v * t_cap + 0.5 * g * t_cap * t_cap
	return (sqrt(v * v + 2.0 * g * m) - v) / g if m <= m_cap else t_cap + (m - m_cap) / cap


## The lowest point of him now.
func _low(f: Fighter) -> Vector3:
	var best := Vector3(0, INF, 0)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			var q := _under(p)
			if q.y < best.y:
				best = q
	return best


static func _under(p: VoxelPart) -> Vector3:
	var b := p.global_transform.basis.orthonormalized()
	var e := p.half_ext
	return p.global_position - b.x * e.x * signf(b.x.y) * 0.9 - b.y * e.y * signf(b.y.y) - b.z * e.z * signf(b.z.y) * 0.9


func _descent(drop: Dictionary, dt: float) -> void:
	var f: Fighter = drop.f
	if not is_instance_valid(f) or not is_instance_valid(f.torso) or not home.can_hit(f) or not f.alive:
		_let_out(drop, false)
		return
	var w: Dictionary = drop.w
	if drop.passes == 1 and DuelDodge.passing(f):
		note("escaped", f)
		_let_out(drop, true)
		_shut_empty(w)
		return
	if is_instance_valid(f.grabbed_by):
		note("caught", f)
		_let_out(drop, true)
		_shut_empty(w)
		return
	var dy := f.torso.global_position.y - float(drop.y)
	if dy > float(cfg.return_m):
		f.jump_t = maxf(f.jump_t, 3.0 * dt)
	f.prev_vy = 0.0
	# One speed for the whole body, kept at every mouth and only ever growing. The body's own weight is part of it.
	var now := f.torso.linear_velocity
	var was := float(drop.speed)
	drop.speed = minf(_cap(drop), was + float(cfg.fall_g) * dt)
	drop.stuck = drop.stuck + 1 if now.y > -0.25 * was and was > 3.0 else 0
	var off: Vector3 = ((w.at as Vector3) - f.torso.global_position).slide(UP)
	var way: Vector3 = (off / maxf(0.05, float(cfg.centre_s))).limit_length(2.4) + (drop.run as Vector3) * float(cfg.side_keep) * exp(-(age - float(drop.start)) * 4.0)
	var dv := (way - now.slide(UP)) * minf(1.0, dt * 9.0)
	dv.y = -float(drop.speed) - now.y
	for body: RigidBody3D in Path.limbs(f):
		body.linear_velocity += dv
	_pose(drop, dt)
	var low := _low(f)
	if drop.last:
		if low.y - float(drop.base.y) <= float(drop.speed) * dt + 0.02 or dy < -0.75 or drop.stuck > 5:
			_meet_the_floor(drop, low)
		return
	if dy > float(cfg.return_m) and drop.stuck <= 5:
		if drop.passes > 1:
			_brush(drop)
		return
	var base := ground(f.torso.global_position, float(w.h) + 1.6)
	if w.shut or drop.stuck > 5 or flat_gap(f, w.at) > float(w.r) + 0.3 or not base.is_finite() or absf(base.y - drop.base.y) > 0.2 \
			or not _room(f, base, float(w.h), false):
		_last_time(drop)
		return
	_pass(drop)


## How he holds himself in the fall. His arms, his legs, his head and his robe are the shared piece's (AirBody: he windmills and kicks,
## the wilder the longer); this file only keeps him the right way up, more or less, and says how the last time ends: one boot first.
func _pose(drop: Dictionary, dt: float) -> void:
	var f: Fighter = drop.f
	var t := age - float(drop.start)
	var rate := minf(1.0, dt * 26.0)
	if f.air != null and not drop.last:
		f.air.through = 3.0 * dt
	if drop.passes < 2:
		return
	var trunk := f.torso
	if drop.tip and drop.last:
		# Whoever ran in goes over: he comes down on his shoulder.
		var axis := UP.cross((drop.run as Vector3).normalized())
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.freeze:
				var arm := p.global_position - trunk.global_position
				p.linear_velocity += (axis * float(cfg.tip_spin)).cross(arm) * minf(1.0, dt * 14.0) * 0.5
				Knockback._spin(p, (axis * float(cfg.tip_spin) - p.angular_velocity) * rate)
		return
	# He reels round his own middle, a little this way and that, and never comes the right way up for long.
	var a := t * float(cfg.reel_rps) * (1.0 if cast_id % 2 else -1.0)
	var over := (Vector3.RIGHT * cos(a) + Vector3.BACK * sin(a)) * float(cfg.reel_lean) * (0.35 if drop.last else 1.0)
	var lean := trunk.global_transform.basis.y.cross((UP + over).normalized())
	Knockback._spin(trunk, (lean * 9.0 - trunk.angular_velocity.slide(UP) * 0.7).limit_length(6.0) * rate)
	if drop.last and not drop.soft:
		_one_boot_first(drop, rate)


## The last time down one leg reaches for the floor, straight, and the other is still drawn up: the floor finds that one first.
func _one_boot_first(drop: Dictionary, rate: float) -> void:
	var f: Fighter = drop.f
	if not drop.has("lead"):
		var low := {}
		for side: String in ["L", "R"]:
			var p: VoxelPart = f.by_name.get("shin" + side)
			if p != null and is_instance_valid(p) and not p.severed and not p.missing:
				low[side] = _under(p).y
		if low.is_empty():
			return
		drop["lead"] = "L" if not low.has("R") or (low.has("L") and low.L < low.R) else "R"
	var fwd := f.torso.global_transform.basis.z.slide(UP).normalized()
	for side: String in ["L", "R"]:
		for bone: String in ["thigh", "shin"]:
			var q: VoxelPart = f.by_name.get(bone + side)
			if q == null or not is_instance_valid(q) or q.severed:
				continue
			var want := Vector3.DOWN
			if side != drop.lead:
				want = (Vector3.DOWN + fwd * (0.8 if bone == "thigh" else -0.45)).normalized()
			_turn(q, want, 15.0, rate)


## Turns a limb so that its far end points along `want`.
static func _turn(q: VoxelPart, want: Vector3, fast: float, rate: float) -> void:
	var is_ := -q.global_transform.basis.y.normalized()
	var axis := is_.cross(want)
	var angle := is_.angle_to(want)
	if axis.length() < 0.001:
		axis = q.global_transform.basis.x
	var spin := axis.normalized() * minf(fast, angle * 14.0)
	Knockback._spin(q, (spin - q.angular_velocity) * rate)


## The broken edge takes what sticks out: a limb that passes a slab this close is struck by it, there.
func _brush(drop: Dictionary) -> void:
	if drop.brushed >= int(cfg.brush_max) or drop.speed < 6.0 or drop.has("edge_" + str(drop.passes)):
		return
	var f: Fighter = drop.f
	var w: Dictionary = drop.w
	var plane := float(w.at.y) + float(w.h)
	var gap: float = w.hole.r * float(w.hole.narrow) * float(cfg.brush_edge)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.part_name == "head" or p == f.torso or absf(p.global_position.y - plane) > float(drop.speed) * 0.012 + 0.05:
			continue
		var off: Vector3 = (p.global_position - (w.at as Vector3)).slide(UP)
		if off.length() + minf(p.half_ext.x, p.half_ext.z) < gap:
			continue
		drop["edge_" + str(drop.passes)] = true
		drop.brushed += 1
		var at := p.global_position + off.normalized() * minf(p.half_ext.x, p.half_ext.z)
		var h := blow(f, p, at, (-off.normalized() + UP * 0.8).normalized(), budget * float(cfg.brush_k) * float(w.k), "gravity")
		if h != null:
			h.set_meta(&"bone_safe", true)
			eats(h, 0.03)
			note("brushed", p.part_name)
			cue("impact_stone", at)
			splash(at, -off.normalized(), 8, 2.2, 0.05, Art.SLATE)
		return


# ------------------------------------------------------------------------------------------------ the floor

## The slabs are shut and he comes down on them at everything he has gained.
func _meet_the_floor(drop: Dictionary, low: Vector3) -> void:
	var f: Fighter = drop.f
	var w: Dictionary = drop.w
	falling.erase(drop)
	_clean(f)
	w.hole.leave(f)
	var speed := float(drop.speed)
	if drop.soft:
		_brake(f, float(cfg.drop_mps))
		_land(drop, float(cfg.soft_k))
		w.hole.shut(0.16, false)
		w.end = minf(w.end, age + 0.3)
		return
	var at := Vector3(low.x, float(drop.base.y), low.z)
	var k := float(w.k)
	var weight := Knockback.body_mass(f) * speed * Tuning.f("combo.payload_share") * float(cfg.fall_share) * f.plumb_response()
	var J := minf(budget * float(cfg.hit_k), weight) * k
	var share: Array = cfg.land_share
	var deep: Array = cfg.land_crush_m
	var met := _who_lands(f, drop.tip)
	# The whole of the fall at all its speed: the leg he came down on goes. (And the blow opens him where it goes, not at the sole: a shin with
	# its boot bitten off showed nobody that it was bent.)
	var first := met.filter(func(p): return String(p.part_name).begins_with("shin") or String(p.part_name).begins_with("thigh"))
	var goes: VoxelPart = first[0] if drop.passes >= int(cfg.body_passes) and speed >= float(cfg.break_mps) and not first.is_empty() else null
	if goes != null and String(goes.part_name).begins_with("shin") and BrokenLeg.may_break(f, String(goes.part_name).right(1)):
		# (That leg takes the blow nearly whole, above the break too, and the other is spared: one leg is broken, and everybody sees which.)
		var above: VoxelPart = f.by_name.get("thigh" + String(goes.part_name).right(1))
		met = [goes, above]
		# (The robe first, in scraps: torn off by the blows themselves it fell in plates that stood about him.)
		BrokenLeg.rip(f, goes)
		share = cfg.break_share
		deep = cfg.break_crush_m
	for i in mini(met.size(), share.size()):
		var p: VoxelPart = met[i]
		var there := BrokenLeg.spot(p) if p == goes and BrokenLeg.may_break(f, String(p.part_name).right(1)) else _sole(p)
		var h := blow(f, p, there, UP, J * float(share[i]), "gravity")
		if h == null:
			continue
		# (The blow opens him; what breaks is said below, once, and a leg never comes off by this alone.)
		h.can_sever = false
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		h.set_meta(&"heavy", float(cfg.land_heavy))
		eats(h, float(deep[i]) * sqrt(k * minf(spec.power, 1.0)))
	if goes != null:
		snapping.append({"f": f, "p": goes, "at": age})
		_blood(met, k, at)
	# His boots stop. The rest of him does not know it yet, and folds down over them.
	for body: RigidBody3D in Path.limbs(f):
		var up := clampf((body.global_position.y - at.y) / 1.5, 0.0, 1.0)
		var v := body.linear_velocity
		body.linear_velocity = v.slide(UP) * 0.35 + UP * lerpf(0.0, -float(cfg.fold_mps), up)
	f.prev_vy = 0.0
	pay_off(f, flat_aim(), float(cfg.land_recoil_mps) / maxf(Tuning.f("knockback.gain_hit"), 0.1), Art.print_of(), "gravity")
	f.fall(maxf(float(cfg.down_s), float(cfg.limit_s) + float(cfg.down_s) - (age - float(drop.start))))
	note("landed", speed)
	note("landed_on", String(met[0].part_name) if not met.is_empty() else "")
	folding.append({"f": f, "t": 0.0, "tip": drop.tip})
	w.hole.struck(at, clampf(speed / float(cfg.fall_cap_mps), 0.3, 1.0) * lerpf(0.7, 1.0, k))
	w["cough"] = age + float(cfg.keep_wait_s)
	_break_floor(at, speed, k)


## One leg, the one the floor found first, breaks through: the game's own broken bone (Fighter._fracture), so his walk, his kick and
## what mends it are as for any other. Not if one is broken already, and not if the other could not carry him: the fall lames him, it
## does not put him down for good. (The step after the blow, when what the landing itself did to both legs is known.)
func _snap() -> void:
	for s: Dictionary in snapping.duplicate():
		if age <= float(s.at) + 0.001:
			continue
		snapping.erase(s)
		if retired or not is_instance_valid(s.f) or not is_instance_valid(s.p) or not home.can_hit(s.f):
			continue
		var f: Fighter = s.f
		var p: VoxelPart = s.p
		var side := String(p.part_name).right(1)
		if not BrokenLeg.may_break(f, side):
			note("leg_held", side)
			continue
		if not BrokenLeg.snap(f, p, float(cfg.break_J), int(cfg.break_level), float(cfg.break_bend)):
			continue
		note("leg_broken", String(p.part_name))
		for q: Dictionary in folding:
			if q.f == f:
				q["leg"] = side
		BrokenLeg.show(f, p)


## The wound is open and wets the stone.
func _blood(met: Array, k: float, at: Vector3) -> void:
	for i in mini(2, met.size()):
		(met[i] as VoxelPart).bleed += float(cfg.land_bleed) * k * (1.0 if i == 0 else 0.4)
	splash(at + UP * 0.12, UP, 18, 2.8, 0.045, Art.BLOOD, 0.0)
	for i in 5:
		var a := cast_id * 1.7 + i * 2.39996
		home.scar.mark(at + Vector3(cos(a), 0.0, sin(a)) * 0.16 * i + UP * 0.03, 0.26 - 0.03 * i, "blood")
	if is_instance_valid(Fx.current):
		Fx.current.blood_at(at, 0.9 * k)


## For a moment after the blow his limbs give: he goes down on his knees, a little apart, and his arms fly aside, so that he
## lies as a man lies and not tied in a knot (his own shins under his chest kept him from getting up again), his face free.
func _fold(dt: float) -> void:
	for q: Dictionary in folding.duplicate():
		q.t += dt
		var f: Fighter = q.f if is_instance_valid(q.f) else null
		if f == null or not f.alive or not is_instance_valid(f.torso) or f.state != "down" or q.t > float(cfg.fold_s) or is_instance_valid(f.grabbed_by):
			folding.erase(q)
			continue
		var turn := f.torso.global_transform.basis
		var side := turn.x.slide(UP).normalized()
		var fwd := turn.z.slide(UP).normalized()
		if turn.y.y < 0.35:
			side = turn.x.normalized()
			fwd = turn.z.normalized()
		var rate := minf(1.0, dt * 22.0)
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.severed or p.freeze:
				continue
			var n := String(p.part_name)
			var s := signf((p.global_position - f.torso.global_position).dot(side) + 0.0001)
			if n.begins_with("upperArm"):
				_turn(p, (side * s + fwd * 0.25 - turn.y * 0.45).normalized(), 15.0, rate)
			elif n.begins_with("forearm"):
				_turn(p, (side * s * 0.8 + fwd * 0.55 - turn.y * 0.5).normalized(), 15.0, rate)
			elif _is_broken_leg(n, q):
				# (The broken one does not fold: it is thrown out from under him, the boot out of the robe, and lies as it broke.)
				_turn(p, (side * s + fwd * (0.45 if n.begins_with("thigh") else 0.2) - turn.y * (0.35 if n.begins_with("thigh") else 0.1)).normalized(), 16.0, rate)
			elif not q.tip and n.begins_with("thigh"):
				_turn(p, (fwd * 0.75 + side * s * 0.3 - turn.y * 0.6).normalized(), 12.0, rate)
			elif not q.tip and n.begins_with("shin"):
				_turn(p, (-fwd * 0.8 + side * s * 0.12 - turn.y * 0.6).normalized(), 12.0, rate)


static func _is_broken_leg(n: String, q: Dictionary) -> bool:
	return q.has("leg") and (n == "thigh" + String(q.leg) or n == "shin" + String(q.leg))


## Whoever comes down on his boots: the one that is lower, the other, the knees. Whoever came round: shoulder, back, hip.
## Never the head.
func _who_lands(f: Fighter, tipped: bool) -> Array:
	var out := []
	var legs := []
	for n: String in ["shinL", "shinR"]:
		var p: VoxelPart = f.by_name.get(n)
		if p != null and is_instance_valid(p) and not p.severed and not p.missing:
			legs.append(p)
	legs.sort_custom(func(a, b): return _under(a).y < _under(b).y)
	var trunk_low := _under(f.torso).y
	if legs.is_empty() or (tipped and _under(legs[0]).y > trunk_low - 0.12):
		var all := f.parts.filter(func(p): return is_instance_valid(p) and not p.severed and not p.missing and p.part_name != "head")
		all.sort_custom(func(a, b): return _under(a).y < _under(b).y)
		var arm := all.filter(func(p): return String(p.part_name).begins_with("upperArm"))
		if not arm.is_empty():
			out.append(arm[0])
		out.append(f.torso)
		for p: VoxelPart in all:
			if String(p.part_name).begins_with("thigh") and p not in out:
				out.append(p)
				break
		return out
	out.append_array(legs)
	for p: VoxelPart in legs:
		var knee: VoxelPart = f.by_name.get("thigh" + String(p.part_name).right(1))
		if knee != null and is_instance_valid(knee) and not knee.severed:
			out.append(knee)
	return out


## The place on a limb that the floor finds: the end that points down (a sole, a knee), or the side he lies on.
static func _sole(p: VoxelPart) -> Vector3:
	var b := p.global_transform.basis.orthonormalized()
	if absf(b.y.y) > 0.5:
		return p.global_position - b.y * p.half_ext.y * 0.96 * signf(b.y.y)
	return _under(p)


func _break_floor(at: Vector3, speed: float, k: float) -> void:
	cue("freefall_land", at)
	cue("freefall_land_deep", at)
	var tile: Breakable = court.block_at(at, ["floor"]) if court.has_method(&"block_at") else null
	if tile != null and not tile.broken and (tile.global_transform * tile.local_box).grow(0.2).has_point(at):
		tile.struck(at, sqrt(tile.hp_max / Breakable.DAMAGE_K) * lerpf(0.75, 1.03, clampf(speed / float(cfg.fall_cap_mps), 0.0, 1.0)) * lerpf(0.8, 1.0, k), Vector3.DOWN)
		note("broke", tile.broken)
	_dust(at, 1.0)
	var stone := Passage.Art.stones(court, at)
	home.scar.crater(at, 1.05 * lerpf(0.8, 1.0, k), stone)
	splash(at + UP * 0.05, UP, 26, 4.6, 0.09, stone, 0.0)
	splash(at + UP * 0.05, UP, 16, 2.6, 0.06, [Art.SLATE[0], Art.SLATE[3]], 0.0)


## Dust, low over the floor: the tearing creeps in it, the landing throws it out in a ring no higher than his knee.
func _dust(at: Vector3, k: float) -> void:
	if vox == null:
		return
	var c: Color = (Passage.Art.stones(court, at)[1] as Color).lightened(0.12)
	c.a = 0.55
	preload("res://scripts/destruction/dust_fx.gd").ring(at, c, 900.0 * k)


# ------------------------------------------------------------------------------------------------ what he lost

## His hat lifts off him in the wind of the second fall and goes round beside him.
func _lose_hat(drop: Dictionary) -> void:
	var w := (drop.f as Fighter).get_parent() as Wizard
	if w == null or not is_instance_valid(w.hat) or w.hat.flown:
		return
	w.hat.fly()
	var b: RigidBody3D = w.hat.body_
	if not is_instance_valid(b):
		return
	var beside := flat_aim().cross(UP) * (1.0 if cast_id % 2 else -1.0)
	b.linear_velocity = Vector3.DOWN * float(drop.speed) * 0.82 + beside * 0.9
	b.angular_velocity = Vector3(3.0, 2.0, -4.0)
	kept.append({"n": b, "hole": drop.w.hole, "f": drop.f, "at": -1.0, "mask": b.collision_mask, "hat": w.hat, "airy": w.hat.airy})
	b.collision_mask = 0
	w.hat.airy = false
	drop.w.hole.follow(b)
	note("hat")


## A strip of his hem tears off and flutters down after him.
func _lose_hem(f: Fighter) -> void:
	if ClothLayer.current == null or not ClothLayer.on():
		return
	var shin: VoxelPart = f.by_name.get("shinL" if cast_id % 2 else "shinR")
	if shin == null or shin.severed:
		return
	# (Along the top and down both sides: one strip of it comes away, the rest of the skirt stays on him.)
	var side := f.torso.global_transform.basis.x.normalized()
	side *= 1.0 if (shin.global_position - f.torso.global_position).dot(side) > 0.0 else -1.0
	var fwd := f.torso.global_transform.basis.z.normalized()
	var top := shin.global_position + UP * shin.half_ext.y * 0.5
	var out_ := (top - f.torso.global_position).slide(UP).length()
	top = Vector3(f.torso.global_position.x, top.y, f.torso.global_position.z) + side * out_ * 0.5
	var n := ClothLayer.sweep(f, top, top + side * 0.5, 0.04, "cut", 0.0, fwd * 0.26)
	for z: float in [-0.14, 0.14]:
		n += ClothLayer.sweep(f, top + side * 0.22 + fwd * z, top + side * 0.22 + fwd * z - UP * 0.7, 0.03, "cut", 0.0, side * 0.4)
	if n > 0:
		note("hem")


## The far mouth coughs once and gives back what it had kept, on his head; then it snaps shut.
func _give_back() -> void:
	for q: Dictionary in kept.duplicate():
		if not is_instance_valid(q.n) or not is_instance_valid(q.hole):
			if is_instance_valid(q.n):
				_drop_kept(q)
			kept.erase(q)
			continue
		var n: RigidBody3D = q.n
		var hole: Node3D = q.hole
		var up: Vector3 = hole.far()
		if hole.is_shut() or not (hole.shutting[0] as Dictionary).is_empty():
			# (Still between the mouths when the slabs meet: it is caught above for the end.)
			if q.at < 0.0:
				if n.global_position.y < hole.at.y + 0.9 or n.global_position.y > up.y:
					n.freeze = true
					n.global_position = Vector3(n.global_position.x, up.y + 0.34, n.global_position.z)
					n.reset_physics_interpolation()
					q.at = INF
				elif hole.is_shut():
					_drop_kept(q)
					hole.let_go(n)
					kept.erase(q)
	for w: Dictionary in wells.duplicate():
		if not w.has("cough") or age < float(w.cough):
			continue
		var some := false
		for q: Dictionary in kept.duplicate():
			if is_same(q.hole, w.hole):
				var n: RigidBody3D = q.n
				var on: Vector3 = w.hole.far()
				if is_instance_valid(q.f) and is_instance_valid(q.f.head):
					var h: Vector3 = q.f.head.global_position
					if (h - on).slide(UP).length() < w.hole.r + 0.4:
						on = Vector3(h.x, on.y, h.z)
				n.freeze = false
				n.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.35), on + UP * 0.16)
				n.reset_physics_interpolation()
				n.linear_velocity = Vector3.DOWN * 1.6
				n.angular_velocity = Vector3(0.6, 1.4, 0.3)
				w.hole.let_go(n)
				_drop_kept(q)
				if is_instance_valid(q.hat):
					q.hat.airy = false       # (spat out, not blown off: it comes down on him, it does not sail)
					_touch_him(q, true)
					spat.append({"n": n, "hat": q.hat, "f": q.f, "t": 0.0, "still": 0.0, "mask": int(q.mask), "airy": q.airy})
				kept.erase(q)
				some = true
		if some:
			cue("freefall_cough", w.hole.far())
			splash(w.hole.far() - UP * 0.05, Vector3.DOWN, 12, 1.4, 0.05, Passage.Art.stones(court, w.at))
		wells.erase(w)
		w.hole.shut(0.42 if some else 0.12, true, Passage.FAR)
		w["snap"] = true
		_snap_later(w.hole, 0.42 if some else 0.12)


## His own hat meets him again: it lands on him and lies there until he shakes it off. (A hat that merely flew off never
## touches its wearer: WizardHat._clear_wearer.)
static func _touch_him(q: Dictionary, on: bool) -> void:
	var n: RigidBody3D = q.n
	n.collision_mask = int(q.mask) | (VoxelPart.LAYER_BODY if on else 0)
	if not is_instance_valid(q.f):
		return
	for p: VoxelPart in (q.f as Fighter).parts:
		if is_instance_valid(p):
			if on:
				n.remove_collision_exception_with(p)
			else:
				n.add_collision_exception_with(p)


func _lie_on_him(dt: float) -> void:
	for q: Dictionary in spat.duplicate():
		if not is_instance_valid(q.n):
			spat.erase(q)
			continue
		var n: RigidBody3D = q.n
		var f: Fighter = q.f if is_instance_valid(q.f) else null
		q.t += dt
		if f == null or not is_instance_valid(f.head) or f.head.severed or q.t > float(cfg.hat_on_s):
			_touch_him(q, false)
			if is_instance_valid(q.hat):
				q.hat.airy = q.airy
			spat.erase(q)
			continue
		if q.has("met"):
			# (It has knocked on him. It does not stay standing on his back like a chimney: it goes over and rolls off beside him.)
			q.met += dt
			if q.met > float(cfg.hat_rolls_s) and not q.get("rolled", false):
				q["rolled"] = true
				var aside := f.torso.global_position.direction_to(n.global_position).slide(UP)
				var along := f.torso.global_transform.basis.y.slide(UP).normalized()
				aside = aside - along * aside.dot(along)
				aside = aside.normalized() if aside.length() > 0.05 else along.cross(UP)
				n.sleeping = false
				n.linear_velocity = aside * 2.4 + UP * 2.0
				n.angular_velocity = UP.cross(aside) * 9.0
			continue
		var v := n.linear_velocity
		var off := f.head.global_position - n.global_transform * (n.get_meta(&"middle", Vector3.ZERO) as Vector3)
		if v.y < -1.0 and off.y < -0.05:
			# (It comes out over the place where he lies, and he is still sinking: it goes down onto his head, not past it.)
			var left := maxf(0.05, absf(off.y) / absf(v.y))
			n.linear_velocity += ((off.slide(UP) / left).limit_length(3.0) - v.slide(UP)) * minf(1.0, dt * 14.0)
			n.angular_velocity = n.angular_velocity.lerp(n.global_transform.basis.y.cross(UP) * 8.0, minf(1.0, dt * 10.0))
		elif not told.has("hat_on_him") and v.y > -1.0 and absf(off.y) < 0.6 and off.slide(UP).length() < 0.6:
			note("hat_on_him")
			q["met"] = 0.0


func _snap_later(hole: Node3D, seconds: float) -> void:
	var up: Vector3 = hole.far()
	get_tree().create_timer(seconds, false, true).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_inside_tree() and is_instance_valid(hole):
			cue("passage_clack", up)
			hole.finish(1.3))


static func _drop_kept(q: Dictionary) -> void:
	var n: RigidBody3D = q.n
	n.freeze = false
	n.collision_mask = int(q.mask)
	if is_instance_valid(q.hat):
		q.hat.airy = q.airy


# ------------------------------------------------------------------------------------------------ out of it

func _clean(f: Fighter) -> void:
	if is_instance_valid(f):
		for key: StringName in [FIRST, EYE_Y]:
			if f.has_meta(key):
				f.remove_meta(key)


## He is out of the line of the fall (a dash, a grip, a closed mouth, death): the rest of him is through in a moment, and
## what is left of the way down he comes down gently.
func _let_out(drop: Dictionary, gently: bool) -> void:
	falling.erase(drop)
	var hole: Node3D = drop.w.hole
	if not is_instance_valid(drop.f):
		return
	var f: Fighter = drop.f
	_clean(f)
	if is_instance_valid(hole) and is_inside_tree():
		hole.hurry(f, 0.1)
	if f.alive and is_instance_valid(f.torso):
		_brake(f, float(cfg.drop_mps))
		f.prev_vy = 0.0
		if gently:
			settling.append({"f": f, "t": 0.0})
			if f.state == "down":
				f.down_timer = minf(f.down_timer, 0.35)


func _settle(dt: float) -> void:
	for s: Dictionary in settling.duplicate():
		s.t += dt
		if not is_instance_valid(s.f) or not s.f.alive or s.t > 1.6 or (s.t > 0.12 and s.f.on_ground) or is_instance_valid(s.f.grabbed_by):
			settling.erase(s)
			continue
		_brake(s.f, float(cfg.cap_mps) * float(cfg.soft_k))
		s.f.prev_vy = maxf(s.f.prev_vy, -float(cfg.cap_mps) * float(cfg.soft_k))


func _shut_empty(w: Dictionary) -> void:
	if falling.any(func(d): return is_same(d.w, w)):
		return
	w.shut = true
	wells.erase(w)
	w.hole.shut(0.11, true)
	w.hole.finish(0.9)
	cue("passage_clack", w.at)


func _brake(f: Fighter, speed: float) -> void:
	var change := maxf(0.0, -speed - f.torso.linear_velocity.y)
	if change > 0.0:
		for body: RigidBody3D in Path.limbs(f):
			body.linear_velocity += UP * change


## A landing without the fall: a man on his guard or with no room over him, a beast, a body that a lift has caught.
func _land(drop: Dictionary, scale_: float) -> void:
	var f: Fighter = drop.f
	var p := leg(f)
	if p == null:
		return
	var at := skin_at(f, drop.w.at) if f is Creature else p.global_position
	if f is Creature:
		p = brushes(f, at, 1.0)
	if not is_instance_valid(p):
		return
	var k := float(drop.w.k) * scale_
	var weight := Knockback.body_mass(f) * float(drop.speed) * Tuning.f("combo.payload_share") * float(cfg.fall_share) * f.plumb_response()
	var J := minf(budget * float(cfg.hit_k), weight) if drop.passes > 0 else budget * float(cfg.hit_k)
	var h := blow(f, p, at, Vector3.DOWN, J * k, "gravity")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.crush_m) * sqrt(k * minf(spec.power, 1.0)))
	var dv := float(cfg.recoil_mps) * sqrt(k) / maxf(Tuning.f("knockback.gain_hit"), 0.1)
	pay_off(f, flat_aim(), dv, Art.print_of(), "gravity")
	if drop.passes > 0 and not drop.soft:
		if f is Creature:
			f.stagger = maxf(f.stagger, float(cfg.down_s) * float(home.room.dazes(f)))
		elif f.state == "stand" and not Knockback.guarded(f):
			f.fall(float(cfg.down_s))
	note("landed", drop.speed)
	cue("impact_floor", at)
	home.scar.mark(drop.base, 0.82, "soil")
	splash(at, UP, 20, 3.1, 0.081, Art.SLATE)


# ------------------------------------------------------------------------------------------------ beasts

## A beast's body is its own: it is put up whole, as before, and at most twice.
func _pass_a_beast(drop: Dictionary) -> void:
	var f: Fighter = drop.f
	drop.passes += 1
	var up := float(drop.y) + float(drop.w.h) - f.torso.global_position.y
	Passage.carry(f, UP * up, UP * (-float(drop.speed) - f.torso.linear_velocity.y))
	drop.w.end = maxf(drop.w.end, age + float(cfg.open_s))
	note("passes", drop.passes)
	note("exit_speed", drop.speed)
	cue("freefall_drop" if drop.passes == 1 else "stone_whistle", f.torso.global_position)
	splash(drop.w.at + UP * float(drop.w.h), Vector3.DOWN, 19, 3.1, 0.064, Art.SLATE)


func _descent_of_a_beast(drop: Dictionary, dt: float) -> void:
	var f: Fighter = drop.f
	if not is_instance_valid(f) or not home.can_hit(f) or not f.alive:
		_let_out(drop, false)
		return
	var w: Dictionary = drop.w
	var dy := f.torso.global_position.y - float(drop.y)
	(f as Creature).reactor().reel_t = maxf((f as Creature).reactor().reel_t, 2.0 * dt)
	var cap := float(cfg.cap_mps) * (float(cfg.soft_k) if drop.soft else 1.0)
	var down := -f.torso.linear_velocity.y
	if down > cap:
		_brake(f, cap)
	drop.speed = minf(cap, maxf(drop.speed, down))
	if dy > float(cfg.return_m) and age < float(drop.start) + float(cfg.limit_s):
		return
	var base := ground(f.torso.global_position, float(w.h) + 1.6)
	if drop.passes < _limit(f) and not drop.soft and flat_gap(f, w.at) <= float(w.r) and dy <= float(cfg.return_m) \
			and base.is_finite() and absf(base.y - drop.base.y) < 0.2 and Path.clear(self, f, base, base, float(w.h)):
		_pass_a_beast(drop)
		return
	_let_out(drop, false)
	if dy < 0.56 and base.is_finite():
		_land(drop, float(cfg.soft_k) if drop.soft else 1.0)


## A spell crossing the wall turns down. A falling shot enters only at
## floor height. Each original piece carries the same pass count across casts.
func _sweep(dt: float) -> void:
	for p: SolidPieces.Piece in court.solid.live():
		if not p.in_flight() or p.ward_hit or p.has_meta(&"space_crossed") or int(p.get_meta(COUNT, 0)) >= int(cfg.pass_limit):
			continue
		for w: Dictionary in wells:
			if not w.open or w.shut:
				continue
			var next := p.pos + p.vel * dt
			var gap := (next - (w.at as Vector3)).slide(UP).length()
			if gap > float(w.r):
				continue
			var y := next.y - float(w.at.y)
			var wall_cross := spec.form == "wall" and y >= 0.0 and y <= float(cfg.cross_m) and absf(p.vel.normalized().dot(flat_aim())) > 0.35
			if not wall_cross and (p.vel.y >= 0.0 or y > p.radius + 0.09 or p.pos.y < w.at.y):
				continue
			var top: Vector3 = w.at + UP * float(w.h)
			if not sees(p.pos, next + UP * (p.radius + 0.12)) or not sees(w.at + UP * 0.12, top):
				continue
			if p.school == "arcane":
				_close(w)
				return
			var n := int(p.get_meta(COUNT, 0)) + 1
			p.set_meta(COUNT, n)
			if n >= int(cfg.pass_limit):
				p.set_meta(&"space_crossed", true)
			p.pos = top
			p.prev = top
			p.vel = Vector3.DOWN * p.vel.length()
			p.g = maxf(p.g, 9.8)
			note("piece_passes", n)
			break


func _rubble(w: Dictionary) -> void:
	w.rock += 1
	w.next = age + float(cfg.rock_s)
	var at: Vector3 = w.at + UP * 0.31
	var rock := throw_body("earth", budget * 0.12, _stone, Art.chunk, at, Vector3.DOWN, float(cfg.throw_mps))
	if rock != null:
		rock.hits = 1
		rock.g = 9.8
		rock.can_sever = false
		note("debris", w.rock)
	cue("chunk_rise", at)


func _stone(p: SolidPieces.Piece, hit: Dictionary) -> void:
	p.state = SolidPieces.GONE
	if not p.ward_hit and hit.get("body", false) and not retired:
		var f: Fighter = hit.fighter
		if home.can_hit(f) and not _tried.has(f.get_instance_id()) and f != source:
			var h := blow(f, hit.part, hit.at, hit.dir, budget * 0.12, "earth")
			eats(h, 0.021)
	splash(hit.at, UP, 7, 1.6, 0.063, Art.SLATE)


func _close(w: Dictionary) -> void:
	for drop: Dictionary in falling.duplicate():
		if is_same(drop.w, w):
			_let_out(drop, true)
	wells.erase(w)
	w.hole.shut(0.08, true)
	w.hole.finish(0.9)
	note("closed", w.at)
	cue("passage_clack", w.at)
	splash(w.at, UP, 22, 3.8, 0.073, Art.SLATE)


func _touches(w: Dictionary, at: Vector3, r: float) -> bool:
	var off: Vector3 = at - w.at
	return off.slide(UP).length() <= float(w.r) + r and minf(absf(off.y), absf(off.y - float(w.h))) <= r


func arcane(at: Vector3, r: float) -> void:
	if not trap.is_empty() and at.distance_to(trap.at) < float(trap.r) + r:
		trap.clear()
		note("closed", at)
	for w: Dictionary in wells.duplicate():
		if _touches(w, at, r):
			_close(w)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "levitation":
		return
	for w: Dictionary in wells:
		if _touches(w, at, r):
			w.soft = true
			w.hole.tint = Art.LIFT
			note("softened", at)
	for drop: Dictionary in falling:
		if drop.w.soft or brushes(drop.f, at, r) != null:
			if not drop.soft and not drop.f is Creature:
				drop.soft = true
				drop.w.hole.tint = Art.LIFT
				_last_time(drop)
			drop.soft = true
			note("softened", at)


func hazard(at: Vector3) -> Vector3:
	for w: Dictionary in wells:
		if near_flat(w.at, at, w.r):
			return w.at
	return Vector3.INF


func retire() -> void:
	super()
	for drop: Dictionary in falling.duplicate():
		_let_out(drop, true)
	for q: Dictionary in kept:
		if is_instance_valid(q.n):
			_drop_kept(q)
	kept.clear()
	_drop_spat()
	wells.clear()
	for p: Variant in holes:
		if is_instance_valid(p):
			p.shut(0.1, true)
			p.finish(0.6)
	trap.clear()
	coat = 0.0
	held = -1.0
	_answer = -1
	jet.clear()
	for p: SolidPieces.Piece in thrown:
		p.state = SolidPieces.GONE


func _exit_tree() -> void:
	for drop: Dictionary in falling.duplicate():
		_let_out(drop, false)
	for q: Dictionary in kept:
		if is_instance_valid(q.n):
			_drop_kept(q)
	kept.clear()
	_drop_spat()
	super()


func _drop_spat() -> void:
	for q: Dictionary in spat:
		if is_instance_valid(q.n):
			_touch_him(q, false)
			if is_instance_valid(q.hat):
				q.hat.airy = q.airy
	spat.clear()


func paint(out: Array) -> void:
	Art.paint(self, out)


## The mouths light the floor and whoever falls between them: those that hold somebody first.
func glows() -> Array:
	var out := []
	var order := holes.filter(func(p): return is_instance_valid(p))
	order.sort_custom(func(a, b): return a.inside.size() > b.inside.size())
	for p: Node3D in order:
		out.append_array(p.lamps())
	return out
