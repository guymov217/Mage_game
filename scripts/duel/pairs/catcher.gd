extends "res://scripts/duel/pairs/pair_forms.gd"
## The floating mitt spends its one grasp on a projectile or a limb.
## The shoulder sentry alone can open again. Nothing here tracks a
## target after the moment the original projectile leaves the hand.
const Sweep := preload("res://scripts/duel/pairs/catcher_sweep.gd")
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Art := preload("res://scripts/duel/pairs/catcher_art.gd")
const Fingers := preload("res://scripts/duel/pairs/searing_lips.gd")
var net := Sweep.new()
var mitts := []
var hooks := []
var dropped := []
var ray := {}
var _held_fire := false


func start() -> void:
	net.bind(self)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Hand.MAIN, Hand.DEEP], "sparks": [Art.SILK, Hand.RIM], "light": Art.SILK, "n": 13}


func busy() -> bool:
	return not mitts.is_empty() or not hooks.is_empty() or not dropped.is_empty()


func _make(at: Vector3, mode := "park", goal := Vector3.INF) -> void:
	if not at.is_finite():
		return
	var seconds := Tuning.f("levitation.hang_s")
	if mode == "sail":
		seconds += float(cfg.range_m) / float(cfg.drift_mps)
	elif mode == "follow":
		seconds = float(cfg.sentry_s)
	elif mode == "coat":
		seconds = minf(seconds, coat)
	mitts.append({"at": at, "mode": mode, "goal": goal, "end": age + seconds, "ready": age, "check": age,
		"closed": false, "seed": mitts.size(), "birth": age, "point": at})
	lasting = true


func bolt() -> void:
	_make(ev.tip, "sail", ev.tip + ev.aim_dir * float(cfg.range_m))
	cue("hand_out", ev.tip)


func burst() -> void:
	var dir := flat_aim()
	var centre := feet_point() + dir * float(cfg.burst_m) + UP * float(cfg.high_m)
	for i in range(-1, 2):
		_make(ev.tip, "spread", centre + dir.cross(UP) * i * float(cfg.spread_m))
	cue("hand_out", ev.tip)


func beam() -> void:
	super()
	_make(ev.tip, "beam")
	cue("hand_open", ev.tip)


func nova() -> void:
	for foot: Vector3 in ring(int(cfg.nova_n), float(cfg.nova_m)):
		var d := (foot - source.torso.global_position).slide(UP).normalized()
		_make(source.torso.global_position + d * 0.45, "spread", foot + UP * float(cfg.high_m))
	cue("hand_open", source.torso.global_position)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		var at := foot + UP * float(cfg.high_m)
		if sees(foot + UP * 0.13, at):
			_make(at)
	if not mitts.is_empty():
		cue("hand_open", mitts[mitts.size() >> 1].at)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		_make(foot + UP * float(cfg.high_m), "follow")
		cue("hand_open", foot)


func imbue() -> void:
	set_coat(_answered)
	_make(_palm(), "coat")
	cue("hand_open", source.torso.global_position)


func _palm() -> Vector3:
	var arm := casting_arm()
	var at := arm.global_position if is_instance_valid(arm) else source.torso.global_position
	return at + flat_aim() * 0.33


func _answered(_h: HitEvent, limb: VoxelPart) -> void:
	# A spell that passes the physical filter cannot be returned.
	if coat > 0.0 and is_instance_valid(limb):
		note("shed")
		splash(limb.global_position, UP, 6, 1.4, 0.04, [Hand.MAIN, Art.SILK], 0.72)


func open(m: Dictionary) -> bool:
	return not retired and not m.closed and age >= float(m.ready) and age < float(m.end)


func close_hand(m: Dictionary, at: Vector3) -> void:
	m.closed = true
	m.point = at
	m.due = age + float(cfg.pause_s)
	cue("hand_close", at)
	note("caught", int(told.get("caught", 0)) + 1)


func _spend(m: Dictionary) -> void:
	if m.mode == "follow" and age + float(cfg.cooldown_s) < float(m.end):
		m.closed = false
		m.ready = age + float(cfg.cooldown_s)
		m.check = m.ready
		note("rearming")
	else:
		_remove(m, false)


func _nearest(at: Vector3, except: Fighter = null) -> Vector3:
	var best := float(cfg.reach_m)
	var target := Vector3.INF
	for f: Fighter in others():
		if f == except or DuelDodge.passing(f) or (not f is Creature and friend(f)):
			continue
		var skin := skin_at(f, at)
		var gap := skin.distance_to(at)
		if gap > 0.12 and gap < best and sees(at, skin):
			best = gap
			target = skin
	return target


func _release(m: Dictionary, aim: bool) -> void:
	var target := _nearest(m.point, m.get("beast") as Fighter) if aim and home.live() and is_instance_valid(source) and source.alive else Vector3.INF
	if m.has("piece"):
		net.release(m, target)
	if m.has("rigid"):
		net.free_rigid(m, target)
	if m.has("beast"):
		var f := m.beast as Creature
		if is_instance_valid(f) and f.alive and aim:
			var d := f.pos().direction_to(target) if target.is_finite() else flat_aim()
			f.kick(d * f.total_mass() * float(cfg.beast_mps) * float(home.room.yields(f)))
			note("sent_beast", f.pos())
		m.erase("beast")
	m.closed = false


func _remove(m: Dictionary, drop: bool) -> void:
	if m.closed:
		_release(m, false)
	if m.mode == "beam":
		ray.clear()
		held = -1.0
	elif m.mode == "coat":
		coat = 0.0
	if drop:
		dropped.append({"at": m.at, "vel": 0.0, "end": age + float(cfg.floor_s) + 0.45})
	mitts.erase(m)


func _hold_still(m: Dictionary) -> void:
	if age >= float(m.due):
		_release(m, true)
		_spend(m)
		return
	if m.has("rigid") and is_instance_valid(m.rigid):
		m.rigid.linear_velocity = Vector3.ZERO
	if m.has("beast") and is_instance_valid(m.beast):
		var f: Creature = m.beast
		if f.alive and is_instance_valid(f.torso):
			f.kick(-f.torso.linear_velocity * f.total_mass())


func return_hit(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if not hit.body or retired:
		return
	var f: Fighter = hit.fighter
	if not home.can_hit(f) or f == source or (not f is Creature and friend(f)):
		return
	var j := minf(p.mass_kg * float(hit.speed), budget * float(cfg.return_k))
	var h := blow(f, hit.part, hit.at, hit.dir, j, "telekinesis")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.chip_m) * sqrt(j / maxf(0.1, budget)))
	note("returned_hit", p.id)
	cue("impact_stone", hit.at)


func _grab(f: Fighter, part: VoxelPart, at: Vector3, incoming: Vector3) -> void:
	if not home.can_hit(f) or not is_instance_valid(part) or part.missing or part.severed or DuelDodge.passing(f):
		return
	if incoming.is_zero_approx():
		incoming = flat_aim()
	if warded(f, incoming, at, "levitation"):
		return
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.body_k))
	var h := blow(f, part, at, incoming, j, "levitation")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.chip_m))
	var pull := f.torso.global_position.direction_to(source.torso.global_position).slide(UP).normalized()
	if pull.is_zero_approx():
		pull = -flat_aim()
	var seconds := float(cfg.hold_s) * float(home.room.dazes(f))
	var grip := hold(f, part.global_position, seconds, {"limbs": [part], "slow": 0.51, "turns": 1.4,
		"colors": [Hand.DEEP, Hand.MAIN, Art.SILK]})
	if grip != null:
		hooks.append({"p": part, "f": f, "g": grip, "d": pull})
		note("hook", part.part_name)
	pay_off(f, pull if grip != null else -pull, float(cfg.recoil_mps), {"kind": "plaster", "colors": [Hand.MAIN, Art.SILK],
		"fill": 0.04, "size": 0.038, "climb_s": 0.08, "burn_s": 0.16, "linger_s": 0.26, "top": 0.53, "emit": 1.23}, "levitation")
	note("touch", part.part_name)
	cue("hand_close", at)


func _hook_step(dt: float) -> void:
	for h: Dictionary in hooks.duplicate():
		var grip := h.g as Grip
		if not is_instance_valid(grip) or grip.done or not is_instance_valid(h.p) or h.p.severed or h.p.missing or not home.can_hit(h.f):
			hooks.erase(h)
			continue
		var p: VoxelPart = h.p
		var d: Vector3 = h.d
		if not sees(p.global_position, p.global_position + d * 0.28):
			grip.release("stone")
			continue
		if not p.freeze:
			var speed := maxf(0.0, float(cfg.pull_mps) - p.linear_velocity.dot(d))
			p.apply_central_impulse(d * p.mass * minf(speed, float(cfg.grip_mps2) * dt) * float(home.room.yields(h.f)))


func _touch(m: Dictionary, incoming: Vector3) -> void:
	for f: Fighter in others():
		if not open(m) or struck.has(f.get_instance_id()) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
			continue
		var r := float(cfg.radius_m)
		if m.mode == "follow" and age < 0.1:
			# The hand rises at the mark before returning to its owner.
			r = 2.16
		if f is Creature and f.in_air() and f.torso.linear_velocity.length() >= float(cfg.leap_mps):
			var limb := brushes(f, m.at, Tuning.f("combo.catcher.reach_m"))
			if limb != null and sees(m.at, limb.global_position) and home.room.yields(f) > 0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f, float(cfg.pause_s) * float(home.room.dazes(f))):
				m.beast = f
				close_hand(m, limb.global_position)
				note("caught_beast")
				return
		var p := brushes(f, m.at, r)
		if p == null or not sees(m.at, p.global_position):
			continue
		if not f is Creature and spec.form != "rune":
			var arm := Fingers.hand(f, m.at)
			if arm != null and arm.global_position.distance_to(m.at) <= r + 0.23 and sees(m.at, arm.global_position):
				p = arm
		var at := p.to_global(p.to_local(m.at).clamp(-p.half_ext, p.half_ext))
		_grab(f, p, at, incoming)
		_spend(m)
		return


func _open_palm() -> bool:
	var hand: Caster = home.room.hand(ev.slot)
	if hand == null or not is_instance_valid(hand.input):
		return false
	var down := hand.input.fire_held and hand.input.fire_hand == ev.hand
	if down and age >= float(cfg.park_s):
		_held_fire = true
	return _held_fire and not down


func _move(m: Dictionary, dt: float) -> void:
	var a: Vector3 = m.at
	var b := a
	var stop := false
	match m.mode:
		"coat":
			if coat <= 0.0 or not is_instance_valid(source):
				_remove(m, false)
				return
			b = _palm()
		"follow":
			if not is_instance_valid(source) or not source.alive:
				_remove(m, false)
				return
			if age >= 0.19:
				var dest := source.torso.global_position + UP * 0.43 + flat_aim() * 0.46
				b = a.move_toward(dest, dt * float(cfg.follow_mps))
		"sail", "spread":
			b = a.move_toward(m.goal, dt * float(cfg.drift_mps))
			stop = b.is_equal_approx(m.goal) or (m.mode == "sail" and _open_palm())
		"beam":
			if ray.is_empty():
				stop = true
			else:
				b = a.move_toward(ray.to, dt * float(cfg.beam_mps))
	var d := a.direction_to(b)
	if not d.is_zero_approx():
		var q := PhysicsRayQueryParameters3D.create(a, b + d * 0.15, MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			b = a + d * maxf(0.0, a.distance_to(hit.position) - 0.15)
			stop = true
	m.at = b
	if stop:
		m.mode = "park"
		m.end = age + Tuning.f("levitation.hang_s")
		note("parked", b)
	if open(m) and (not a.is_equal_approx(b) or age >= float(m.check)):
		if age >= float(m.check):
			m.check = age + float(cfg.check_s)
			if net.rigid(m):
				return
		_touch(m, d if not d.is_zero_approx() else flat_aim())


func work(dt: float) -> void:
	if retired:
		_clear()
		return
	ray = stream(dt)
	var f := sprung(true)
	if f != null:
		var p := leg(f)
		if p != null and sees(trap.at + UP * 0.12, p.global_position):
			_grab(f, p, p.global_position, UP)
			trap.clear()
	_hook_step(dt)
	for m: Dictionary in mitts.duplicate():
		if m.closed:
			_hold_still(m)
		elif age >= float(m.end):
			_remove(m, false)
		else:
			_move(m, dt)
	for s: Dictionary in dropped.duplicate():
		s.vel += 9.8 * dt
		var next: Vector3 = s.at - UP * float(s.vel) * dt
		if age >= float(s.end) or not sees(s.at, next):
			dropped.erase(s)
		else:
			s.at = next


func _pry(at: Vector3, r: float, gravity: bool) -> void:
	var n := mitts.size() + hooks.size() + trap.size()
	for m: Dictionary in mitts.duplicate():
		if at.distance_to(m.at) <= r + float(cfg.radius_m) or (m.closed and at.distance_to(m.point) <= r):
			_remove(m, gravity)
	for h: Dictionary in hooks.duplicate():
		if is_instance_valid(h.p) and h.p.global_position.distance_to(at) <= r + 0.22:
			if is_instance_valid(h.g):
				h.g.release("opened")
			hooks.erase(h)
	if not trap.is_empty() and near_flat(trap.at, at, r + float(trap.r)):
		trap.clear()
	if mitts.size() + hooks.size() + trap.size() != n:
		cue("hand_open", at)
		note("fell" if gravity else "opened", at)


func arcane(at: Vector3, r: float) -> void: _pry(at, r, false)


func felt(school: String, at: Vector3, r: float, _energy: float, _away: Vector3) -> void:
	if school == "gravity":
		_pry(at, r, true)


func _clear() -> void:
	for m: Dictionary in mitts.duplicate():
		_remove(m, false)
	for h: Dictionary in hooks:
		if is_instance_valid(h.g):
			h.g.release("retired")
	hooks.clear()
	dropped.clear()
	trap.clear()
	held = -1.0
	coat = 0.0


func retire() -> void:
	super()
	_clear()


func _exit_tree() -> void:
	_clear()
	super()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for m: Dictionary in mitts:
		if open(m) and near_flat(m.at, at, float(cfg.radius_m)):
			return m.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
