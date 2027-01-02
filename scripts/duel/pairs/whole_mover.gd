extends Node
## ONE WHOLE THING OF THE ROOM, MOVED BY A SPELL (docs/tech/whole_mover.md). It takes a standing table, stool, cabinet, stall or
## bench off its place and lets its owner (a pair's cast, PartyHeave) lift, turn, tip, spin, hang, throw or set it down. It stays
## the same Breakable all the while: the same number, hit points, weight, joints and solids; it is never copied and never lost.
##   a spell    `find` or `bring`, `take`, then each step `carry(h, pose)` and read what it met; at the end `lay`, `hurl`, `burst`.
##   it keeps   what lies loose on it awake (it rides, then slides off), who stands on it (he rides, then falls), its room (`carry`
##              refuses a step into a wall), and its place in the world: a cast that dies lets it down where there is room, and where
##              there is none it breaks. It never ends in a wall or in a man.
##   one owner  who took it first, until he lets it go (`h.loose`): then another may catch it in the air.
##   the host   decides. A guest is told of poses (`told`, DuelWorld "whole") and draws the same thing between them.
## Used by every room; the hall's own things move only where `halls_own` says so, a spell's own thing (`bring`) everywhere.
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
const Furnish := preload("res://scripts/ordan/maps/party_furnish.gd")
const Smash := preload("res://scripts/duel/party_smash.gd")
const Rules := preload("res://scripts/duel/party_rules.gd")
const NAME := "WholeMover"
const HOLD := &"whole_hold"           # on the thing: its Held
const OWN := &"whole_own"             # on a thing a spell brought
const WORLD := VoxelPart.LAYER_WORLD
const BODY := VoxelPart.LAYER_BODY
const UP := Vector3.UP
const OPS := ["new", "take", "at", "lay", "off"]
const KINDS := ["round", "stool", "bucket"]
## Marks of other rules on a thing that is theirs just now.
const BUSY := [&"ord_loose_measure", &"volley", &"catcher_hold", &"mixed_throw", &"awake_wall", &"ord_woken_prop", &"ord_scavenged",
	&"transmute_locked", &"map_thing", &"haunt", &"stone_span"]
enum {HELD, THROWN, FALL, LIES}

signal told(op: String, b: Breakable, data: Array)   # for the wire
signal ended(h: Held, met: String)                    # man, prop, ward, stone, air, lies, shot


class Held extends RefCounted:
	var b: Breakable
	var mover: Node
	var by: Object                   # who moves it: freed or `retired`, it is let down
	var slot := -1                   # his seat (-1: nobody's)
	var state := HELD
	var t := 0.0                     # since the state began
	var age := 0.0                   # since it was taken
	var tall := 1.0
	var kg := 40.0
	var box := AABB()                # its solids together, in its own frame
	var shapes: Array = []           # [[Shape3D, Transform3D], ...]
	var points := PackedVector3Array()   # their corners
	var home := Transform3D.IDENTITY # where it stood
	var mid := Vector3.ZERO          # the middle of `box`
	var hp := 0.0                    # its own, while it is held with less
	var own := false                 # brought by a spell: it wears out after `own_s`
	var loose := false               # let go by its owner: whoever catches it has it
	var mute := false                # its owner tells the wire himself
	var v := Vector3.ZERO            # m/s of its middle
	var w := Vector3.ZERO            # rad/s
	var size := 1.0                  # `grow`
	var riders: Array = []
	var near: Array[RID] = []        # what it touched already as it left: no contact for a moment
	var hit := {}                    # fighter's id -> age at which it struck him
	var stuck := 0.0                 # seconds its way has been barred
	var row := {}                    # what came of it (tests, films)
	var c0 := Vector3.ZERO           # FALL: from, to
	var q0 := Quaternion.IDENTITY
	var goal := Transform3D.IDENTITY
	var secs := 0.3
	var said := -1

	func alive() -> bool:
		return is_instance_valid(b) and not b.broken and b.is_inside_tree()

	## Breakable.struck asks the mover what is left of a blow on it.
	func by_mover(at: Vector3, J: float, way: Vector3) -> float:
		return mover.takes_blow(self, at, J, way) if is_instance_valid(mover) else J

	func middle() -> Vector3:
		return b.global_transform * mid

	## How fast a point of it (world) goes.
	func at_point(p: Vector3) -> Vector3:
		return v + w.cross(p - middle())


var court: Courtyard
var duel: DuelMatch                  # null in a story room
var held := {}                       # the thing's instance id -> Held
var log: Array = []
var brought := 0
var _soft: Array = []
var _felled: Array = []              # whom a thing took off his feet: helped up in time
var _guest := {}                     # a guest's: id -> {from, to, t, secs}
var _tick := 0


static func cfg() -> Dictionary:
	return Tuning.value("whole_mover")


static func of(c: Courtyard) -> Node:
	var m := c.get_node_or_null(NAME)
	if m == null:
		m = new()
		m.name = NAME
		m.court = c
		m.duel = c.get_parent() as DuelMatch
		c.add_child(m)
	return m


## The hall's own furniture may be moved by spells here. Never where it is ranked, a cup, an exam or the campaign.
func halls_own() -> bool:
	return is_instance_valid(duel) and not duel.opts.get("ranked", false) and not duel.opts.get("cup", false) and bool(cfg().halls)


func _host() -> bool:
	return not is_instance_valid(duel) or not duel.opts.get("replica", false)


# ------------------------------------------------------------------------------------------------ which things

## Why this one cannot be taken now ("": it can). `by`: an owner who already has things.
func why_not(b: Breakable, by: Object = null, slot := -1) -> String:
	var c := cfg()
	if not is_instance_valid(b) or b.broken or not b.is_inside_tree() or b.is_queued_for_deletion() or not court.is_ancestor_of(b):
		return "gone"
	if b.masonry or b.structure != null or b.node >= 0 or b.topples or b.family == "tile":
		return "building"
	if not b.has_meta(OWN) and not halls_own():
		return "not here"
	var other: Held = held.get(b.get_instance_id())
	if other != null and not other.loose:
		return "held"
	for tag: StringName in BUSY:
		if b.has_meta(tag):
			return "busy"
	if b.collision_layer == 0:
		return "busy"
	if is_instance_valid(court.matter) and court.matter.surface.fires.has(b.pid):
		return "burning"
	if other == null:
		var mine := 0
		var all := 0
		for o: Held in held.values():
			if o.state == LIES:
				continue
			all += 1
			mine += int((by != null and o.by == by) or (slot >= 0 and o.slot == slot))
		if all >= int(c.at_once):
			return "room"
		if mine >= int(c.each):
			return "enough"
	if other == null:
		var probe := Held.new()
		probe.b = b
		measure(probe)
		var s := probe.box.size
		if maxf(s.x, maxf(s.y, s.z)) > float(c.long_m) or probe.shapes.is_empty():
			return "long"
		if probe.kg > float(c.kg_max):
			return "heavy"
	return ""


## The things that stand within `reach` of `from`, nearest first. `ok`: (b: Breakable, box size) -> bool, the spell's own wish.
func find(from: Vector3, reach: float, ok := Callable(), by: Object = null, slot := -1) -> Array:
	var out := []
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.masonry or not b.is_inside_tree() or b.global_position.distance_to(from) > reach + 1.5 or why_not(b, by, slot) != "":
			continue
		var h := Held.new()
		h.b = b
		measure(h)
		var gap := (h.middle() - from).slide(UP).length()
		if gap > reach or (ok.is_valid() and not ok.call(b, h.box.size)):
			continue
		var low := b.global_position + UP * 0.1
		if not b.has_meta(OWN) and ray(low, low + UP * -0.4, WORLD, [b.get_rid()]).is_empty():
			continue   # (it hangs, or stands on something of its own)
		out.append([gap, b])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] or (x[0] == y[0] and x[1].pid < y[1].pid))
	return out.map(func(x: Array) -> Breakable: return x[1])


## A wooden thing of the spell's own ("round", "stool", "bucket"), standing at `foot`. It is an ordinary Breakable like the
## hall's; `own_s` after it has come to rest it falls apart into its boards. Null where there is no room for it.
func bring(kind: String, foot: Vector3, yaw: float) -> Breakable:
	if not foot.is_finite():
		return null
	brought += 1
	var b := _made(kind, foot, yaw, brought)
	var h := Held.new()
	h.b = b
	measure(h)
	b.global_position = foot
	var body := clear(h, b.global_transform)
	if not body:
		b.away()
		return null
	told.emit("new", b, [kind, brought, foot, yaw])
	return b


func _made(kind: String, foot: Vector3, yaw: float, serial: int) -> Breakable:
	var b := Furniture.build(court, kind, foot, yaw, not court.headless)
	b.name = "Brought%d" % serial
	b.pid = 230000000 + serial     # (the same on every peer; the map's own numbers stay a row without a gap)
	b.set_meta(OWN, serial)
	Furnish.lit(court, b, String(duel.opts.get("arena", "")) if is_instance_valid(duel) else "")
	return b


## Its weight and its solids.
static func measure(h: Held) -> void:
	h.shapes.clear()
	h.points.clear()
	h.home = h.b.global_transform
	if h.b.has_method(&"boxes"):
		for box: Array in h.b.call(&"boxes"):
			var shape := BoxShape3D.new()
			shape.size = box[0]
			h.shapes.append([shape, Transform3D(Basis.IDENTITY, box[1])])
	else:
		for cs: Node in h.b.get_children():
			if cs is CollisionShape3D and cs.shape != null and not cs.disabled and not cs.is_queued_for_deletion():
				h.shapes.append([cs.shape, (cs as CollisionShape3D).transform])
	for spec: Array in h.shapes:
		for p: Vector3 in _corners(spec[0]):
			h.points.append((spec[1] as Transform3D) * p)
	if h.points.is_empty():
		return
	h.box = AABB(h.points[0], Vector3.ZERO)
	for p: Vector3 in h.points:
		h.box = h.box.expand(p)
	h.mid = h.box.get_center()
	h.tall = h.box.end.y
	if h.b.has_method(&"kg"):
		h.kg = h.b.call(&"kg")
	else:
		# (Solid voxels: a made thing holds about a third of its box, a model with pieces a half of their litres.)
		var litres := h.b.litres_total * 0.5
		if litres <= 0.0:
			for l: float in Breakable.template(h.b.model).get("litres", []):
				litres += l * 0.5
		if litres <= 0.0:
			litres = h.box.get_volume() * 330.0
		h.kg = maxf(1.0, litres * float(Breakable.KINDS.get(h.b.kind, Breakable.KINDS.wood).density))


static func _corners(s: Shape3D) -> PackedVector3Array:
	if s is ConvexPolygonShape3D:
		return s.points
	var half := Vector3.ONE * 0.1
	if s is BoxShape3D:
		half = s.size * 0.5
	elif s is CylinderShape3D or s is CapsuleShape3D:
		half = Vector3(s.radius, s.height * 0.5, s.radius)
	elif s is SphereShape3D:
		half = Vector3.ONE * s.radius
	var out := PackedVector3Array()
	for i in 8:
		out.append(half * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))
	return out


# ------------------------------------------------------------------------------------------------ taking it

## It is `by`'s from now on, where it stands. `o`: {hp: most hit points while it is held, mute: the owner tells the wire}.
## Null when `why_not` says so.
func take(b: Breakable, by: Object, slot := -1, o := {}) -> Held:
	var why := why_not(b, by, slot)
	if why != "":
		log.append({"refused": why, "model": b.model if is_instance_valid(b) else ""})
		return null
	var old: Held = held.get(b.get_instance_id())
	var h: Held = o.get("as", old if old != null else Held.new())   # (PartyHeave's carries its own phases)
	if old != null:
		var was := old.by
		if h != old:
			h.hp = old.hp
			forget(old)
		_state(h, HELD)
		h.by = by
		h.loose = false
		if is_instance_valid(was) and was != by and was.has_method(&"whole_lost"):
			was.call(&"whole_lost", old)
	if old == null or h != old:
		h.b = b
		h.by = by
		measure(h)
		h.hp = maxf(b.hp, h.hp)
		h.row = {"model": b.model, "kg": h.kg, "met": "", "from": b.global_position}
		log.append(h.row)
	h.slot = slot
	h.row.slot = slot
	h.own = b.has_meta(OWN)
	h.mute = bool(o.get("mute", false))
	b.hp = minf(b.hp, float(o.get("hp", INF)))
	adopt(h)
	h.riders = riders(b)
	h.near.clear()
	for r: Dictionary in touching(h, h.home, WORLD, [b.get_rid()], 16):
		h.near.append((r.collider as CollisionObject3D).get_rid())
	_wake(h)
	_tell(h, "take")
	return h


## The thing leaves the map's stillness (on the host and on every guest).
func adopt(h: Held) -> void:
	held[h.b.get_instance_id()] = h
	h.mover = self
	h.b.set_meta(HOLD, h)
	h.b.set_meta(&"stands_on", 0)   # (the floor it stood on holds it no longer: PartyFurnish)
	PhysicsServer3D.body_set_mode(h.b.get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)


## It can be stood on and hidden behind (the map's layer), or it strikes by its own rule and the solver pushes nobody with it.
func solid(h: Held, yes: bool) -> void:
	h.b.collision_layer = WORLD if yes else Breakable.LAYER_RUBBLE


static func held_by(b: Breakable) -> Held:
	return b.get_meta(HOLD) if is_instance_valid(b) and b.has_meta(HOLD) else null


## Who stands on it.
func riders(b: Breakable) -> Array:
	var out := []
	for w: Wizard in court.wizards:
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not w.f.alive or not is_instance_valid(w.f.torso):
			continue
		var at := w.f.torso.global_position
		for off: Vector3 in [Vector3.ZERO, Vector3(0.14, 0, 0), Vector3(-0.14, 0, 0), Vector3(0, 0, 0.14), Vector3(0, 0, -0.14)]:
			if ray(at + off, at + off + Vector3.DOWN * 1.3 * w.f.S, WORLD).get("collider") == b:
				out.append(w.f)
				break
	return out


## What lay on it, asleep: it wakes, rides as far as it can, and slides off.
func _wake(h: Held) -> void:
	var inv := h.b.global_transform.affine_inverse()
	var over := AABB(h.box.position + UP * h.box.size.y * 0.5, h.box.size * Vector3(1, 0.5, 1) + UP * 0.6).grow(0.02)
	for p: Variant in Breakable.pieces:
		if is_instance_valid(p) and p is Breakable.Piece and p.is_inside_tree() and p.freeze and over.has_point(inv * (p as Node3D).global_position):
			p.freeze = false
			p.still = 0.0
			p.age = 0.0
			p.sleeping = false
			p.set_physics_process(true)


## Its small things come off, one a call (the cup, the saucer, a book): an ordinary light blow at its top, so the wire carries it,
## and it costs it nothing. False: nothing small is left on it.
func shed(h: Held, way := UP) -> bool:
	if not h.alive() or not h.b.has_method(&"loose_left") or not h.b.call(&"loose_left"):
		return false
	var hp := h.b.hp
	var owner_ := h.by
	h.by = null      # (its own shaking: nothing for the owner to answer)
	h.b.hp = maxf(hp, 60.0)
	h.b.struck(h.middle() + h.b.global_basis.y * h.tall * 0.3, 7.5, way)
	h.by = owner_
	if h.alive():
		h.b.hp = hp
		# (It leaves with the speed that place of the thing had, off its face.)
		var mess: Node3D = h.b.call(&"fresh_mess")
		if mess != null and not mess.bodies.is_empty() and is_instance_valid(mess.bodies.back().p):
			var p: RigidBody3D = mess.bodies.back().p
			p.linear_velocity += (h.v + h.w.cross(p.global_position - h.middle())).limit_length(float(cfg().shed_mps)) + h.b.global_basis.y.normalized()
	return true


# ------------------------------------------------------------------------------------------------ room

func ray(a: Vector3, b: Vector3, mask: int, skip: Array[RID] = []) -> Dictionary:
	return court.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask, skip))


## What its own solids touch at `at`: [{collider, rid, shape, at, q}]. `lift`: asked so much higher (it rests on the floor).
func touching(h: Held, at: Transform3D, mask: int, skip: Array[RID], most := 24, lift := 0.0) -> Array:
	var out := []
	var space := court.get_world_3d().direct_space_state
	for spec: Array in h.shapes:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = spec[0]
		q.transform = at * (spec[1] as Transform3D)
		q.transform.origin.y += lift
		q.collision_mask = mask
		q.exclude = skip
		for r: Dictionary in space.intersect_shape(q, most):
			if r.get("collider") is CollisionObject3D:
				r.at = q.transform.origin
				r.q = q
				out.append(r)
		if out.size() >= most:
			break
	return out


func skips(h: Held) -> Array[RID]:
	var out: Array[RID] = [h.b.get_rid()]
	for f: Variant in h.riders:
		if is_instance_valid(f):
			for part: VoxelPart in f.parts:
				if is_instance_valid(part):
					out.append(part.get_rid())
	return out


## Nothing solid and nobody is where it would be.
func clear(h: Held, at: Transform3D, mask := WORLD | BODY) -> bool:
	return touching(h, at, mask, [h.b.get_rid()], 1, 0.03).is_empty()


## How far it can go up before it meets something, at most `up`.
func room_above(h: Held, up: float) -> float:
	var best := 0.0
	for k in range(1, 7):
		var high := up * k / 6.0
		if not touching(h, h.b.global_transform.translated(UP * high), WORLD, [h.b.get_rid()], 1).is_empty():
			break
		best = high
	return best


## How high its frame's origin is over the floor when it rests there turned by `q`.
func height(h: Held, q: Basis) -> float:
	var low := INF
	for p: Vector3 in h.points:
		low = minf(low, (q * p).y)
	return -low


## The pose in which it rests on the floor with its middle over `over`, turned by `q`. An origin of INF: no floor.
func resting(h: Held, q: Basis, over: Vector3) -> Transform3D:
	var hit := ray(Vector3(over.x, over.y + 0.3, over.z), Vector3(over.x, over.y - 8.0, over.z), WORLD, [h.b.get_rid()])
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return Transform3D(q, Vector3.INF)
	var off := q * h.mid
	return Transform3D(q, Vector3(over.x - off.x, (hit.position as Vector3).y + height(h, q), over.z - off.z))


## The nearest way it can lie still from how it is turned now: on its feet, its face, its back or a side.
static func settled(q: Basis) -> Basis:
	q = q.orthonormalized()
	var best := 0
	for i in 3:
		if absf(q[i].y) > absf(q[best].y):
			best = i
	var from: Vector3 = q[best]
	var to := UP * signf(from.y)
	var axis := from.cross(to)
	return q if axis.length() < 0.0001 else Basis(axis.normalized(), from.angle_to(to)) * q


## A free resting place at or near `over`, lying as `q`: here, else the nearest of three rings round it. INF origin: none.
func place(h: Held, q: Basis, over: Vector3, reach := -1.0) -> Transform3D:
	if reach < 0.0:
		reach = float(cfg().place_m)
	for ring in 4:
		for k in (1 if ring == 0 else 10):
			var off := Vector3(cos(TAU * k / 10.0), 0, sin(TAU * k / 10.0)) * reach * ring / 3.0
			var at := resting(h, q, over + off)
			if at.origin.is_finite() and absf(at.origin.y - over.y) < 3.0 and clear(h, at) \
					and (ring == 0 or ray(over + UP * 0.2, over + off + UP * 0.2, WORLD, [h.b.get_rid()]).is_empty()):
				return at
	return Transform3D(q, Vector3.INF)


# ------------------------------------------------------------------------------------------------ moving it

## ONE STEP. It goes to `at`, unless something solid bars it there: then it stays and `h.stuck` counts. What it meets comes back:
## {man: Fighter, parts: [VoxelPart], spot, wall: {collider, ...}, at}. A man never stops it: what it does to him is the spell's
## word (`strike`), once a man (`h.hit`). `move`: the same without asking; its owner has looked for himself (CoinSpin.bar).
func carry(h: Held, at: Transform3D) -> Dictionary:
	var out := meets(h, at)
	var dt := get_physics_process_delta_time()
	if out.has("wall"):
		# (What it stood against may touch it still, as long as it does not go into it.)
		var go := at * h.mid - h.middle()
		if h.near.has((out.wall.collider as CollisionObject3D).get_rid()) and go.normalized().dot((contact(out.wall) - h.middle()).normalized()) < 0.5:
			out.erase("wall")
	if out.has("wall"):
		h.stuck += dt
		h.v = Vector3.ZERO
		h.w = Vector3.ZERO
		return out
	h.stuck = 0.0
	move(h, at)
	return out


func move(h: Held, at: Transform3D) -> void:
	var dt := get_physics_process_delta_time()
	var was := h.b.global_transform
	h.v = (at * h.mid - was * h.mid) / dt
	var turn := (at.basis.orthonormalized() * was.basis.orthonormalized().inverse()).get_rotation_quaternion()
	h.w = turn.get_axis() * turn.get_angle() / dt if turn.get_angle() > 0.00001 else Vector3.ZERO
	h.b.global_transform = at
	_tipped(h.b)


## The candle on a table that stands on its edge goes out, and its light with it.
static func _tipped(b: Breakable) -> void:
	if b.global_basis.orthonormalized().y.y > 0.6:
		return
	var lamp := b.get_node_or_null(^"Lamp") as Light3D
	if lamp != null and not lamp.has_meta(&"out"):
		lamp.set_meta(&"out", true)
		var out := lamp.create_tween()
		out.tween_property(lamp, "light_energy", 0.0, 0.25)
		out.tween_callback(lamp.queue_free)


## What is in its way at `at`, without moving it.
func meets(h: Held, at: Transform3D, men_only := false) -> Dictionary:
	var out := {}
	var man: Fighter = null
	var parts := []
	for r: Dictionary in touching(h, at, BODY if men_only else WORLD | BODY, skips(h), 24, 0.03):
		var part := r.collider as VoxelPart
		if part == null:
			if not out.has("wall") or rank(r.collider) > rank(out.wall.collider):
				out.wall = r
			continue
		part = part.host_part(int(r.shape))
		if not is_instance_valid(part) or part.severed or part.missing or not part.fighter is Fighter or not part.fighter.alive:
			continue
		if man == null or (h.hit.has(man.get_instance_id()) and not h.hit.has(part.fighter.get_instance_id())):
			man = part.fighter
			parts.clear()
		if part.fighter == man and not parts.has(part):
			parts.append(part)
	if man != null:
		# The part its middle comes to most squarely; the trunk before a hand.
		var line := at * h.mid
		var off := func(p: VoxelPart) -> float: return (p.global_position - line).slide(UP).length() + (0.0 if p == man.torso else 0.12)
		parts.sort_custom(func(a: VoxelPart, z: VoxelPart) -> bool: return off.call(a) < off.call(z))
		out.man = man
		out.parts = parts
	return out


static func rank(thing: Object) -> int:
	return 2 if thing is Breakable and not (thing as Breakable).masonry else (1 if thing is AcademyWard else 0)


## It is thrown: a plain arc with this speed and turn, which the mover flies. It strikes the first man it meets (`strike`, unless
## `o.men` is false) and breaks on the first hard thing; slower than `stand_mps` it comes to rest instead. `o.free`: it is anybody's.
func hurl(h: Held, v: Vector3, w := Vector3.ZERO, o := {}) -> void:
	_state(h, THROWN)
	h.v = v
	h.w = w
	h.loose = bool(o.get("free", false))
	h.set_meta(&"how", o)
	h.riders = riders(h.b)
	h.near.clear()
	for r: Dictionary in touching(h, h.b.global_transform, WORLD, [h.b.get_rid()], 8):
		h.near.append((r.collider as CollisionObject3D).get_rid())
	solid(h, false)


## It comes down where it is and lies there, whole: as `q` if it is given, else the way it is nearest to. Where there is no room for
## it, it breaks. It is solid, and the map's again, when it lies.
func lay(h: Held, q := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)) -> void:
	if h.state in [FALL, LIES]:
		return
	var to := settled(h.b.global_basis) if q.x == Vector3.ZERO else q.orthonormalized()
	var at := place(h, to, h.middle())
	_state(h, FALL)
	h.c0 = h.b.global_position
	h.q0 = h.b.global_basis.orthonormalized().get_rotation_quaternion()
	h.goal = at
	var high := h.c0.y - at.origin.y if at.origin.is_finite() else 0.0
	h.secs = maxf(sqrt(maxf(0.0, high) / 4.9), 0.16 * h.q0.angle_to(to.get_rotation_quaternion()) + 0.05)
	h.riders = []
	if high > 0.3:
		solid(h, false)
	if not at.origin.is_finite():
		burst(h, h.middle(), Vector3.DOWN, 3.0, "no room")


## It stands still at `at` and is solid from this step on.
func put_down(h: Held, at: Transform3D) -> void:
	h.b.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	h.b.collision_layer = WORLD
	PhysicsServer3D.body_set_mode(h.b.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)


## At rest at `at`: the map's own thing again, or the spell's own with its time running.
func rest(h: Held, at: Transform3D, quiet := false) -> void:
	put_down(h, at)
	h.b.hp = maxf(h.b.hp, minf(h.hp, h.b.hp_max))
	h.b.set_meta(&"whole_at", h.b.global_transform)
	h.v = Vector3.ZERO
	h.w = Vector3.ZERO
	h.row.lies = h.b.global_transform
	_tell(h, "lay")
	if h.b.is_in_group(Furniture.GROUP) and h.b.has_meta(&"stands_on"):
		Furnish._stands_on(court, h.b.global_position + UP * 0.02, h.b)
	if not quiet:
		Sfx.play("thud", h.b.global_position, clampf(h.kg / 40.0, 0.35, 1.0))
	_state(h, LIES)
	_done(h, "lies")
	if h.own:
		held[h.b.get_instance_id()] = h   # (until it wears out)
		h.loose = true


func _state(h: Held, s: int) -> void:
	h.state = s
	h.t = 0.0


## Nobody holds it any more.
func forget(h: Held) -> void:
	held.erase(held.find_key(h))
	if is_instance_valid(h.b) and h.b.has_meta(HOLD) and h.b.get_meta(HOLD) == h:
		h.b.remove_meta(HOLD)


## Its owner's hand is off it for good. (`met`: what became of it.)
func _done(h: Held, met: String) -> void:
	if h.row.get("met", "") == "":
		h.row.met = met
	forget(h)
	ended.emit(h, met)
	if is_instance_valid(h.by) and h.by.has_method(&"whole_ended"):
		h.by.call(&"whole_ended", h, met)


## It keeps its look and its weight but is `k` times as large (a lens, a size spell). Asked step by step it grows before the eye;
## 1 gives it back. False: no room for it at that size.
func grow(h: Held, k: float) -> bool:
	k = clampf(k, 0.4, float(cfg().grow_max))
	if is_equal_approx(k, h.size):
		return true
	var by := k / h.size
	var shapes := []
	for spec: Array in h.shapes:
		var x: Transform3D = spec[1]
		shapes.append([_scaled(spec[0], by), Transform3D(x.basis, x.origin * by)])
	var was := h.shapes
	h.shapes = shapes
	if by > 1.0 and not touching(h, h.b.global_transform, WORLD, [h.b.get_rid()], 1, 0.03).is_empty():
		h.shapes = was
		return false
	for i in h.points.size():
		h.points[i] *= by
	h.box = AABB(h.box.position * by, h.box.size * by)
	h.mid *= by
	h.tall *= by
	h.kg *= by * by
	for n: Node in h.b.get_children():
		if n is CollisionShape3D and n.shape != null:
			n.shape = _scaled(n.shape, by)
			n.position *= by
		elif n is Node3D and (n == h.b.visual or n == h.b._root):
			n.scale *= by
	h.size = k
	h.b.set_meta(&"whole_size", k)
	return true


static func _scaled(s: Shape3D, k: float) -> Shape3D:
	var out := s.duplicate() as Shape3D
	if out is BoxShape3D:
		out.size *= k
	elif out is ConvexPolygonShape3D:
		var pts := PackedVector3Array()
		for p: Vector3 in (s as ConvexPolygonShape3D).points:
			pts.append(p * k)
		out.points = pts
	elif out is SphereShape3D:
		out.radius *= k
	elif out is CylinderShape3D or out is CapsuleShape3D:
		out.radius *= k
		out.height *= k
	return out


# ------------------------------------------------------------------------------------------------ each step

func _physics_process(dt: float) -> void:
	_tick += 1
	_harden(dt)
	_raise(dt)
	for h: Held in held.values():
		if not h.alive():
			_done(h, "shot")
			continue
		h.t += dt
		h.age += dt
		if not _host():
			continue
		if h.state == HELD and (not is_instance_valid(h.by) or (h.by is Node and (h.by as Node).is_queued_for_deletion())):
			h.by = null
			h.row.why = "left"
			lay(h)
			continue
		match h.state:
			THROWN:
				_fly(h, dt)
			FALL:
				_fall(h, dt)
			LIES:
				if h.t > float(cfg().own_s):
					_wear_out(h)
					continue
		if h.state != LIES and not h.mute and _tick % int(cfg().tell_every) == 0:
			_tell(h, "at")
	_draw_guest(dt)


func _fly(h: Held, dt: float) -> void:
	var v := h.v + Vector3.DOWN * 9.8 * dt
	var w := h.w
	var q := h.b.global_basis.orthonormalized()
	if w.length() > 0.001:
		q = Basis(w.normalized(), w.length() * dt) * q
	var mid := h.middle() + (h.v + v) * 0.5 * dt
	var at := Transform3D(q, mid - q * h.mid)
	var how: Dictionary = h.get_meta(&"how")
	var met := meets(h, at)
	h.b.global_transform = at
	h.v = v
	h.w = w
	if met.has("man") and how.get("men", true) and not h.hit.has((met.man as Fighter).get_instance_id()):
		var way := v.normalized()
		var on := spot(met.parts[0], way)
		strike(h, met.man, met.parts, on, way, v.length())
		burst(h, on, way, v.length(), "man")
		return
	if met.has("wall") and not (h.t < 0.12 and h.near.has((met.wall.collider as CollisionObject3D).get_rid())):
		if v.length() < float(cfg().stand_mps):
			lay(h)
			return
		crash(h, met.wall, v)
		return
	if h.t > float(cfg().fly_s) or mid.y < -3.0:
		burst(h, mid, v.normalized(), v.length(), "air")


func _fall(h: Held, dt: float) -> void:
	var u := clampf(h.t / h.secs, 0.0, 1.0)
	var at := Transform3D(Basis(h.q0.slerp(h.goal.basis.get_rotation_quaternion(), u * u)), h.c0.lerp(h.goal.origin, u * u))
	var met := meets(h, at, true)
	var drop := h.c0.y - h.goal.origin.y
	if met.has("man"):
		var mps := maxf(1.5, 9.8 * h.t if drop > 0.3 else 1.5)
		var on := spot(met.parts[0], Vector3.DOWN)
		if drop > 0.6:
			strike(h, met.man, met.parts, on, Vector3.DOWN, mps)
			burst(h, on, Vector3.DOWN, mps, "man")
			return
		# A hand's breadth: he is moved aside, and it waits for him.
		nudge(met.man, ((met.man as Fighter).torso.global_position - h.middle()).slide(UP).normalized(), 2.4)
		h.t -= dt
		h.stuck += dt
		if h.stuck > 0.6:
			burst(h, on, Vector3.DOWN, 3.0, "man")
		return
	h.b.global_transform = at
	if u >= 1.0:
		if drop > 0.5:
			var hp := h.b.hp
			h.b.hp = maxf(hp, 60.0)
			h.b.struck(h.b.global_position + UP * h.tall * 0.8, float(cfg().land_J), Vector3.DOWN)
			if not h.alive():
				return
			h.b.hp = hp
		rest(h, h.goal)


## Nobody keeps it: what a spell brought comes apart into its boards, with no more noise than that.
func _wear_out(h: Held) -> void:
	h.row.why = "worn"
	held.erase(held.find_key(h))
	h.b.hp = minf(h.b.hp, 20.0)
	h.b.struck(h.b.global_transform * h.mid, 20.0, Vector3.DOWN)


# ------------------------------------------------------------------------------------------------ what it does

## It comes apart against `wall` at the speed `v`; another standing thing there takes a share (once, no chain).
func crash(h: Held, wall: Dictionary, v: Vector3) -> void:
	var on := contact(wall)
	var thing: Object = wall.collider
	if thing is Breakable and not (thing as Breakable).masonry and not (thing as Breakable).broken and not thing.has_meta(&"chain_struck"):
		thing.set_meta(&"chain_struck", true)
		h.b.set_meta(&"chain_struck", true)
		burst(h, on, v.normalized(), v.length(), "prop")
		(thing as Breakable).struck(on, Tuning.f("party.furniture_chain_max_J"), v.normalized())
		return
	burst(h, on, v.normalized(), v.length(), "ward" if thing is AcademyWard else "stone")


## It strikes another thing and goes on: that one takes up to `J` N s. True: it broke.
func knock(h: Held, thing: Object, at: Vector3, way: Vector3, J: float) -> bool:
	if not thing is Breakable or (thing as Breakable).masonry or (thing as Breakable).broken or h.hit.has(thing.get_instance_id()):
		return false
	h.hit[thing.get_instance_id()] = h.age
	(thing as Breakable).struck(at, minf(J, Tuning.f("party.furniture_chain_max_J")), way)
	return not is_instance_valid(thing) or (thing as Breakable).broken


## It breaks, and it is seen: from the true contact, its boards flying on the way it went.
func burst(h: Held, at: Vector3, way: Vector3, mps: float, met: String) -> void:
	var c := cfg()
	if not h.alive():
		return
	h.row.met = met
	h.row.s = h.age
	h.row.at = at
	_tell(h, "at")
	if is_instance_valid(h.by) and h.by.has_method(&"whole_breaks"):
		h.by.call(&"whole_breaks", h, met)
	if is_instance_valid(court.knock):
		court.knock.smashed.emit("wood", at, way, clampf(mps * float(c.show_k), 5.0, 10.5))
	var J: Array = c.self_J
	h.b.hp = minf(h.b.hp, 20.0)
	h.b.remove_meta(HOLD)   # (this blow is nobody's to answer)
	var k := h.size
	h.b.struck(at, clampf(float(J[0]) * h.kg * mps, float(J[1]), float(J[2])), way)
	# (The pieces pass the man it broke on for a moment: he falls, they fly.)
	if h.b.has_method(&"fresh_mess"):
		var mess: Variant = h.b.call(&"fresh_mess")
		if is_instance_valid(mess):
			for row: Dictionary in mess.bodies:
				if is_instance_valid(row.p) and row.p.collision_mask & BODY:
					row.p.collision_mask &= ~BODY
					_soft.append({"s": float(c.pass_s), "piece": row.p.get_instance_id()})
				if is_instance_valid(row.p) and k != 1.0:
					_big(row.p, k)
	_done(h, met)


static func _big(p: RigidBody3D, k: float) -> void:
	for n: Node in p.get_children():
		if n is CollisionShape3D and n.shape != null:
			n.shape = _scaled(n.shape, k)
			n.position *= k
		elif n is Node3D:
			n.scale *= k
			n.position *= k


## ONE MAN A THING. He falls as from any knockdown and is hurt where it met him, by wood's own wound: voxels, torn robe, slivers;
## it takes no part off and never kills. `o`: {v: the speed he leaves with (else by its weight and speed), wound: 0 to 1, stagger:
## he keeps his feet, from: the way it came, which a Ward faces}. Its caster is no exception unless the spell leaves him out. Returns what he did: felled, ward, guarded, untouched.
func strike(h: Held, f: Fighter, parts: Array, at: Vector3, way: Vector3, mps: float, o := {}) -> String:
	var c := cfg()
	var kn: Knockback = court.knock
	h.hit[f.get_instance_id()] = h.age
	h.row.man = f.slot
	h.row.part = String((parts[0] as VoxelPart).part_name)
	h.row.in_mps = mps
	if not _host() or court.rules.over or f.untouchable or (is_instance_valid(duel) and not f is Creature and Rules.shielded(duel, f.slot)):
		h.row.answer = "untouched"
		return "untouched"
	var dv: Array = c.push_dv
	var mass := Knockback.body_mass(f)
	var P := mass * lerpf(float(dv[0]), float(dv[1]), clampf(h.kg * mps / 500.0, 0.0, 1.0))
	var flat := (way.slide(UP).normalized() + UP * 0.25).normalized()
	if o.has("v"):
		P = mass * (o.v as Vector3).length()
		flat = (o.v as Vector3).normalized()
	if f is Creature:
		(f as Creature).chip(at, way, minf(float(c.wound_J), 3.0 * mps), "", "", Vector3.ZERO, false, false, false)
		CreatureKnock.receive(kn, null, f as Creature, parts[0], P, flat, at, false, at)
		return "felled"
	if DuelWard.covers(f, o.get("from", way)):
		DuelWard.take(f, float(o.get("ward", c.ward_cost)), at, String(o.get("school", "telekinesis")))
		Knockback._push(kn, f, P * 0.5, flat, Vector3.ZERO, parts[0], at, false, null, true)
		h.row.answer = "ward"
		return "ward"
	if is_instance_valid(duel):
		duel.credit(f.slot, h.slot)
	if o.get("stagger", false):
		nudge(f, flat.slide(UP).normalized(), (o.get("v", flat * 1.4) as Vector3).length())
		_soft.append({"s": 0.015, "who": f.get_instance_id(), "part": parts[0].get_instance_id(), "way": way, "mps": mps * float(o.get("wound", 1.0))})
		h.row.answer = "stagger"
		return "stagger"
	var again := Knockback.guarded(f)
	Knockback._push(kn, f, P, flat, Vector3.ZERO, parts[0], at, false, null)
	if again:
		h.row.answer = "guarded"   # (down, or up a moment ago: a nudge, no second wound)
		return "guarded"
	if o.has("v"):
		# (The law of a push is soft at the top; a thing that carries a man off gives him its own speed, every part of him alike.)
		if f.state != "down":
			f.fall(float(Tuning.arr("knockback.down_s")[1]), true)
		var more: Vector3 = (o.v as Vector3).limit_length(float(c.slap_max)) - _now(f)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(p.mass * more)
				p.continuous_cd = true
	h.row.felled = f.state != "stand"
	var flight: Dictionary = kn.flights.get(f.get_instance_id(), {})
	if not flight.is_empty():
		if is_instance_valid(h.b):
			(flight.get_or_add("struck", {}) as Dictionary)[h.b.get_instance_id()] = true   # (he does not break it in leaving it)
		flight.heave = true   # (what he falls against spares a bad leg as an aimed throw's crash does: CrashWounds)
		if o.has("v"):
			flight.thrower = h.slot      # (what stands in his way breaks under him, and it is this seat's doing)
			flight.launch = o.v
	for e: Dictionary in _felled.duplicate():
		if is_same(e.f, f):
			_solid_again(e.fl)
			_felled.erase(e)
	_felled.append({"f": f, "fl": {"smash": {}, "age": 0.0, "t": 1.0}})
	# (Not in the step in which the thing bursts, nor two in one drawn frame.)
	var k := float(o.get("wound", 1.0))
	if k > 0.0:
		_soft.append({"s": 0.015, "who": f.get_instance_id(), "part": parts[0].get_instance_id(), "way": way, "mps": mps * k})
		if parts.size() > 1:
			_soft.append({"s": 0.055, "who": f.get_instance_id(), "part": parts[1].get_instance_id(), "way": way, "mps": mps * 0.75 * k})
	return "felled"


## How fast his middle goes, the blows of this very step counted (a part's own `linear_velocity` is a step old).
static func _now(f: Fighter) -> Vector3:
	var sum := Vector3.ZERO
	var kg := 0.0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze and p.is_inside_tree():
			sum += p.mass * PhysicsServer3D.body_get_direct_state(p.get_rid()).linear_velocity
			kg += p.mass
	return sum / maxf(kg, 0.1)


## He is moved over the floor toward `way` at `mps` and keeps his feet.
func nudge(f: Fighter, way: Vector3, mps: float) -> void:
	var now := Knockback.com_velocity(f).dot(way)
	if f is Creature or now >= mps or way == Vector3.ZERO:
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(way * p.mass * (mps - now))
	f.reel_v = way * mps
	f.reel_s = maxf(f.reel_s, 0.12)
	f.reel_t = maxf(f.reel_t, 0.12)


## Where it met that wall: between the two, as the engine's own contact says.
func contact(r: Dictionary) -> Vector3:
	var pairs := court.get_world_3d().direct_space_state.collide_shape(r.q, 4)
	return (pairs[0] + pairs[1]) * 0.5 if pairs.size() >= 2 else r.at


## The side of that part it came from.
static func spot(part: VoxelPart, way: Vector3) -> Vector3:
	var to := part.global_position
	var q := PhysicsRayQueryParameters3D.create(to - way * 0.7, to + way * 0.1, BODY)
	var past: Array[RID] = []
	for i in 4:
		var hit := part.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		if hit.collider == part or (hit.collider is VoxelPart and (hit.collider as VoxelPart).host_part(int(hit.shape)) == part):
			return hit.position
		past.append(hit.rid)
		q.exclude = past
	return to


## The wood's own wound at that spot (CrashWounds): its bill is kept under wound_J, and a head or a trunk that is bad already is
## only marked, so that no number of tables kills.
func _hurt(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, mps: float) -> void:
	if not f.alive:
		return
	var c := cfg()
	var crash_ := court.knock.crash
	var law: Dictionary = Tuning.value("knockback.crash")
	var share := float(law.crash_share) * float(law.wound_share)
	var sp := mps
	if part.function() < float(c.spare_below) or String(part.part_name).left(4) in ["thig", "shin"] and f.leg_func(String(part.part_name).right(1)) < float(c.spare_leg):
		sp = float(law.matter.wood.skin_mps)
	var flow := f.parts.map(func(p: VoxelPart) -> Vector2: return Vector2(p.bleed, p.artery) if is_instance_valid(p) else Vector2.ZERO)
	crash_._wound(f, part, {"speed": sp, "kind": "wood", "thing": 0, "at": part.global_transform.affine_inverse() * at,
		"n": (part.global_basis.inverse() * way).normalized()}, {"budget": float(c.wound_J) / share})
	# (It is open and red, and closes: he does not bleed to death of furniture.)
	var more := float(c.bleed) if f.blood > 50.0 else 0.0
	for i in mini(flow.size(), f.parts.size()):
		var p: VoxelPart = f.parts[i]
		if is_instance_valid(p):
			p.bleed = minf(p.bleed, flow[i].x + more)
			p.artery = minf(p.artery, flow[i].y)


## Nobody lies helpless longer than after an aimed throw, whatever he lies in.
func _raise(dt: float) -> void:
	for e: Dictionary in _felled.duplicate():
		var f: Variant = e.f
		e.fl.age += dt
		if not Knockback._tracked_body(f) or not f.alive or e.fl.age > float(Smash.cfg().help_s) and f.state == "stand" or float(e.fl.smash.get("tall", 0.0)) > 0.5:
			_solid_again(e.fl)
			_felled.erase(e)
			continue
		if not court.knock.flights.get(f.get_instance_id(), {}).has("smash"):
			Smash.up(f, e.fl, dt)
			_free(f, e.fl, dt)


## Wedged where his own legs and Smash.up do not get him out (under a board, in the hole of a wall): he is drawn up and towards
## the middle of the court, and what holds him lets him by, until he stands in the open.
func _free(f: Fighter, fl: Dictionary, dt: float) -> void:
	if float(fl.age) < float(cfg().free_s) or f.state == "stand" or not f.can_stand() or f.limp:
		return
	var by: Array = fl.get_or_add("by", [])
	var at := f.torso.global_position
	var v := -at.slide(UP).normalized() * 2.0 + UP * clampf((f.ground_level + 1.2 * f.S - at.y) * 8.0, -1.0, 2.6)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or not p.is_inside_tree():
			continue
		p.linear_velocity += (v - p.linear_velocity) * minf(1.0, dt * 20.0)
		var st := PhysicsServer3D.body_get_direct_state(p.get_rid())
		for i in (st.get_contact_count() if st != null else 0):
			var o := st.get_contact_collider_object(i) as PhysicsBody3D
			if o != null and not o is VoxelPart and st.get_contact_local_normal(i).y < 0.6 and not by.has([p, o]):
				p.add_collision_exception_with(o)
				by.append([p, o])
	if f.state == "down":
		f.help_up()
		f.down_timer = minf(f.down_timer, 0.02)
		return
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = SphereShape3D.new()
	(q.shape as SphereShape3D).radius = 0.24 * f.S
	q.transform.origin = at
	q.collision_mask = WORLD
	if at.y > f.ground_level + 0.8 * f.S and f.torso.global_basis.y.y > 0.5 and f.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		f.set_standing(true)
		f.rise_stall = 0.0


static func _solid_again(fl: Dictionary) -> void:
	for pair: Array in fl.get("by", []):
		if is_instance_valid(pair[0]) and is_instance_valid(pair[1]):
			(pair[0] as VoxelPart).remove_collision_exception_with(pair[1])
	fl.erase("by")


func _harden(dt: float) -> void:
	for e: Dictionary in _soft.duplicate():
		e.s = float(e.s) - dt
		if float(e.s) > 0.0:
			continue
		_soft.erase(e)
		if e.has("piece"):
			var p := instance_from_id(e.piece) as RigidBody3D
			if p != null:
				p.collision_mask |= BODY
			continue
		var f := instance_from_id(e.who) as Fighter
		var part := instance_from_id(e.part) as VoxelPart
		if f != null and part != null and f.alive and not part.severed and not part.missing:
			_hurt(f, part, spot(part, e.way), e.way, e.mps)


## A blow on a thing somebody holds (Breakable.struck asks): the owner may answer it (`whole_struck` -> what is left of it, N s).
func takes_blow(h: Held, at: Vector3, J: float, way: Vector3) -> float:
	if h.state != LIES and is_instance_valid(h.by) and h.by.has_method(&"whole_struck"):
		return float(h.by.call(&"whole_struck", h, at, J, way))
	return J


# ------------------------------------------------------------------------------------------------ the wire

func _tell(h: Held, op: String) -> void:
	if h.mute or not _host() or not is_instance_valid(h.b):
		return
	var x := h.b.global_transform
	told.emit(op, h.b, [x.origin, x.basis.orthonormalized().get_rotation_quaternion(), h.b.collision_layer == WORLD])


## What a guest who was away has to be told: every thing that lies elsewhere than the map put it, every thing a spell brought.
func rows() -> Array:
	var out := []
	for b: Breakable in Breakable.all:
		if not court.is_ancestor_of(b) or b.broken:
			continue
		if b.has_meta(OWN):
			out.append(["new", b, [b.get(&"style"), b.get_meta(OWN), b.global_position, 0.0]])
		if b.has_meta(OWN) or b.has_meta(&"whole_at") or held.has(b.get_instance_id()):
			var h: Held = held.get(b.get_instance_id())
			if h != null and h.mute:
				continue
			out.append(["lay" if h == null or h.state == LIES else "take", b, [b.global_position, b.global_basis.orthonormalized().get_rotation_quaternion(), true]])
	return out


static func row_ok(op: String, d: Array) -> bool:
	if op == "new":
		return d.size() == 4 and d[0] is String and d[0] in KINDS and d[1] is int and d[1] > 0 and d[1] < 100000 and _near(d[2]) and d[3] is float and is_finite(d[3])
	return op in OPS and d.size() == 3 and _near(d[0]) and d[1] is Quaternion and (d[1] as Quaternion).is_normalized() and d[2] is bool


static func _near(v: Variant) -> bool:
	return v is Vector3 and v.is_finite() and v.length() < 200.0


## A guest: the host's word. "new" gives back the thing it made.
func receive(op: String, b: Breakable, d: Array) -> Breakable:
	if op == "new":
		return _made(d[0], d[2], d[3], d[1])
	if not is_instance_valid(b) or b.broken:
		return b
	var id := b.get_instance_id()
	var to := Transform3D(Basis(d[1] as Quaternion), d[0])
	var h: Held = held.get(id)
	if h == null and op != "lay":
		h = Held.new()
		h.b = b
		measure(h)
		h.mute = true
		adopt(h)
	b.collision_layer = WORLD if d[2] or op == "lay" else Breakable.LAYER_RUBBLE
	match op:
		"lay":
			_guest.erase(id)
			b.global_transform = to
			b.collision_layer = WORLD
			PhysicsServer3D.body_set_mode(b.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
			if h != null:
				_done(h, "lies")
		_:
			_guest[id] = {"from": b.global_transform, "to": to, "t": 0.0}
	return b


func _draw_guest(dt: float) -> void:
	for id: int in _guest.keys():
		var b := instance_from_id(id) as Breakable
		if b == null or b.broken:
			_guest.erase(id)
			continue
		var g: Dictionary = _guest[id]
		g.t = float(g.t) + dt
		b.global_transform = (g.from as Transform3D).interpolate_with(g.to, clampf(float(g.t) * 120.0 / float(cfg().tell_every), 0.0, 1.0))
		_tipped(b)
