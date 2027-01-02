extends Node
## LIFT AND THROW THE FURNITURE (docs/plans/telekinesis_objects.md, stage 1). Social rooms only, behind party.fun "heave".
## A plain Telekinesis Bolt that meets a standing piece of the rooms' furniture takes hold of it instead of striking it: it rises
## and hangs (party.heave), the longer the heavier; lock_s before it goes, the host reads where its thrower looks, ONCE, and it is
## drawn back a hand's breadth; then it flies the plain arc of a thrown thing and comes apart at the first thing it meets.
##   answers   stay out of its way (where it goes is decided when it is drawn back); a wall or a Ward before you (it breaks on the
##             pane, at the price of a strong Bolt); shoot it: held or flying it has hp_held left; or make the thrower lose
##             his feet, raise his Ward or cast something else before the throw: it drops where it hangs.
##   who is hit falls as from any knockdown, one man a thing, and is hurt where it met him, wood's own wound (CrashWounds):
##             voxels, torn robe, slivers; it takes no part off and never kills. The thrower is no exception.
##   refused   shown by a ring that does not close, and the Bolt is an ordinary blow: too heavy for this drawing, he stands on
##             it, it burns, the room has in_air of them already, he has one, or the fight is younger than opening_s.
## The host moves it, asks the world with its own solids each step and breaks it by an ordinary blow (Breakable.struck), which the
## wire carries as ever. Taking a whole thing off its place, what it touches, whom it strikes and how it breaks are WholeMover's,
## which the spells share (docs/tech/whole_mover.md); here are the grip, the aim and the way it flies. A guest is told of the grip, the throw, the drop and the place of the break (`told`, DuelWorld) and draws
## the same arc from the same numbers. No RNG.
const Rules := preload("res://scripts/duel/party_rules.gd")
const Furnish := preload("res://scripts/ordan/maps/party_furnish.gd")
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
const View := preload("res://scripts/duel/party_heave_fx.gd")
const GROUP := &"party_furniture"
const PHASES := ["lift", "throw", "drop", "burst", "refuse"]
enum {RISE, LOCK, FLY, DROP}

## What happened, for the wire: the thing, one of PHASES, the holder's seat, a place, a turn, a speed (see `_say`).
signal told(b: Breakable, phase: String, slot: int, at: Vector3, yaw: float, v: Vector3)


class Thing extends Whole.Held:
	var phase := RISE
	var foot := Vector3.ZERO   # where it stood
	var yaw := 0.0
	var rise := 0.9
	var hold := 0.7
	var push := 0.0            # the Bolt's own momentum
	var c1 := Vector3.ZERO     # where the phase takes its middle (c0, q0: whence)
	var yaw1 := 0.0
	var ring: View.Ring


var duel: DuelMatch
var held := {}     # the prop's instance id -> Thing
var log: Array = []
var view: View
var _casts := {}   # casts whose Bolt is spent on a grip: its other copies pass it by
var mover: Whole
var _eyes: Array = []


static func enabled(m: DuelMatch) -> bool:
	return m.opts.get("party", false) and not m.opts.get("ranked", false) and not m.opts.get("cup", false) \
		and not m.opts.get("teams", false) and not m.opts.get("coop", false) and not m.opts.get("public", false) and Rules.gag("heave")


static func attach(m: DuelMatch) -> Node:
	if not enabled(m) or m.court.has_node(^"PartyHeave"):
		return m.court.get_node_or_null(^"PartyHeave")
	var h := new()
	h.name = "PartyHeave"
	h.duel = m
	h.mover = Whole.of(m.court)
	m.court.add_child(h)
	if not m.headless():
		h.view = View.new()
		h.add_child(h.view)
	if Rules._authority(m):
		m.court.solid.prop_grip = h.grip
		for slot in m.casters.size():
			m.casters[slot].cast.connect(h._cast.bind(slot))
	return h


static func cfg() -> Dictionary:
	return Tuning.value("party.heave")


static func speed(push: float, kg: float) -> float:
	return minf(float(cfg().v_max), sqrt(2.0 * float(cfg().J_per_Ns) * push / maxf(kg, 1.0)))


static func hold_s(kg: float) -> float:
	var h: Array = cfg().hang_s
	return clampf(float(h[0]) + float(h[1]) * kg, float(h[2]), float(h[3]))


func _live() -> bool:
	return is_instance_valid(duel) and duel.court == get_parent() and Rules._authority(duel)


func _fighting() -> bool:
	return _live() and not duel.decided and duel.phase in ["fight", "final_test"] and not duel.court.rules.over


# ------------------------------------------------------------------------------------------------ the grip

## SolidPieces asks here before a Bolt strikes a prop. True: it took hold (or is a copy of the Bolt that did), no blow.
func grip(p: SolidPieces.Piece, b: Breakable, _at: Vector3) -> bool:
	if p.school != "telekinesis" or p.form != "bolt" or not b.is_in_group(GROUP) or b.broken or not _fighting():
		return false
	if p.hits > 0 or p.ward_hit or p.has_meta(&"mix") or p.has_meta(&"unique_pair") or p.has_meta(&"school_trial") or not p.caster is Fighter:
		return false
	if _casts.has(p.cast):
		return true
	var slot := int((p.caster as Fighter).slot)
	if held.has(b.get_instance_id()) or duel.wizard(slot) == null or duel.wizard(slot).f != p.caster or not p.caster.alive:
		return false
	var s := Thing.new()
	s.b = b
	s.slot = slot
	s.push = p.p0
	_measure(s)
	s.rise = mover.room_above(s, float(cfg().rise_m))
	var why := _refusal(s)
	if why != "":
		log.append({"refused": why, "kg": s.kg, "push": s.push, "model": b.model})
		_say(s, "refuse", b.global_position, 0.0, Vector3.ZERO)
		_refused(b, slot)
		return false
	_casts[p.cast] = true
	s.row = {"model": b.model, "kg": s.kg, "push": s.push, "slot": slot, "mps": speed(s.push, s.kg), "hold": s.hold, "from": s.foot, "met": "", "s": 0.0}
	log.append(s.row)
	_take(s)
	_say(s, "lift", s.foot, s.yaw, Vector3.UP * s.rise)
	return true


func _measure(s: Thing) -> void:
	mover.measure(s)
	s.hold = hold_s(s.kg)
	s.foot = s.b.global_position
	s.yaw = s.b.global_rotation.y


func _refusal(s: Thing) -> String:
	var flying := 0
	for o: Thing in held.values():
		if o.slot == s.slot:
			return "one each"
		flying += 1
	if flying >= int(cfg().in_air):
		return "room"
	if duel.clock < float(cfg().opening_s):
		return "opening"
	if duel.court.matter.surface.fires.has(s.b.pid):
		return "burning"
	if mover.riders(s.b).has(duel.wizard(s.slot).f):
		return "on it"
	if speed(s.push, s.kg) < float(cfg().v_min):
		return "heavy"
	if s.rise < 0.3:
		return "low"
	return mover.why_not(s.b, self)   # (another spell has it)


## It is held: on the host and on every guest.
func _take(s: Thing) -> void:
	held[s.b.get_instance_id()] = s
	if _live():
		var row := s.row
		mover.take(s.b, self, s.slot, {"as": s, "hp": float(cfg().hp_held), "mute": true})
		s.row = row   # (its own, which the log holds)
	else:
		s.mute = true
		mover.adopt(s)
	if view != null:
		s.ring = view.ring(s.b, duel.wizard(s.slot))
	Sfx.play("tick", s.foot + Vector3.UP * s.tall, 0.8)
	Sfx.play("scrape", s.foot, 0.55)
	Sfx.play("hum", s.foot + Vector3.UP, 0.4)


func _refused(b: Breakable, slot: int) -> void:
	if view != null:
		view.ring(b, duel.wizard(slot), true)
	Sfx.play("tick", b.global_position + Vector3.UP, 0.6)
	Sfx.play("buzz", b.global_position + Vector3.UP, 0.25)


## Another spell of his, before the throw: the hand opens. (His own grip's Bolt was cast before it took hold.)
func _cast(_ev: CastEvent, slot: int) -> void:
	for s: Thing in held.values():
		if s.slot == slot and s.phase == RISE:
			_drop(s, "cast")


# ------------------------------------------------------------------------------------------------ its way

func _physics_process(dt: float) -> void:
	if not is_instance_valid(duel) or duel.court != get_parent():
		return
	for s: Thing in held.values():
		if not is_instance_valid(s.b) or s.b.broken or not s.b.is_inside_tree():
			_let_go(s)
			continue
		if not mover.held.has(s.b.get_instance_id()):   # (WholeMover counts its time while it has it)
			s.t += dt
			s.age += dt
		if _live():
			_host(s)
		else:
			_follow(s)
	_look()


func _host(s: Thing) -> void:
	match s.phase:
		RISE:
			if _hand_open(s):
				_drop(s, "hand")
			elif s.t >= s.hold - float(cfg().lock_s):
				_lock(s)
		LOCK:
			if s.t >= float(cfg().lock_s):
				_fly(s)
		FLY:
			_sweep(s)
			return
		DROP:
			if not _sweep(s) and s.t >= _fall_s(s):
				_land(s)
			return
	s.b.global_transform = _pose(s)


func _follow(s: Thing) -> void:
	if s.phase == LOCK and s.t >= float(cfg().lock_s):
		_fly(s)
	elif s.phase == DROP and s.t >= _fall_s(s):
		_settle(s)
		return
	elif s.phase == FLY and s.t > float(cfg().life_s):
		return   # (the host will say where)
	s.b.global_transform = _pose(s)


## Where it is at its moment: the same numbers on every peer.
func _pose(s: Thing) -> Transform3D:
	var c := cfg()
	var mid := Vector3.UP * s.tall * 0.5
	var at: Vector3
	var q: Basis
	match s.phase:
		RISE:
			var u := smoothstep(0.0, 1.0, s.t / float(c.rise_s))
			var sway: Array = c.sway
			at = s.foot + mid + Vector3.UP * (s.rise * u + 0.02 * u * sin(3.0 * s.t))
			q = Basis(Vector3.UP, s.yaw) * Basis(Vector3.BACK, float(sway[0]) * u * sin(float(sway[1]) * s.t)) * Basis(Vector3.RIGHT, float(sway[0]) * 0.6 * u * sin(float(sway[1]) * 0.7 * s.t + 1.0))
		LOCK:
			var u := smoothstep(0.0, 1.0, s.t / float(c.lock_s))
			at = s.c0.lerp(s.c1, u)
			q = Basis(s.q0.slerp(_lean(s, 0.0).get_rotation_quaternion(), u))
		FLY:
			at = s.c1 + s.v * s.t + Vector3.DOWN * 4.9 * s.t * s.t
			q = _lean(s, s.t)
		_:
			at = s.c0 + Vector3.DOWN * 4.9 * s.t * s.t
			q = Basis(s.q0.slerp(Quaternion(Vector3.UP, s.yaw1), clampf(s.t / _fall_s(s), 0.0, 1.0)))
	return Transform3D(q, at - q * mid)


## It goes over slowly, top first, along its way: the heavier the slower.
func _lean(s: Thing, t: float) -> Basis:
	var c := cfg()
	var side := Vector3.UP.cross(s.v.slide(Vector3.UP)).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var turn: Array = c.tumble_deg_s
	var w := deg_to_rad(lerpf(float(turn[0]), float(turn[1]), clampf((s.kg - 35.0) / 50.0, 0.0, 1.0)))
	return Basis(side, -float(c.lean) + w * t) * Basis(Vector3.UP, s.yaw1)


func _fall_s(s: Thing) -> float:
	return sqrt(maxf(0.0, s.c0.y - s.c1.y) / 4.9)


func _begin(s: Thing, phase: int) -> void:
	var x := s.b.global_transform
	s.c0 = x * (Vector3.UP * s.tall * 0.5)
	s.q0 = x.basis.orthonormalized().get_rotation_quaternion()
	s.phase = phase
	s.t = 0.0


func _hand_open(s: Thing) -> bool:
	var w := duel.wizard(s.slot)
	return not _fighting() or w == null or duel.is_out(s.slot) or not w.f.alive or w.f.state != "stand" or DuelWard.held(w)


## Where its thrower looks: past the thing itself, and past what hangs between the lens and his own back (the courts' signs),
## or it would fly over his head behind him.
func _aim(s: Thing) -> Dictionary:
	var caster: Caster = duel.casters[s.slot]
	var hit := caster.aim_at()
	if not hit.has("sight_dir"):
		return hit
	var from: Vector3 = hit.point
	var dir: Vector3 = hit.sight_dir
	var short := (duel.wizard(s.slot).f.torso.global_position - from).dot(dir)
	if hit.get("collider") != s.b and short <= 0.0:
		return hit
	from += dir * maxf(short, 0.0)
	var to := from + dir * Tuning.f("aim.max_range_m")
	var skip: Array[RID] = [s.b.get_rid()]
	for part: VoxelPart in duel.wizard(s.slot).f.parts:
		if is_instance_valid(part):
			skip.append(part.get_rid())
	var on := s.b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to,
		VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE, skip))
	return {"point": on.get("position", to), "normal": on.get("normal", Vector3.ZERO), "collider": on.get("collider")}


## The throw is decided: read once, said at once, drawn back for lock_s, gone.
func _lock(s: Thing) -> void:
	var c := cfg()
	_begin(s, LOCK)
	var hit := _aim(s)
	var to: Vector3 = hit.point
	if hit.get("collider") != null and (hit.get("normal", Vector3.ZERO) as Vector3).y > 0.7:
		to.y += float(c.floor_aim_m)
	var flat := (to - s.c0).slide(Vector3.UP)
	var far := flat.length()
	var way := flat.normalized()
	if far < float(c.aim_min_m):
		way = Rules.facing(duel, s.slot)
		to.y = s.c0.y
		far = float(c.aim_min_m)
	var mps := speed(s.push, s.kg)
	var up: Array = c.up_mps
	var t := far / mps
	s.v = way * mps + Vector3.UP * clampf((to.y - s.c0.y) / t + 4.9 * t, float(up[0]), float(up[1]))
	# Its broad side goes first, as far as it can be turned in this time.
	var front := atan2(way.x, way.z)
	var turn := wrapf(front - s.yaw, -PI, PI)
	if absf(turn) > PI / 2.0:
		turn = wrapf(turn + PI, -PI, PI)
	var most := deg_to_rad(float(c.turn_deg_s)) * float(c.lock_s)
	s.yaw1 = s.yaw + clampf(turn, -most, most)
	s.c1 = s.c0 - way * float(c.back_m)
	s.riders = mover.riders(s.b)
	var b0 := _lean(s, 0.0)
	if not mover.touching(s, Transform3D(b0, s.c1 - b0 * (Vector3.UP * s.tall * 0.5)), VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY, mover.skips(s), 1).is_empty():
		s.c1 = s.c0
	s.row.aim = to
	_say(s, "throw", s.c1, s.yaw1, s.v)
	_locked(s)


func _locked(s: Thing) -> void:
	if is_instance_valid(s.ring):
		s.ring.go("lock")
	Sfx.play("tick", s.c0, 1.0)
	Sfx.play("twang", s.c0, 0.3)


func _fly(s: Thing) -> void:
	s.b.global_transform = _pose(s)
	s.phase = FLY
	s.t = 0.0
	mover.solid(s, false)   # (nobody is pushed by it or carried: it strikes by its own rule)
	if _live():
		s.near.clear()
		for r: Dictionary in mover.touching(s, s.b.global_transform, VoxelPart.LAYER_WORLD, [s.b.get_rid()], 8):
			s.near.append((r.collider as CollisionObject3D).get_rid())
		s.row.launch = s.c1
	if is_instance_valid(s.ring):
		s.ring.go("fly")
	Sfx.play("thump", s.c1, 1.0)
	Sfx.play("boom", s.c1, 0.3)


## One step of a thrown or a dropped thing. True: it met something and is no more.
func _sweep(s: Thing) -> bool:
	var at := _pose(s)
	var skip := mover.skips(s)
	if s.t < 0.12:
		skip.append_array(s.near)
	var man: Fighter = null
	var parts := []
	var wall := {}
	for r: Dictionary in mover.touching(s, at, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY, skip):
		var part := r.collider as VoxelPart
		if part == null:
			if s.phase == DROP and not (r.collider as Node).is_in_group(GROUP) and at.origin.y - s.c1.y + s.tall * 0.5 < 0.06:
				continue   # (the floor it is about to stand on)
			if wall.is_empty() or Whole.rank(r.collider) > Whole.rank(wall.collider):
				wall = r
			continue
		part = part.host_part(int(r.shape))
		if not is_instance_valid(part) or part.severed or part.missing or not part.fighter is Fighter or not part.fighter.alive:
			continue
		if man == null:
			man = part.fighter
		if part.fighter == man and not parts.has(part):
			parts.append(part)
	if man == null and wall.is_empty():
		s.b.global_transform = at
		if s.age > float(cfg().life_s) + 0.5 or s.b.global_position.y < -3.0:
			_burst(s, _middle(s), "air")
			return true
		return false
	s.b.global_transform = at
	if man != null:
		var line := _middle(s)
		var way := _way(s)
		var off := func(p: VoxelPart) -> float: return (p.global_position - line).slide(way).length() + (0.0 if p == man.torso else 0.12)
		parts.sort_custom(func(a: VoxelPart, z: VoxelPart) -> bool: return off.call(a) < off.call(z))
		var spot := Whole.spot(parts[0], way)
		_strike(s, man, parts, spot, way)
		_burst(s, spot, "man")
		return true
	mover.crash(s, wall, _velocity(s))
	_let_go(s)
	return true


func _middle(s: Thing) -> Vector3:
	return s.b.global_transform * (Vector3.UP * s.tall * 0.5)


func _way(s: Thing) -> Vector3:
	var v := _velocity(s)
	return v.normalized() if v.length() > 0.1 else Vector3.DOWN


func _velocity(s: Thing) -> Vector3:
	return (s.v if s.phase == FLY else Vector3.ZERO) + Vector3.DOWN * 9.8 * s.t


# ------------------------------------------------------------------------------------------------ what it does

## One man a thing (WholeMover.strike).
func _strike(s: Thing, f: Fighter, parts: Array, at: Vector3, way: Vector3) -> void:
	if not _live():
		return
	mover.strike(s, f, parts, at, way, _velocity(s).length())


func _burst(s: Thing, at: Vector3, met: String) -> void:
	mover.burst(s, at, _way(s), _velocity(s).length(), met)
	_let_go(s)


## WholeMover: it is about to break. The guests hear where, before they hear of the blow.
func whole_breaks(s: Thing, _met: String) -> void:
	_say(s, "burst", _middle(s), 0.0, Vector3.ZERO)


## The hand opens before the throw: it comes down where it hangs.
func _drop(s: Thing, why: String) -> void:
	s.row.met = "drop"
	s.row.why = why
	_begin(s, DROP)
	s.yaw1 = s.yaw
	var ray := PhysicsRayQueryParameters3D.create(s.c0, s.c0 + Vector3.DOWN * 8.0, VoxelPart.LAYER_WORLD, [s.b.get_rid()])
	var floor_ := s.b.get_world_3d().direct_space_state.intersect_ray(ray)
	s.c1 = Vector3(s.c0.x, (floor_.position as Vector3).y if not floor_.is_empty() else s.c0.y - 6.0, s.c0.z) + Vector3.UP * s.tall * 0.5
	s.riders = []
	_say(s, "drop", s.c1, s.yaw1, Vector3.ZERO)
	_dropping(s)


func _dropping(s: Thing) -> void:
	mover.solid(s, false)
	if is_instance_valid(s.ring):
		s.ring.go("snap")
	Sfx.play("twang", s.c0, 0.5)


## Down: it stands again, short of one small thing, or breaks where there is no standing.
func _land(s: Thing) -> void:
	s.b.global_transform = Transform3D(Basis(Vector3.UP, s.yaw1), s.c1 - Vector3.UP * s.tall * 0.5)
	var under := mover.touching(s, s.b.global_transform.translated(Vector3.DOWN * 0.05), VoxelPart.LAYER_WORLD, [s.b.get_rid()], 8)
	var on := mover.touching(s, s.b.global_transform.translated(Vector3.UP * 0.05), VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY, [s.b.get_rid()], 1)
	if under.is_empty() or not on.is_empty():
		_burst(s, _middle(s), "drop")
		return
	_settle(s)
	s.row.s = s.age
	mover.give_back(s)
	s.b.struck(s.b.global_position + Vector3.UP * s.tall * 0.8, float(cfg().land_J), Vector3.DOWN)
	Furnish._stands_on(duel.court, s.b.global_position, s.b)


func _settle(s: Thing) -> void:
	mover.put_down(s, Transform3D(Basis(Vector3.UP, s.yaw1), s.c1 - Vector3.UP * s.tall * 0.5))
	s.b.set_meta(&"heave_at", [s.b.global_position, s.yaw1, s.slot])
	Sfx.play("thud", s.b.global_position, 0.9)
	_let_go(s)


func _let_go(s: Thing) -> void:
	for id: int in held.keys():
		if held[id] == s:
			held.erase(id)
	mover.forget(s)
	if s.row.get("met", "x") == "":
		s.row.met = "shot"
		s.row.s = s.age
	if is_instance_valid(s.ring):
		s.ring.go("snap")


# ------------------------------------------------------------------------------------------------ the people round it

## The holder's wand arm is on it, and whoever stands near turns his head after it.
func _look() -> void:
	var at := Vector3.INF
	var arms := {}
	for s: Thing in held.values():
		at = _middle(s)
		if s.phase in [RISE, LOCK]:
			arms[s.slot] = at
	for w: Wizard in duel.court.wizards:
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not is_instance_valid(w.f.torso):
			continue
		var side := w.wand_side()
		if arms.has(w.slot) and w.aim_point == null and _live():
			w.hauled[side] = arms[w.slot]
			w.set_meta(&"heave_arm", side)
		elif w.has_meta(&"heave_arm"):
			w.hauled.erase(w.get_meta(&"heave_arm"))
			w.remove_meta(&"heave_arm")
		var near := at.is_finite() and w.f.torso.global_position.distance_to(at) < float(cfg().heads_m)
		if near and (w.f.gaze == null or _eyes.has(w)):
			w.f.gaze = at
			if not _eyes.has(w):
				_eyes.append(w)
		elif not near and _eyes.has(w):
			w.f.gaze = null
			_eyes.erase(w)


## The marks on what his drawn Bolt would lift.
func _process(_dt: float) -> void:
	if view == null or not is_instance_valid(duel) or duel.court != get_parent():
		return
	var on: Breakable = null
	var me := int(duel.opts.get("local_slot", 0))
	if me < duel.casters.size() and is_instance_valid(duel.casters[me]) and not duel.opts.get("dedicated", false):
		var ch: Variant = duel.casters[me].charge
		if ch != null and ch.ev != null and ch.ev.spec.form == "bolt" and ch.ev.spec.subject == "telekinesis" and ch.ev.spec.payload == "":
			var seen: Variant = duel.casters[me].aim_at().get("collider")
			if seen is Breakable and seen.is_in_group(GROUP) and not seen.broken and not held.has(seen.get_instance_id()):
				on = seen
	view.hint(on)


# ------------------------------------------------------------------------------------------------ the wire

func _say(s: Thing, phase: String, at: Vector3, yaw: float, v: Vector3) -> void:
	told.emit(s.b, phase, s.slot, at, wrapf(yaw, -PI, PI), v)


## What a guest who was away has to be told: every piece that stands elsewhere than it did, and what hangs now.
func rows() -> Array:
	var out := []
	for b: Breakable in Breakable.all:
		if b.has_meta(&"heave_at") and duel.court.is_ancestor_of(b) and not held.has(b.get_instance_id()):
			var m: Array = b.get_meta(&"heave_at")
			out.append([b, "drop", m[2], (m[0] as Vector3) + Vector3.UP * float(b.call(&"tall")) * 0.5, wrapf(m[1], -PI, PI), Vector3.ZERO])
	for s: Thing in held.values():
		if s.phase == RISE:
			out.append([s.b, "lift", s.slot, s.foot, wrapf(s.yaw, -PI, PI), Vector3.UP * s.rise])
	return out


## A guest: the host's word.
func receive(b: Breakable, phase: String, slot: int, at: Vector3, yaw: float, v: Vector3) -> void:
	if not is_instance_valid(b) or b.broken:
		return
	if phase == "refuse":
		_refused(b, slot)
		return
	var s: Thing = held.get(b.get_instance_id())
	if s == null:
		s = Thing.new()
		s.b = b
		s.slot = slot
		_measure(s)
		if phase == "lift":
			s.foot = at
			s.yaw = yaw
			s.rise = v.y
		_take(s)
	match phase:
		"throw":
			_begin(s, LOCK)
			s.c1 = at
			s.yaw1 = yaw
			s.v = v
			_locked(s)
		"drop":
			_begin(s, DROP)
			s.c1 = at
			s.yaw1 = yaw
			_dropping(s)
		"burst":
			s.b.global_position += at - _middle(s)
			_let_go(s)
