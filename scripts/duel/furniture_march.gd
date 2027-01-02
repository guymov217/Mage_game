extends Node
## Woken furniture in a friends' room. An Animation bolt on a table or a cabinet of the social courts: it shudders, turns
## its front to the nearest foe of whoever woke it and comes hopping after him on its own legs. Near enough it leans back,
## and leaps once along a line it no longer changes. Whom it meets goes down under it, and it is a wreck. A leap that meets
## nobody ends with a thump and it hops on; after a while it goes back to sleep wherever it stands.
##   He can read it: it shudders before it walks, it is slower than a man who walks away, and it leans before it leaps.
##   He can answer it: step off the line, turn his Ward to it, dash, or shoot it (awake it is brittle: one good bolt).
## It is the same Breakable all along (no second body), so what flies at the end is what stood there. One owner a piece.
const FURNITURE := &"party_furniture"
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
const Art := preload("res://scripts/duel/school_fx.gd")
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
const UP := Vector3.UP
const PHASES := ["shake", "hop", "rest", "lean", "leap"]

signal woke(prop: Breakable, slot: int, target: int)
signal ended(prop: Breakable, how: String)     ## "hit", "ward", "broken", "asleep"

var duel: DuelMatch
var home: Node                 # friends_magic.gd
var cfg: Dictionary
var rows: Array[Dictionary] = []
var guest := false             # a picture of the host's (friends_wire.gd): it walks as told, meets nobody and decides nothing


func _ready() -> void:
	cfg = Tuning.value("party.march")
	set_physics_process(false)


func _exit_tree() -> void:
	for row in rows:
		_still(row)
	rows.clear()


func marching(b: Breakable) -> bool:
	return rows.any(func(r): return r.b == b)


## The pieces a bolt at `at` can wake, nearest first: the one it struck, else what stands within `reach`.
func near(at: Vector3, struck: Breakable, reach: float) -> Array:
	var out: Array = []
	for b: Node in get_tree().get_nodes_in_group(FURNITURE):
		if duel.court.is_ancestor_of(b) and not (b as Breakable).broken and not marching(b) and not _in_hand(b):
			var d := (b as Node3D).global_position.distance_to(Vector3(at.x, (b as Node3D).global_position.y, at.z))
			if b == struck or d <= reach:
				out.append([0.0 if b == struck else d, (b as Breakable).pid, b])
	out.sort()
	return out.map(func(r): return r[2])


## Another spell holds it, or it still flies from that hand (WholeMover): one owner a piece, both ways (BUSY has "marching").
func _in_hand(b: Breakable) -> bool:
	var mover := duel.court.get_node_or_null(NodePath(Whole.NAME)) as Whole
	var h: Whole.Held = mover.held.get(b.get_instance_id()) if mover != null else null
	return h != null and h.state != Whole.LIES or b.has_meta(&"whole_size") or b.global_basis.y.normalized().y < 0.95   # (nor does one walk that lies on its side)


## `slot`'s bolt met `struck` (or the floor beside it) at `at`. True when anything woke.
func wake(struck: Breakable, slot: int, at: Vector3, double: bool) -> bool:
	var want := int(cfg.double) if double else 1
	var some := false
	for b: Breakable in near(at, struck, float(cfg.near_m[1 if double else 0])):
		var mine := rows.filter(func(r): return r.slot == slot).size()
		if want <= 0 or rows.size() >= int(cfg.most) or mine >= int(cfg.double):
			break
		var foe := _nearest(slot, b.global_position)
		if foe == null:
			break
		_wake(b, slot, foe)
		want -= 1
		some = true
	return some


func _nearest(slot: int, at: Vector3) -> Fighter:
	var best: Fighter = null
	for f: Fighter in home.foes(slot):
		if best == null or f.torso.global_position.distance_to(at) < best.torso.global_position.distance_to(at):
			best = f
	return best


func _wake(b: Breakable, slot: int, foe: Fighter) -> void:
	var kg := 0.0
	var weights: Dictionary = Tuning.value("party.furniture_kg")
	for i in (Furniture._joints.get(b.get(&"style"), []) as Array).size():
		var joint: String = b.call(&"joint", i)
		kg += float(weights.get(joint, weights.get(joint.rstrip("0123456789ab"), 3.0)))
	PhysicsServer3D.body_set_mode(b.get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
	b.set_meta(&"walked", true)
	b.set_meta(&"marching", true)
	b.hp = minf(b.hp, float(cfg.hp))
	var row := {"b": b, "slot": slot, "foe": foe, "kg": kg, "phase": "shake", "t": 0.0, "end": duel.clock + float(cfg.life_s),
		"foot": b.global_position, "from": b.global_position, "to": b.global_position, "yaw": b.global_rotation.y, "way": Vector3.ZERO, "hops": 0}
	rows.append(row)
	Art.mark(duel.court, b.global_position + UP * 0.9, "animation", float(cfg.shake_s), b)
	_say(b, "chop", 0.7)
	woke.emit(b, slot, foe.slot)
	_tell(row)
	set_physics_process(true)


## One row of the wire (friends_wire.gd): how `b`, prop number `index`, walks or where it sleeps.
func wire(b: Breakable, index: int) -> Array:
	for row in rows:
		if row.b == b:
			var line: Vector3 = row.to if row.phase == "hop" else row.way
			return ["march", index, PHASES.find(row.phase), row.from if row.phase in ["hop", "leap"] else row.foot, wrapf(row.yaw, -PI, PI), line,
				(row.foe as Fighter).slot if is_instance_valid(row.foe) else 99, int(row.hops)]
	return ["march", index, -1, b.global_position, wrapf(b.global_rotation.y, -PI, PI), Vector3.ZERO, 99, 0]


func _tell(row: Dictionary) -> void:
	if not guest:
		home.tell_march(row.b)


## A guest's: `b` does what the host's does from here on. `book`: the once-a-second word, which starts what is missing and
## ends what is over, and leaves alone what walks already.
func told(b: Breakable, a: Array, book := false) -> void:
	var at := -1
	for i in rows.size():
		if rows[i].b == b:
			at = i
	if a[2] < 0:
		if at >= 0:
			rows.remove_at(at)
		if not b.broken:
			b.set_meta(&"walked", true)
			b.global_transform = Transform3D(Basis(UP, float(a[4])), a[3])
			PhysicsServer3D.body_set_mode(b.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
		return
	if b.broken or (book and at >= 0):
		return
	var row: Dictionary = rows[at] if at >= 0 else {"b": b, "slot": -1, "kg": 0.0, "end": INF}
	var phase: String = PHASES[a[2]]
	if at < 0:
		rows.append(row)
		b.set_meta(&"walked", true)
		PhysicsServer3D.body_set_mode(b.get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
	elif row.phase == "hop" or row.phase == "leap":
		_land(row, 1.0 if row.phase == "leap" else 0.5)
	row.merge({"phase": phase, "t": 0.0, "foot": a[3], "from": a[3], "to": a[5] if phase == "hop" else a[3], "yaw": a[4],
		"way": a[5] if phase in ["lean", "leap"] else Vector3.ZERO, "hops": a[7], "foe": duel.wizard(a[6]).f if a[6] != 99 else null}, true)
	match phase:
		"shake": _say(b, "chop", 0.7)
		"lean": _say(b, "chop", 0.55)
		"leap": _say(b, "whoosh", 0.8)
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	if guest:
		for row in rows.duplicate():
			if not is_instance_valid(row.b) or (row.b as Breakable).broken:
				rows.erase(row)
			else:
				_picture(row, dt)
		return
	if not home.playing():
		for row in rows:
			_still(row)
		rows.clear()
		set_physics_process(false)
		return
	for row in rows.duplicate():
		if not is_instance_valid(row.b) or (row.b as Breakable).broken:
			rows.erase(row)
			ended.emit(null, "broken")
			continue
		_step(row, dt)
	if rows.is_empty():
		set_physics_process(false)


func _go(row: Dictionary, phase: String) -> void:
	row.phase = phase
	row.t = 0.0
	_tell(row)


## The same motion with nothing decided: each phase runs to its end and waits there for the next word.
func _picture(row: Dictionary, dt: float) -> void:
	row.t = float(row.t) + dt
	var phase: String = row.phase
	if phase in ["shake", "rest"]:
		_face(row, row.foe if is_instance_valid(row.foe) else null, dt)
	var u := minf(1.0, float(row.t) / float(cfg[phase + "_s"]))
	if phase == "hop":
		row.foot = (row.from as Vector3).lerp(row.to, u)
	elif phase == "leap":
		row.foot = (row.from as Vector3) + (row.way as Vector3) * float(cfg.leap_mps) * float(cfg.leap_s) * u
	var pose := _pose(phase, float(row.t), u, int(row.hops))
	_place(row, Vector2(pose.x, pose.y), pose.z)


## How it holds itself: forward tilt, sideways tilt, height, for a share `u` of its phase.
func _pose(phase: String, t: float, u: float, hops: int) -> Vector3:
	match phase:
		"shake":
			return Vector3(0.03, 0.07 * sin(t * 62.0) * maxf(0.25, 1.0 - u), 0.0)
		"hop":   # (it walks as a table must: over one pair of legs, then over the other)
			return Vector3(-0.10 * cos(u * PI), (0.14 if hops % 2 == 0 else -0.14) * sin(u * PI), sin(u * PI) * float(cfg.hop_up))
		"lean":   # (its front goes up and back)
			return Vector3(-0.34 * smoothstep(0.0, 1.0, u), 0.03 * sin(t * 50.0), 0.0)
		"leap":
			return Vector3(0.55 * u, 0.0, sin(u * PI) * float(cfg.leap_up))
	return Vector3.ZERO


func _step(row: Dictionary, dt: float) -> void:
	var b: Breakable = row.b
	row.t = float(row.t) + dt
	var t := float(row.t)
	var foe: Fighter = row.foe if is_instance_valid(row.foe) else null
	if foe == null or not foe.alive or duel.is_out(foe.slot):
		foe = _nearest(row.slot, row.foot)
		row.foe = foe
	var was: String = row.phase
	var u := minf(1.0, t / float(cfg[was + "_s"]))
	var hops := int(row.hops)
	match was:
		"shake":
			_face(row, foe, dt)
			if t >= float(cfg.shake_s):
				_go(row, "rest")
		"rest":
			_face(row, foe, dt)
			if t >= float(cfg.rest_s):
				if foe == null or duel.clock >= float(row.end):
					_sleep(row)
					return
				var gap := foe.torso.global_position - (row.foot as Vector3)
				gap.y = 0.0
				if gap.length() <= float(cfg.reach_m) and foe.state == "stand" and not Knockback.guarded(foe) and _see(row, foe):
					row.way = gap.normalized()
					_go(row, "lean")
					Art.mark(duel.court, b.global_position + UP * 1.2, "animation", float(cfg.lean_s), b)
					_say(b, "chop", 0.55)
				elif _pick(row, gap):
					_go(row, "hop")
		"hop":
			row.foot = (row.from as Vector3).lerp(row.to, u)
			if u >= 1.0:
				row.hops = int(row.hops) + 1
				_land(row, 0.5)
				_go(row, "rest")
		"lean":
			# (the line is fixed since the lean began)
			if t >= float(cfg.lean_s):
				row.from = row.foot
				_go(row, "leap")
				_say(b, "whoosh", 0.8)
		"leap":
			var next: Vector3 = (row.from as Vector3) + (row.way as Vector3) * float(cfg.leap_mps) * float(cfg.leap_s) * u
			var step := next - (row.foot as Vector3)
			var man := _man(row, step)
			if not man.is_empty():
				_meet(row, man)
				return
			if not _free(row, step):
				row.from = row.foot
				u = 1.0
			else:
				row.foot = next
			if u >= 1.0:
				_land(row, 1.0)
				b.struck(b.global_position + UP * 0.8, 9.0, row.way)   # (something small falls off it)
				_go(row, "rest")
				if b.broken:
					return
	var pose := _pose(was, t, u, hops)
	if row.phase != was:
		pose = Vector3.ZERO if was != "lean" else pose
	_place(row, Vector2(pose.x, pose.y), pose.z)


## It turns its front to him no faster than it can: a man who runs round it gains time.
func _face(row: Dictionary, foe: Fighter, dt: float) -> void:
	if foe == null:
		return
	var way := foe.torso.global_position - (row.foot as Vector3)
	row.yaw = rotate_toward(float(row.yaw), atan2(way.x, way.z), deg_to_rad(float(cfg.turn_deg_s)) * dt)


func _place(row: Dictionary, tilt: Vector2, lift: float) -> void:
	var b: Breakable = row.b
	b.global_transform = Transform3D(Basis(UP, float(row.yaw)) * Basis(Vector3.RIGHT, tilt.x) * Basis(Vector3.BACK, tilt.y),
		(row.foot as Vector3) + UP * (lift + absf(tilt.y) * 0.5 + absf(tilt.x) * 0.25))


## The next hop: straight at him, else round what stands in the way. False: hemmed in, it waits a beat.
func _pick(row: Dictionary, gap: Vector3) -> bool:
	var ahead := gap.normalized() * minf(float(cfg.hop_m), maxf(0.2, gap.length() - 0.9))
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var step := ahead.rotated(UP, turn)
		if _free(row, step) and _floor((row.foot as Vector3) + step, row.b) and _man(row, step).is_empty():
			row.from = row.foot
			row.to = (row.foot as Vector3) + step
			return true
	row.t = 0.0
	return false


func _floor(at: Vector3, b: Breakable) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + UP * 0.3, at - UP * 0.25, VoxelPart.LAYER_WORLD, [b.get_rid()])
	return not duel.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _see(row: Dictionary, f: Fighter) -> bool:
	var eye := (row.foot as Vector3) + UP * 1.1
	var ray := PhysicsRayQueryParameters3D.create(eye, f.torso.global_position, VoxelPart.LAYER_WORLD, [(row.b as Breakable).get_rid()])
	return duel.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Its own boards swept along `step`, a hand over the floor.
func _sweep(row: Dictionary, step: Vector3, mask: int, shrink: float) -> Array:
	var out: Array = []
	for spec: Array in Furniture.SOLIDS[(row.b as Breakable).get(&"style")]:
		var box := BoxShape3D.new()
		box.size = (spec[0] as Vector3) - Vector3.ONE * minf(shrink, (spec[0] as Vector3)[(spec[0] as Vector3).min_axis_index()] * 0.5)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(Basis(UP, float(row.yaw)), (row.foot as Vector3) + UP * 0.1) * Transform3D(Basis.IDENTITY, spec[1])
		q.motion = step
		q.collision_mask = mask
		q.exclude = [(row.b as Breakable).get_rid()]
		out.append(q)
	return out


func _free(row: Dictionary, step: Vector3) -> bool:
	var space := duel.court.get_world_3d().direct_space_state
	for q: PhysicsShapeQueryParameters3D in _sweep(row, step, VoxelPart.LAYER_WORLD, 0.06):
		if space.cast_motion(q)[0] < 1.0:
			return false
	return true


## The first man its boards would meet on the way: {f, part, at}.
func _man(row: Dictionary, step: Vector3) -> Dictionary:
	var space := duel.court.get_world_3d().direct_space_state
	for q: PhysicsShapeQueryParameters3D in _sweep(row, step, VoxelPart.LAYER_BODY, 0.02):
		q.transform.origin += step
		q.motion = Vector3.ZERO
		for hit: Dictionary in space.intersect_shape(q, 12):
			var part := hit.collider as VoxelPart
			if part == null or part.severed or not is_instance_valid(part.fighter):
				continue
			var f := part.fighter as Fighter
			if f.alive and not f.untouchable and not duel.is_out(f.slot):
				# The blow is where its nearest board meets him: his own part, on the side it comes from.
				return {"f": f, "part": part, "at": part.global_position - step.normalized() * 0.12}
	return {}


func _meet(row: Dictionary, man: Dictionary) -> void:
	var b: Breakable = row.b
	var f: Fighter = man.f
	var way: Vector3 = row.way
	var at: Vector3 = man.at
	var v := float(cfg.leap_mps)
	var momentum := float(row.kg) * v
	var how := "hit"
	rows.erase(row)
	_still(row)
	if DuelWard.covers(f, way):
		how = "ward"
		DuelWard.take(f, SpellContact.ward_cost(momentum), at, "animation")
		home.lab._move(f, way * float(home.lab.cfg.dv_mps) * 0.5)
	else:
		duel.credit(f.slot, row.slot)
		var share := SpellHits.damage_scale(row.slot, f)
		var mass := Knockback.body_mass(f)
		var held := Knockback.guarded(f)
		Knockback._push(duel.court.knock, f, clampf(momentum, float(cfg.push_dv[0]) * mass, float(cfg.push_dv[1]) * mass) * share,
			way, Vector3.ZERO, man.part, at, false, null)
		if not held:
			f.apply_hit(man.part, {"impulse": minf(float(cfg.wound_J), momentum) * share, "type": "blunt", "hardness": 0.5,
				"sharpness": 0.0, "point": at, "dir": way, "nosever": true})
	b.struck(at, sqrt(maxf(b.hp, 1.0) / Breakable.DAMAGE_K) + 4.0, way)
	ended.emit(b, how)


func _land(row: Dictionary, k: float) -> void:
	_say(row.b, "thud", 0.45 + 0.5 * k)
	var fx := Fx.current
	if is_instance_valid(fx) and not fx.headless:
		fx.burst("dust", row.foot, 5 + int(6 * k), UP, 0.35, Color("c9bca4"))


func _say(b: Breakable, sound: String, gain: float) -> void:
	if not duel.headless():
		Sfx.play(sound, b.global_position + UP * 0.6, gain)


func _sleep(row: Dictionary) -> void:
	_place(row, Vector2.ZERO, 0.0)
	_still(row)
	rows.erase(row)
	_tell(row)
	ended.emit(row.b, "asleep")


func _still(row: Dictionary) -> void:
	if is_instance_valid(row.b):
		(row.b as Breakable).remove_meta(&"marching")
	if is_instance_valid(row.b) and not (row.b as Breakable).is_queued_for_deletion():
		PhysicsServer3D.body_set_mode((row.b as Breakable).get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
