extends RefCounted
## HE SMASHES INTO THINGS (Guy, 31 Dec: "I want them to smash EVEN HARDER into things with the telekinesis"). The aimed throw
## of the social rooms (PartyThrow.eligible) and nothing else: every number is party.smash, every hook in Knockback asks for
## the flight's own "smash" record, which only such a throw has.
##   the snap   he hangs, is drawn back a hand's breadth against the way he is about to go (wind), and is away at once at
##              throw_mps, by the Bolt's own strength: a light toss stays a light toss.
##   the thing  furniture bursts by the speed (FurnitureMess.fling) and leaves him `carry` of what he had into it: he flies
##              on, turning, into the next thing.
##   the stone  answers: a wall's block loses chunks where he struck it and its neighbours chip (never a hole at the first blow:
##              `blow`), cracks spread, he sticks to it for an instant and slides off. What is slighter than a wall (a column,
##              a rail, a statue, a bell's frame) takes the whole blow, and if it goes he flies on through it, slower.
##   the floor  he ploughs over it: dust, chips and a cracked line as long as he slides (`plough`).
##   his body   what met nothing yet whips on past what did (`whip`); hat and scraps go on the way he came.
## The host decides; a guest draws the same from the same cues ("slam", "smash": DuelWorld). Nothing here draws a random number.
const Rules := preload("res://scripts/duel/party_rules.gd")
const CrashWounds := preload("res://scripts/spells/crash_wounds.gd")
const KINDS := ["wood", "stone", "metal", "ward", "floor", "snap"]


static func cfg() -> Dictionary:
	return Tuning.value("party.smash")


## He is on the flight of an aimed throw, or lies where it left him: the stone that comes down on him now is what the throw
## knocked over. It hurts him as ever and never takes his legs for good (SpellHits: "wreck"), as the crash itself (CrashWounds).
static func thrown(f: Fighter) -> bool:
	var m := DuelMatch.current
	return is_instance_valid(m) and is_instance_valid(m.court) and is_instance_valid(m.court.knock) and m.court.knock.flights.get(f.get_instance_id(), {}).has("smash")


static func on() -> bool:
	return bool(cfg().on)


## How hard a crash at `mps` is: 0 as fast as a throw used to be at most, 1 at the hardest throw.
static func hard(mps: float) -> float:
	var r: Array = cfg().hard_mps
	return clampf((mps - float(r[0])) / (float(r[1]) - float(r[0])), 0.0, 1.0)


## The throw's speed by the push the Bolt was worth (m/s).
static func speed(strength: float) -> float:
	var r: Array = cfg().throw_mps
	return clampf(float(r[0]) + float(r[1]) * strength, float(r[2]), float(r[3]))


static func most() -> float:
	return float((cfg().throw_mps as Array)[3])


## The Telekinesis Bolt that holds him to throw him (or a late piece of it) is this blow: for him who is thrown, Bolt and throw are
## one spell, and no throw leaves a man unable to stand or without a part (SpellHits.apply; party.smash grip_spares).
static func grips(ev: HitEvent, f: Fighter) -> bool:
	var k := Knockback.current
	if ev.school != "telekinesis" or not is_instance_valid(k) or k.grips.is_empty() or not on() or not bool(cfg().grip_spares):
		return false
	return k.grips.any(func(g: Dictionary) -> bool: return is_same(g.f, f) and int(g.get("thrower", -1)) == ev.caster_id)


## Before a blow of a throw (the Bolt that grips, the crash, the floor, what falls on him) and after it: it hurts as ever, but his spine
## carries what it did (Fighter.cord_mark, cord_back: for good, not only until the next scratch there), and his pelvis breaks only
## while his legs are good enough to carry him with it broken.
## `h`, the blow on `part`, goes on the throw's bill as well (`toll`).
static func mark(f: Fighter, part: VoxelPart = null, h := {}) -> Array:
	var kept := [f.cord_mark(), f.pelvis_f]
	if part != null:
		kept.append(_state(f))
		if part == f.torso or part == f.head:
			h["toll"] = {"hp": maxf(0.0, float(cfg().toll.hp) - float(toll(f).hp[part == f.head])),
				"vox": maxi(0, roundi(float(cfg().toll.share) * part.fx.size()) - int(toll(f).vox[part == f.head]))}
	return kept


static func spare(f: Fighter, kept: Array) -> void:
	f.cord_back(kept[0])
	if f.pelvis_f < float(kept[1]) and (f.leg_func("L") + f.leg_func("R")) * 0.5 < float(cfg().pelvis_least):
		f.pelvis_f = kept[1]
	if kept.size() > 2:
		_pay(f, kept[2])


## WHAT ONE THROW MAY COST HIM, all its blows together, however torn he is already: so many hit points and such a share of the voxels of
## his trunk and as much of his head, never his heart nor his brain (Fighter._within_toll), and so much bleeding for all of him. By
## these numbers (party.smash toll) four throws in a row never kill a sound man; the fifth may. Kept on him, for what falls on him
## after his flight is over belongs to the throw too; the next throw opens a new one.
static func toll(f: Fighter) -> Dictionary:
	if not f.has_meta(&"smash_toll"):
		new_toll(f)
	return f.get_meta(&"smash_toll")


static func new_toll(f: Fighter) -> void:
	f.set_meta(&"smash_toll", {"hp": {false: 0.0, true: 0.0}, "vox": {false: 0, true: 0}, "bleed": 0.0})


static func _state(f: Fighter) -> Dictionary:
	return {"hp": [f.torso.hp, f.head.hp], "vox": [f.torso.alive_count, f.head.alive_count], "bleed": f.parts.map(func(q: VoxelPart) -> float: return q.bleed)}


static func _pay(f: Fighter, was: Dictionary) -> void:
	var due_ := toll(f)
	for head: bool in [false, true]:
		var q: VoxelPart = f.head if head else f.torso
		due_.hp[head] = float(due_.hp[head]) + maxf(0.0, float(was.hp[int(head)]) - q.hp)
		due_.vox[head] = int(due_.vox[head]) + maxi(0, int(was.vox[int(head)]) - q.alive_count)
	var more := 0.0
	for i in f.parts.size():
		more += maxf(0.0, (f.parts[i] as VoxelPart).bleed - float(was.bleed[i]))
	var left := maxf(0.0, float(cfg().toll.bleed) - float(due_.bleed))
	if more > left:   # (a wound in a belly laid open before ran out of him at once: the torn organs' own bleeding has no cap of its own)
		for i in f.parts.size():
			var q: VoxelPart = f.parts[i]
			if q.bleed > float(was.bleed[i]):
				q.bleed = lerpf(float(was.bleed[i]), q.bleed, left / more)
	due_.bleed = float(due_.bleed) + minf(more, left)


## The gripping Bolt takes hold, it does not dig: it tears the cloth where it has him and takes the skin that is still there, never what
## lies under it and nothing of his head, whatever state they are in (the push of it is the whole Bolt's: Knockback.on_hit).
static func light(f: Fighter, part: VoxelPart, h: Dictionary) -> void:
	var g: Dictionary = cfg().grip
	h.impulse = minf(float(h.impulse), float(g.J))
	h["bone_safe"] = true
	h["tear"] = float(g.tear_cells)
	h["toll"] = {"hp": 0.0 if part == f.head else float(g.hp), "vox": 0 if part == f.head else int(g.vox), "skin": true}
	if h.has("chip"):
		h.chip["vox"] = int(g.vox)


## A leg (either part of it) that is bad already, a broken pelvis counted in, takes no more from a throw: no number of them leaves him
## unable to stand. `either`: nor does a good one while the other is bad (a Bolt may break the bone).
static func spent(f: Fighter, part: VoxelPart, either := false) -> bool:
	var nm := String(part.part_name)
	if not (nm.begins_with("shin") or nm.begins_with("thigh")):
		return false
	var least := float(Tuning.value("knockback.crash").legs_least)
	return f.leg_func(nm.right(1)) < least or either and minf(f.leg_func("L"), f.leg_func("R")) < least


# ------------------------------------------------------------------------------------------------ the snap

## The last moment of the hang: all of him drawn back against `way`, as an arm goes back before it throws.
static func wind(f: Fighter, way: Vector3, left: float, dt: float) -> void:
	var c := cfg()
	if left > float(c.wind_s):
		return
	var back := -way.slide(Vector3.UP).normalized() * float(c.wind_mps)
	var push := (back - Knockback.com_velocity(f).slide(Vector3.UP)) * minf(1.0, dt * 18.0)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			q.apply_central_impulse(push * q.mass)


## What a throw is about to break is made ready while he hangs: the first break of a thing stood the game still for as long as its
## pieces' file was read and their shapes worked out (50 ms with the file read, several times that without). The file on a thread,
## the shapes WARM_US of a step's time. Nothing that is played depends on it.
const WARM_US := 2500
static var _asked := {}   # file -> true: being read

static func warm(f: Fighter, g: Dictionary, v: Vector3) -> void:
	var n := int(g.get("warm_n", 0))
	g.warm_n = n + 1
	if n % 12 == 0:   # (he may still look elsewhere)
		g.warm = _ahead(f, v)
	var until := Time.get_ticks_usec() + WARM_US
	var left := []
	for model: String in g.warm:
		if Time.get_ticks_usec() >= until or not _read_in(model) or not Breakable.warm_some(model, until):
			left.append(model)
	g.warm = left


## Without a screen the engine's stand-in renderer keeps its tables of meshes, materials and textures without a lock (the real ones have
## one): a file with meshes in it read on a thread, while a hall is being built here, broke the heap and killed the process a while later
## (docs/tech/engine_crash.md). There is no picture to hold up there: the file is read here.
static var thread_anyway := false   # (tests/loop_threads.gd --old shows the fault)

static func threaded() -> bool:
	return thread_anyway or DisplayServer.get_name() != "headless"


static func _read_in(model: String) -> bool:
	if VoxelArt.has_read(model + "_chunks"):
		return true
	var path := VoxelArt.path_of(model + "_chunks")
	if not threaded():
		if ResourceLoader.exists(path):
			Breakable.template(model)
		return true
	if not _asked.has(path):
		if not ResourceLoader.exists(path):
			return true
		_asked[path] = true
		ResourceLoader.load_threaded_request(path)
		return false
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	_asked.erase(path)
	var file := ResourceLoader.load_threaded_get(path)
	Breakable.template(model)
	return file != null


## A hall of blocks keeps the pieces of two thousand of them in a dozen files, and the first break of a block of each stood the game
## still for 30 to 60 ms (a block over his head that came down after him, one beside his way: `_ahead` cannot know them all). They are
## read while the two still bow: one after another, each on a thread, its blocks sorted out in a step of its own.
static func read_ahead(court: Node) -> void:
	var files := {}
	for b: Breakable in Breakable.all:
		if b.masonry and b.model.contains(":") and court.is_ancestor_of(b) and not VoxelArt.has_read(b.model + "_chunks"):
			files[VoxelArt.path_of(b.model + "_chunks")] = b.model
	if on() and not files.is_empty():
		var r := Reader.new()
		r.name = "PiecesReader"
		r.left = files.values()
		court.add_child(r)


class Reader extends Node:
	const Smash := preload("res://scripts/duel/party_smash.gd")
	var left := []

	func _physics_process(_dt: float) -> void:
		if left.is_empty():
			queue_free()
			return
		if Smash._read_in(left[0]) or not Smash._asked.has(VoxelArt.path_of(String(left[0]) + "_chunks")):   # (read, or not to be read at all)
			left.pop_front()


## The models that stand where he will fly, thrown at `v`: those nearest to the line of his flight, the first he meets before the others.
static func _ahead(f: Fighter, v: Vector3) -> Array:
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 5.0, 9.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = VoxelPart.LAYER_WORLD
	var at := f.torso.global_position
	var way := v.slide(Vector3.UP).normalized()
	if way == Vector3.ZERO:   # (straight up)
		return []
	q.transform = Transform3D(Basis.looking_at(way), at + way * 4.2 + Vector3.UP * 0.6)
	var near := []
	for r: Dictionary in f.torso.get_world_3d().direct_space_state.intersect_shape(q, 96):
		var b: Variant = r.collider
		if not (b is Breakable) or b.broken or b.model == "":
			continue
		var best := INF
		for k in 10:
			var s := k * 0.09
			var on: Vector3 = b.to_local(at + v * s + Vector3.DOWN * 0.5 * f.gravity * s * s)
			var box_: AABB = b.local_box
			best = minf(best, on.distance_to(on.clamp(box_.position, box_.end)) + 1.2 * s)
		if best < 1.9:
			near.append([best, b.pid, b.model])
	near.sort()
	var out := []
	for e: Array in near.slice(0, 16):
		if not out.has(e[2]):
			out.append(e[2])
	return out


## Away: the part he was held by goes first and the rest of him is pulled after it (his middle goes at the throw's speed).
static func launch(f: Fighter, v: Vector3, held: Variant) -> void:
	new_toll(f)
	var lead := float(cfg().lead_mps) * hard(v.length())
	if lead > 0.0 and is_instance_valid(held) and held is VoxelPart and not (held as VoxelPart).severed:
		_shift(f, [held], v.normalized() * lead)
	if _bell_ahead(f, v):
		_shift(f, [f.head, f.by_name.get("upperArmL"), f.by_name.get("upperArmR")], v.normalized() * float(cfg().bell_head_mps))


## A market bell stands in the way he goes: then his head and shoulders go first, for its print in the bronze (ArenaRelics._face_first). His middle
## goes as it would.
static func _bell_ahead(f: Fighter, v: Vector3) -> bool:
	var m := DuelMatch.current
	var relics: Variant = m.court.get("relics") if is_instance_valid(m) and is_instance_valid(m.court) else null
	if not is_instance_valid(relics) or not is_instance_valid(f.head) or f.head.severed:
		return false
	for p: Dictionary in relics.props:
		var to := ((p.foot as Vector3) - f.torso.global_position).slide(Vector3.UP)
		if p.kind == "bell" and to.length() < 6.0 and to.normalized().dot(v.slide(Vector3.UP).normalized()) > 0.97:
			return true
	return false


## `dv` more for these parts and none for him as a whole.
static func _shift(f: Fighter, some: Array, dv: Vector3) -> void:
	var M := 0.0
	var got := 0.0
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			M += q.mass
			got += q.mass if some.has(q) else 0.0
	if got <= 0.0 or got >= M:
		return
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			q.apply_central_impulse(((dv if some.has(q) else Vector3.ZERO) - dv * (got / M)) * q.mass)


# ------------------------------------------------------------------------------------------------ the crash

## The body at the crash: his limbs and head go on past what stopped his trunk; the hat goes the way he came.
static func whip(f: Fighter, met: VoxelPart, came: Vector3) -> void:
	var h := hard(came.length())
	var some := []
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing and q != met and q != f.torso and not String(q.part_name).begins_with("thigh"):
			some.append(q)
	_shift(f, some, came.normalized() * float(cfg().whip_mps) * (0.3 + 0.7 * h))
	var wz := f.get_parent()
	if wz is Wizard and is_instance_valid(wz.hat):
		if not wz.hat.flown:
			wz.hat.fly()
			if is_instance_valid(wz.hat.body_):
				var away := came * float(cfg().hat_carry)
				wz.hat.body_.linear_velocity = Vector3(away.x, maxf(0.0, away.y) + 1.6 + 1.2 * h, away.z)


## The stone that took his speed, where the solver's own contact fell on a seam between two blocks (PartyThrow._upright reads that as
## none): what he was seen to run into a moment ago, once he has lost more than half of what he had along that way.
static func stopped(f: Fighter, fl: Dictionary, vel: Vector3) -> Dictionary:
	var met: Dictionary = fl.smash.get("met", {})
	if met.is_empty() or float(fl.age) - float(met.age) > 0.1 or not is_instance_valid(met.wall) or not is_instance_valid(met.part):
		return {}
	var way := (met.came as Vector3).slide(Vector3.UP)
	if way.length() < 2.4 or vel.dot(way.normalized()) > 0.5 * way.length():
		return {}
	fl.smash.erase("met")
	var from := Vector3(f.torso.global_position.x, (met.at as Vector3).y, f.torso.global_position.z) - way.normalized() * 0.2
	var ray := PhysicsRayQueryParameters3D.create(from, from + way.normalized() * 1.4, VoxelPart.LAYER_WORLD)
	var hit := f.torso.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit.normal.y) > 0.5:
		return {}
	return {"part": met.part, "wall": hit.collider, "body_at": met.at, "at": hit.position, "normal": (hit.normal as Vector3).slide(Vector3.UP).normalized(), "speed": minf(way.length() * absf(way.normalized().dot(hit.normal)), 12.0)}


## What of a blow of `J` a masonry block may take: a wall, its foot or the floor never goes at the first blow, it is left
## with party.smash hold_frac of itself (cracked, a crater in it); one already down to that takes it all. Others take all of it.
static func blow(b: Breakable, J: float) -> float:
	if not b.masonry or not b.family in (cfg().holds as Array) or b.litres_total < float(cfg().holds_l):
		return J
	var left := b.hp - b.hp_max * float(cfg().hold_frac)
	if left <= Breakable.J_MIN * Breakable.J_MIN * Breakable.DAMAGE_K:
		return J
	return minf(J, sqrt(left / Breakable.DAMAGE_K))


## The mark a smash leaves, x what an ordinary crash leaves: voxels, torn cloth, the most of one part.
static func wound_k(fl: Dictionary) -> Vector3:
	if not fl.has("smash"):
		return Vector3.ONE
	var w: Array = cfg().wound
	return Vector3(w[0], w[1], w[2])


## Stone round the spot he struck: the neighbours chip, less the further off (`reach_m` at the hardest).
static func answer(f: Fighter, fl: Dictionary, struck: Object, at: Vector3, normal: Vector3, J: float, mps: float) -> int:
	var c := cfg()
	var h := hard(mps)
	if h <= 0.0:
		return 0
	var ball := SphereShape3D.new()
	ball.radius = float(c.reach_m) * (0.5 + 0.5 * h)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = VoxelPart.LAYER_WORLD
	var near := []
	for r: Dictionary in f.torso.get_world_3d().direct_space_state.intersect_shape(q, 24):
		var b: Variant = r.collider
		if b is Breakable and b != struck and not b.broken and b.masonry and not near.any(func(e): return e[1] == b):
			var spot := StructureHits._nearest(b, at)
			near.append([spot.distance_to(at), b, spot])
	near.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1].pid < b[1].pid))
	var n := 0
	for e: Array in near.slice(0, int(c.chips)):
		var b: Breakable = e[1]
		var part := blow(b, J * 0.75 * (1.0 - float(e[0]) / (ball.radius * 1.3)))
		if part >= Breakable.J_MIN:
			due(fl, b, e[2], part, -normal)
			n += 1
	return n


## A blow for one of the stones round him, given in its turn: one a step (`settle`), the crack runs outward and no step pays for
## all of it.
static func due(fl: Dictionary, b: Breakable, at: Vector3, J: float, dir: Vector3) -> void:
	(fl.smash.get_or_add("due", []) as Array).append([b, at, J, dir])


static func settle(fl: Dictionary) -> void:
	if not fl.has("smash") or (fl.smash.get("due", []) as Array).is_empty():
		return
	fl.smash.turn = not bool((fl.crash as Dictionary).get("rest", true)) if fl.has("crash") else not fl.smash.get("turn", false)
	if not fl.smash.turn:   # (never in the step that works out one of his wounds: CrashWounds.step, every second one)
		return
	var e: Array = (fl.smash.due as Array).pop_front()
	if is_instance_valid(e[0]) and not (e[0] as Breakable).broken:
		(e[0] as Breakable).struck(e[1], blow(e[0], e[2]), e[3])


## What a landing or a crash at `mps` is charged as: no more than at charge_mps (he is thrown harder, not killed sooner).
static func charged(fl: Dictionary, mps: float) -> float:
	return minf(mps, float(cfg().charge_mps)) if fl.has("smash") else mps


## Never helpless for longer than lie_s allows, wherever he came to rest (against a wall, on a heap, on a sill: where
## PartyThrow.recover does not call it the floor): he begins to rise then, with a hand up that lasts until he is upright: a man
## who "stands" bent over a rail or with his back under a board is not on his feet yet. The flight is followed until he is.
static func up(f: Fighter, fl: Dictionary, dt: float) -> void:
	if not f.alive or not is_instance_valid(f.torso):
		return
	var c := cfg()
	var s: Dictionary = fl.smash
	var t := f.torso
	var tall := t.global_basis.y.y
	s.tall = float(s.get("tall", 0.0)) + dt if f.state == "stand" and tall > 0.92 else 0.0
	if f.state in ["down", "rising", "stand"] and float(s.tall) < 0.5 and float(fl.age) < float(c.help_s):
		fl.t = maxf(float(fl.t), 0.05)
	if f.limp or not f.can_stand() or is_instance_valid(f.grabbed_by):
		return
	var gone := float(fl.age) + float(fl.get("held", 0.0))   # (since the grip)
	var late := clampf((gone - float((c.lie_s as Array)[1])) / 0.55, 0.0, 1.0)
	if float(fl.age) > 0.6 and f.state != "stand" and t.linear_velocity.length() < 2.0 and tall < (0.95 if s.has("set") else 0.7):
		_off_ledge(f, fl)
	if f.state == "down":
		# (Sliding still, or rocking on a heap: he gets up all the same once it is time, if there is a floor under him.)
		if late > 0.0 and (t.linear_velocity.length() < 2.0 or late > 0.3 and t.linear_velocity.length() < 5.0 and _near_floor(f)):
			f.help_up()
			f.down_timer = minf(f.down_timer, 0.02)
		return
	if f.state == "rising":
		if f.help_t <= 0.0:
			f.help_up()
		if (f.rise_stall > 0.2 or f.rise_t > 0.85 and late >= 1.0) and tall > 0.4:
			s.set = true
			f.set_standing(true)
			f.rise_stall = 0.0
	# Turned upright where his own legs do not manage it: head down in the wreck, on one good leg, a foot on the sill, a beam at his back.
	if f.state == "rising" and (f.rise_stall > 0.05 or f.rise_t > 0.45 and tall < 0.2 or late >= 0.8) or f.state == "stand" and tall < 0.92:
		var axis := t.global_basis.y.normalized().cross(Vector3.UP)
		if tall < -0.9:
			axis = t.global_basis.x.normalized()
		elif tall < 0.0:
			axis = axis.normalized()
		t.angular_velocity += (axis * (6.0 + 3.0 * late) - t.angular_velocity) * (0.15 + 0.1 * late)
		s.held = float(s.get("held", 0.0)) + dt
		if float(s.held) > 0.1:
			_clear(f)
			if not s.has("past"):
				s.past = true
				_past(f)
				s.arms = _arms_free(f)
	else:
		s.held = 0.0


static func _near_floor(f: Fighter) -> bool:
	var skip := []
	for q: VoxelPart in f.parts:
		if is_instance_valid(q):
			skip.append(q.get_rid())
	return f.torso.global_position.y - _floor_at(f.get_world_3d().direct_space_state, f.torso.global_position, skip) < 1.0 * f.S


## What he leans on and cannot rise along (a stall's post, a screen, a wall) lets him a step away: the way its faces push him.
static func _clear(f: Fighter) -> void:
	var off := Vector3.ZERO
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed or q.missing or not q.is_inside_tree():
			continue
		var st := PhysicsServer3D.body_get_direct_state(q.get_rid())
		for i in (st.get_contact_count() if st != null else 0):
			var o := st.get_contact_collider_object(i) as CollisionObject3D
			if o != null and o.collision_layer & VoxelPart.LAYER_WORLD:
				off += st.get_contact_local_normal(i).slide(Vector3.UP)
	if off.length() < 0.3:
		return
	off = off.normalized()
	var dv := clampf(1.0 - Knockback.com_velocity(f).dot(off), 0.0, 0.1)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			q.apply_central_impulse(off * dv * q.mass)


## The academy's ward is a hand's breadth thick and a limb flung at it at the speed of a smash is through it in two steps (and as he
## gets up his legs meet no wall at all): no part of him goes further into it than its own skin, and one that did comes back.
static func fence(f: Fighter, fl: Dictionary, dt: float) -> void:
	var m := DuelMatch.current
	if not is_instance_valid(m) or not is_instance_valid(m.court) or not is_instance_valid(m.court.ward):
		return
	var w: AcademyWard = m.court.ward
	var out: Dictionary = fl.smash.get_or_add("out", {})   # his parts on the wrong side of it, which it lets back in
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed or q.missing:
			continue
		var at := q.global_position
		var v := q.linear_velocity
		var r := 0.3 * minf(q.half_ext.x, q.half_ext.z) * f.grown
		var least := INF
		for plane: Array in [[Vector3.RIGHT, at.x - w.x0], [Vector3.LEFT, w.x1 - at.x], [Vector3.BACK, at.z - w.z0], [Vector3.FORWARD, w.z1 - at.z]]:
			var n: Vector3 = plane[0]
			var room := float(plane[1]) - r
			least = minf(least, room)
			if room > 1.0:
				continue
			var most := maxf(room, 0.0) / dt if room > -0.01 else -minf(3.0, -room * 20.0)   # (the fastest it may go outward)
			var going := -v.dot(n)
			if going > most:
				v += n * (going - most)
		if v != q.linear_velocity:
			q.linear_velocity = v
		if least < -0.03 and not out.has(q):
			out[q] = true
			q.add_collision_exception_with(w)
		elif least > 0.0 and out.has(q):
			out.erase(q)
			q.remove_collision_exception_with(w)


static func done(fl: Dictionary) -> void:
	if not fl.has("smash"):
		return
	for pair: Array in fl.smash.get("arms", []):
		if is_instance_valid(pair[0]) and is_instance_valid(pair[1]):
			(pair[0] as VoxelPart).remove_collision_exception_with(pair[1])
	var m := DuelMatch.current
	if not is_instance_valid(m) or not is_instance_valid(m.court) or not is_instance_valid(m.court.ward):
		return
	for q: Variant in fl.smash.get("out", {}):
		if is_instance_valid(q):
			(q as VoxelPart).remove_collision_exception_with(m.court.ward)


## A stone he himself has brought down falls on him (FallingBlock, FallingShaft): it is part of his crash and on the same bill, it
## breaks no bone, and a leg that is bad already takes no more of it: no throw leaves a man unable to stand. Anyone else under
## it, and he himself once he is up, takes it whole.
static func under(ev: HitEvent, f: Fighter, part: VoxelPart, J: float) -> float:
	var k := Knockback.current
	if not is_instance_valid(k):
		return J
	var fl: Dictionary = k.flights.get(f.get_instance_id(), {})
	if not fl.has("smash"):
		return J
	var crash: Dictionary = Tuning.value("knockback.crash")
	ev.can_sever = false
	ev.set_meta("bone_safe", true)
	ev.set_meta(&"wreck", true)   # (nor does it take his legs through the cord: SpellHits.apply)
	if spent(f, part):
		return 0.0
	var bill := maxf(float(fl.get("budget", 0.0)), CrashWounds.full_bill(float(cfg().charge_mps)))
	fl.budget = bill
	var part_of := bill * float(crash.crash_share)
	J = minf(J, maxf(Breakable.J_MIN, minf(part_of * float(crash.wound_share), part_of - float(fl.get("spent", 0.0)))))
	fl.spent = float(fl.get("spent", 0.0)) + J
	return J


## He came down across a low wall or a sill, his legs hanging: he slides off it to the nearest side he can stand on (never down
## from anything higher than himself), instead of rising on his belly.
static func _off_ledge(f: Fighter, fl: Dictionary) -> void:
	var s: Dictionary = fl.smash
	var space := f.get_world_3d().direct_space_state
	var from := f.torso.global_position
	var skip := []
	for q: VoxelPart in f.parts:
		if is_instance_valid(q):
			skip.append(q.get_rid())
	var high := false
	var off := Vector3.ZERO
	for i in 9:
		var d := Vector3.ZERO if i == 8 else Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		var y := _floor_at(space, from + d * 0.45 * f.S, skip) - f.ground_level
		if y > 0.35 * f.S and y < 1.6 * f.S:
			high = true
			off -= d
	if not high:
		return
	if not s.has("off_to"):
		s.off_to = Vector3.ZERO
		if off.length() > 0.5:   # (half over it: away from it)
			off = off.normalized()
			var way := PhysicsRayQueryParameters3D.create(from, from + off * 0.8 * f.S, VoxelPart.LAYER_WORLD, skip)
			if absf(_floor_at(space, from + off * 0.6 * f.S, skip) - f.ground_level) < 0.3 * f.S and space.intersect_ray(way).is_empty():
				s.off_to = off
		for r: float in ([0.45, 0.7, 0.95] if s.off_to == Vector3.ZERO else []):
			for i in 12:
				var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
				var at := from + d * r * f.S
				var y := _floor_at(space, at, skip)
				if is_inf(y) or absf(y - f.ground_level) > 0.3 * f.S:
					continue
				var way := PhysicsRayQueryParameters3D.create(from, at + d * 0.3 * f.S, VoxelPart.LAYER_WORLD, skip)
				if space.intersect_ray(way).is_empty():
					s.off_to = d
					break
			if s.off_to != Vector3.ZERO:
				break
	var to: Vector3 = s.off_to
	if to == Vector3.ZERO:
		return
	var dv := clampf(1.6 - Knockback.com_velocity(f).dot(to), 0.0, 0.12)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			q.apply_central_impulse(to * dv * q.mass)


static func _floor_at(space: PhysicsDirectSpaceState3D, at: Vector3, skip: Array) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.5, VoxelPart.LAYER_WORLD, skip))
	return INF if hit.is_empty() else float(hit.position.y)


## His rise is over and he is not up: a board of the wreck lies across his back and the wall behind it holds it there. What lies
## about him no longer holds his body (his legs are past it already as he rises), until he has walked clear of it.
static func _past(f: Fighter) -> void:
	var lot := []
	var known: Dictionary = f.get_meta(&"past", {})   # the pieces that do not hold him now, by their numbers
	f.set_meta(&"past", known)
	for p: Variant in Breakable.pieces:
		if is_instance_valid(p) and p is CollisionObject3D and not known.has(p.get_instance_id()) and (p as Node3D).is_inside_tree() and (p.has_meta("heap_n") or (p as Node3D).global_position.distance_to(f.torso.global_position) < 2.2):
			lot.append(p)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			for p: CollisionObject3D in lot:
				q.add_collision_exception_with(p)
	for p: CollisionObject3D in lot:
		known[p.get_instance_id()] = true
		var gone := _meets.bind(f.get_instance_id(), p.get_instance_id())
		if not p.tree_exiting.is_connected(gone):
			p.tree_exiting.connect(gone)   # (gone, it may not stay in his parts' lists: they grew all round, and the engine complained of each)
	_let(f.get_instance_id(), lot.map(func(p: Object) -> int: return p.get_instance_id()), f.torso.global_position, f.get_tree())


## His own forearm bent behind his back or under his chin, against a wall or a pot besides, holds him bent for seconds: it gives
## no more than his trunk does. Until he is up his arms pass his own trunk, head and legs (done: they meet again).
static func _arms_free(f: Fighter) -> Array:
	var pairs := []
	for a: VoxelPart in f.parts:
		if not is_instance_valid(a) or a.severed or a.missing or not ("Arm" in String(a.part_name) or "forearm" in String(a.part_name)):
			continue
		var had := a.get_collision_exceptions()
		for b: VoxelPart in f.parts:
			if b != a and is_instance_valid(b) and not b.severed and not b.missing and not b in had:
				a.add_collision_exception_with(b)
				pairs.append([a, b])
	return pairs


## The piece `id` holds him again, or is no more.
static func _meets(who: int, id: int) -> void:
	var f := instance_from_id(who) as Fighter
	var p := instance_from_id(id) as CollisionObject3D
	if f == null or p == null or not (f.get_meta(&"past", {}) as Dictionary).erase(id):
		return
	for q: Variant in f.parts:
		if is_instance_valid(q):
			(q as VoxelPart).remove_collision_exception_with(p)


## (By their numbers: the round may end and take him and the pieces with it before the timer does.)
static func _let(who: int, lot: Array, from: Vector3, tree: SceneTree) -> void:
	tree.create_timer(0.25, false, true).timeout.connect(func() -> void:
		var f := instance_from_id(who) as Fighter
		if f == null or not f.is_inside_tree() or not is_instance_valid(f.torso):
			return
		if f.alive and f.torso.global_position.distance_to(from) < 1.6:
			_let(who, lot, from, f.get_tree())
			return
		for id: int in lot:
			_meets(who, id))


## He has struck standing stone: for an instant he stays on it, then he comes off it and goes down along it.
static func stick(fl: Dictionary, normal: Vector3, mps: float) -> void:
	var c := cfg()
	var h := hard(mps)
	fl.stuck = {"t": float((c.stick_s as Array)[0]) + float((c.stick_s as Array)[1]) * h, "slide": float(c.slide_s) * h, "n": normal, "mps": mps}


static func stuck(f: Fighter, fl: Dictionary, dt: float) -> void:
	if not fl.has("stuck"):
		return
	var s: Dictionary = fl.stuck
	if float(s.t) > 0.0:
		s.t = float(s.t) - dt
		var back := -Knockback.com_velocity(f) * minf(1.0, dt * 40.0) + Vector3.UP * f.gravity * dt
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed and not q.missing:
				var trunk := q == f.torso or String(q.part_name).begins_with("thigh")
				q.apply_central_impulse((-q.linear_velocity * minf(1.0, dt * 40.0) + Vector3.UP * f.gravity * dt if trunk else back * 0.4) * q.mass)
		return
	if not s.has("off"):
		s.off = true
		var away: Vector3 = (s.n as Vector3).slide(Vector3.UP).normalized()
		var dv := float(cfg().peel_mps) - Knockback.com_velocity(f).dot(away)
		for q: VoxelPart in f.parts:
			if dv > 0.0 and is_instance_valid(q) and not q.severed:
				q.apply_central_impulse(away * dv * q.mass)
	s.slide = float(s.slide) - dt
	if float(s.slide) <= 0.0:
		fl.erase("stuck")
		return
	# (down along the stone, not dropped: what falls faster than this is held back a little)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and q.linear_velocity.y < -float(cfg().slide_mps):
			q.apply_central_impulse(Vector3.UP * minf(f.gravity * dt, -float(cfg().slide_mps) - q.linear_velocity.y) * q.mass)


# ------------------------------------------------------------------------------------------------ what is seen and heard

## Every crash of a smash, drawn on every machine: `what` (KINDS) at `at`, `dir` the way he was going (the floor's: along it).
static func show(what: String, at: Vector3, dir: Vector3, mps: float) -> void:
	Debris.smashes = true
	var h := hard(mps)
	var fx := Fx.current
	if is_instance_valid(fx) and not fx.headless:
		match what:
			"wood":
				fx.burst("dust", at, 10 + int(16 * h), (dir + Vector3.UP * 0.4).normalized(), 0.8 + 0.5 * h, Color(0.6, 0.46, 0.3, 0.35))
				fx.burst("debris", at, 14 + int(26 * h), (dir + Vector3.UP * 0.35).normalized(), 1.0 + 0.9 * h, DustFx.grit(Color(0.55, 0.38, 0.2)))
				Sfx.play("crunch", at, 0.75 + 0.25 * h)
				Sfx.play("thud", at, 0.7 + 0.3 * h)
				Sfx.play("crack", at, 0.35 + 0.4 * h)
				Sfx.play("boom", at, 0.22 * h)
			"stone":
				var out := -dir
				fx.burst("dust", at + out * 0.05, 12 + int(22 * h), (out + Vector3.UP * 0.3).normalized(), 0.8 + 0.6 * h, Color(0.66, 0.62, 0.55, 0.5))
				fx.burst("debris", at + out * 0.05, 12 + int(30 * h), (out + Vector3.UP * 0.4).normalized(), 1.0 + 0.8 * h, DustFx.grit(Color(0.62, 0.58, 0.5)))
				_mark("cracks", at, out, 0.7 + 1.5 * h)
				Sfx.play("thud", at, 1.0)
				Sfx.play("crunch", at, 0.7 + 0.3 * h)
				Sfx.play("boom", at, 0.2 + 0.35 * h)
			"metal":
				# (Bronze that stands: scale and splinters off it, no dust of stone and no crack. Its own voice is the bell's.)
				var off := -dir
				fx.burst("debris", at + off * 0.05, 10 + int(22 * h), (off + Vector3.UP * 0.4).normalized(), 1.0 + 0.8 * h, Color(0.72, 0.45, 0.2))
				Sfx.play("thud", at, 1.0)
				Sfx.play("crunch", at, 0.5 + 0.3 * h)
			"ward":
				var m := DuelMatch.current
				if is_instance_valid(m) and is_instance_valid(m.court) and is_instance_valid(m.court.ward):
					m.court.ward.touched(at, 0.6 + 0.4 * h)
				Sfx.play("thud", at, 0.8)
				Sfx.play("ward_touch", at, 0.6 + 0.4 * h)
			"floor":
				var line := Plough.new()
				fx.add_child(line)
				line.start(at, dir, mps)
				_mark("cracks", at, Vector3.UP, 0.6 + 0.9 * h)
				Sfx.play("thud", at, 0.8 + 0.2 * h)
				Sfx.play("scrape", at, 0.4 + 0.4 * h)
			"snap":
				Sfx.play("whoosh", at, 0.6 + 0.4 * h)
	jolt(what, at, mps)


static func _mark(kind: String, at: Vector3, normal: Vector3, size: float) -> void:
	var d := VfxDirector.current
	if is_instance_valid(d) and is_instance_valid(d.decals):
		_on_scenery(d.decals.place(kind, at, normal, size, absi(hash(at.snappedf(0.05)))))


## The courtyard's and the library's scenery is drawn on a layer of its own (CourtyardDressing: the light that picks out the
## wizards passes it by), and a mark that projects onto the common one showed on him and not on the wall.
static func _on_scenery(d: Decal) -> void:
	var m := DuelMatch.current
	if d != null and is_instance_valid(m) and String(m.opts.get("arena", "courtyard")) in ["courtyard", "library"]:
		d.cull_mask = 1 << (Tuning.i("env.scene_layer") - 1)


## A short kick of the camera and a shake that is over in less than half a second, by the speed: whoever is thrown feels it
## most, the thrower always, others by how near they are. FeelService keeps the player's own setting (off, reduced), and nothing
## here ever stops time.
static func jolt(what: String, at: Vector3, mps: float) -> void:
	var d := VfxDirector.current
	var m := DuelMatch.current
	if not is_instance_valid(d) or d.feel == null or not is_instance_valid(m) or what == "snap" and hard(mps) <= 0.0:
		return
	var h := hard(mps)
	var klass := 1 if what in ["floor", "snap"] or h < 0.3 else (2 if h < 0.75 else 3)
	var me := int(m.opts.get("local_slot", 0))
	var w: Wizard = m.wizard(me)
	if is_instance_valid(w) and is_instance_valid(w.f) and is_instance_valid(w.f.torso) and w.f.torso.global_position.distance_to(at) < 1.1:
		d.feel.victim_kick(klass, Vector3(0, 0, -1))
	else:
		d.feel.impact_near(klass, d.eye_pos().distance_to(at), what != "floor")


## The line he ploughs into the floor, from where he came down on along `dir`, as fast as he slides: dust and chips that jump,
## and a cracked trail. For the eye only.
class Plough extends Node3D:
	const Smash := preload("res://scripts/duel/party_smash.gd")
	var way := Vector3.ZERO
	var v := 0.0
	var gone := 0.0
	var age := 0.0
	var spot := Vector3.ZERO

	func start(at: Vector3, dir: Vector3, mps: float) -> void:
		var c: Dictionary = Tuning.value("party.smash")
		way = dir.slide(Vector3.UP).normalized()
		v = mps * float((c.skid as Array)[0])
		spot = at

	func _physics_process(dt: float) -> void:
		var skid: Array = Tuning.value("party.smash").skid
		age += dt
		var now := v * (1.0 - age / float(skid[1]))
		if now < 1.2 or age >= float(skid[1]):
			queue_free()
			return
		var step := now * dt
		spot += way * step
		gone += step
		if gone < 0.28:
			return
		gone = 0.0
		var fx := Fx.current
		if not is_instance_valid(fx) or fx.headless:
			return
		fx.burst("debris", spot + Vector3.UP * 0.04, 4 + int(now), (Vector3.UP + way * 0.5).normalized(), 0.7 + now * 0.07, Color(0.42, 0.43, 0.5))
		fx.burst("dust", spot + Vector3.UP * 0.04, 4, (Vector3.UP * 0.5 + way).normalized(), 0.6, Color(0.55, 0.54, 0.55, 0.4))
		if is_instance_valid(VfxDirector.current) and is_instance_valid(VfxDirector.current.decals):
			Smash._on_scenery(VfxDirector.current.decals.place("swept", spot, Vector3.UP, 0.42, int(gone * 1000.0) + int(age * 1000.0)))
