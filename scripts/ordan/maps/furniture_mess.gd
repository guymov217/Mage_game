extends Node3D
## What happens after a table or a cabinet of the social courts comes apart: one small scene a piece, from real bodies.
## The tea table: its boards fold round whoever came through, the pot goes up in one slow somersault, and the cup, thrown
## higher, comes down after it with a short clink. The cabinet: its shelf lets go first and the great book spins off it with
## its pages coming out; then the upper books, and last the crown, which has nothing under it any more.
## The others follow the same two beats: one great thing goes over in the air (the fish, a melon, the still, the can), and one
## small proud thing, thrown higher, comes down last (the mug, his head in its hat, the pumpkin, a flask, the sprout).
## Fish slide, fruit rolls and skulls do both: that is their matter, and it is what the feet meet afterwards.
## The pieces are physics from the first step (gravity, the floor, each other). The host's may strike ONE other prop they
## truly run into, once, and what that breaks starts nothing further. Pages, tea and sound are for the eye and ear only.
const Smash := preload("res://scripts/duel/party_smash.gd")
const DEBRIS := &"ord_furniture_debris"
const GRAVITY := 9.8
const RATE := 22050

## The thing that goes over in the air, and the one that comes down last.
const OVER := {"tea": "pot", "catch": "fish", "stall": "melon0", "still": "retort", "pots": "can", "sled": "saw", "bench": "kettle"}
const LAST := {"tea": "cup", "catch": "cup", "casket": "skull", "stall": "pumpkin", "still": "flask0", "pots": "sprout", "sled": "snowman", "bench": "cup"}
## What is spilled at the break: joint -> its colour.
const SPILL := {
	"tea": {"pot": Color(0.55, 0.27, 0.1), "cup": Color(0.55, 0.27, 0.1), "saucer": Color(0.55, 0.27, 0.1)},
	"catch": {"plank0a": Color(0.9, 0.95, 1.0), "plank0b": Color(0.9, 0.95, 1.0), "pail": Color(0.7, 0.86, 0.95)},
	"casket": {"back1": Color(0.5, 0.46, 0.42), "crown": Color(0.5, 0.46, 0.42), "base": Color(0.5, 0.46, 0.42)},
	"stall": {"melon1": Color(0.86, 0.2, 0.2), "melon2": Color(0.86, 0.2, 0.2), "fruit0": Color(0.95, 0.55, 0.14)},
	"still": {"flask1": Color(0.3, 0.85, 0.34), "flask2": Color(0.2, 0.5, 0.95), "rack": Color(0.95, 0.3, 0.4), "jar2": Color(0.95, 0.7, 0.2)},
	"pots": {"pot0": Color(0.26, 0.17, 0.1), "pot1": Color(0.26, 0.17, 0.1), "pot4": Color(0.26, 0.17, 0.1), "sack": Color(0.26, 0.17, 0.1)},
	"sled": {"plank0b": Color(0.86, 0.72, 0.38), "plank1a": Color(0.86, 0.72, 0.38), "block0": Color(0.8, 0.93, 1.0), "block3": Color(0.8, 0.93, 1.0), "block6": Color(0.8, 0.93, 1.0)},
	"bench": {"kettle": Color(0.42, 0.22, 0.1), "cup": Color(0.42, 0.22, 0.1), "rail": Color(0.94, 0.97, 1.0)},
}

## Shaken off a thing that still holds together (WholeMover.shed), these break where they come down, faster than this (m/s).
const CHINA := ["cup", "saucer", "pot", "flask", "jar"]
const CHINA_MPS := 2.0
const GLAZE := Color(0.9, 0.9, 0.86)

static var _clinks: Array = []   # AudioStreamWAV

var style := ""
var age := 0.0
var bodies: Array = []           # {p, joint, v (last step's velocity), met}
var chain := false               # may still strike another prop (the host's)
var chained: Breakable = null    # what it struck (tests)
var strikes := 1                 # so many of them (more after a smash: party.smash chains)
var cues: Array = []             # what was seen and heard, [name, age] (tests and films)
var pages: Pages = null
var _own := -1
var _front := Vector3.BACK        # the open side of what it came from
var _late: Array = []            # [age, piece, velocity, spin]: held a beat before they let go
var _taps := 0
var _up := {}                    # fighter's id -> seconds left in which what he pushes aside only slides (`_climb_out`)


func setup(b: Breakable, kind: String) -> void:
	name = "FurnitureMess"
	style = kind
	_own = b.get_instance_id()
	_front = b.global_basis.z
	var m := DuelMatch.current
	# A guest's rubble is a picture of the host's, and what a chain broke does not start another.
	chain = not b.has_meta(&"chain_struck") and not (is_instance_valid(m) and m.opts.get("replica", false))
	process_physics_priority = 5


static func fling(J: float) -> float:
	var r := Tuning.arr("party.furniture_fling")
	var slow := clampf(J * float(r[0]), float(r[1]), float(r[2]))
	return lerpf(slow, float((Smash.cfg().fling as Array)[2]), force(J)) if Smash.on() else slow


## How much of a smash this blow was (party.smash fling, N s): 0 up to what the hardest throw used to bring, 1 at a whole man's
## at the hardest throw now. The blow is on the wire, so a guest's pieces fly as the host's do.
static func force(J: float) -> float:
	var r: Array = Smash.cfg().fling
	return clampf((J - float(r[0])) / (float(r[1]) - float(r[0])), 0.0, 1.0) if Smash.on() else 0.0


## One joint has come off. `going`: with all the rest; else alone, off a piece that still stands.
func take(p: RigidBody3D, joint: String, at: Vector3, dir: Vector3, J: float, going: bool, rng: RandomNumberGenerator) -> void:
	var h := Vector3(dir.x, 0, dir.z)
	h = h.normalized() if h.length() > 0.05 else Vector3(p.global_position.x - at.x, 0, p.global_position.z - at.z).normalized()
	if h == Vector3.ZERO:
		h = Vector3.BACK
	var side := Vector3.UP.cross(h)            # to the left of the way it goes, and the axis of a roll forward along it
	var off := p.global_position - at
	var lean := clampf(off.dot(side) * 1.6, -1.0, 1.0)
	var s := fling(J)
	var fast := force(J) if going else 0.0
	if fast > 0.0:
		strikes = maxi(strikes, roundi(lerpf(1.0, float(Smash.cfg().chains), fast)))
	var r := rng.randf()
	var kg: Dictionary = Tuning.value("party.furniture_kg")
	p.mass = float(kg.get(joint, kg.get(joint.rstrip("0123456789ab"), 3.0)))
	p.add_to_group(DEBRIS)
	_matter(p, joint)
	var v := h * s * 0.8 + side * lean * s * 0.35 + Vector3.UP * (1.2 + r)
	var w := side * (2.0 + 3.0 * r) + Vector3.UP * lean * 2.0
	var wait := 0.0
	p.set_meta(&"smashed", fast)
	if not going:
		v = h * minf(s, 1.8) * 0.6 + Vector3.UP * 1.5
		w = side * 5.0
		if style == "casket":
			v = _front * 1.5 + Vector3.UP * 1.6
			w = Vector3.UP.cross(_front) * 3.0
		elif style == "study":   # (out of its open front, never into its back)
			v = _front * 1.3 + Vector3.UP * (0.2 if joint == "shelf" else 1.4)
			w = Vector3.UP.cross(_front) * (1.6 if joint == "shelf" else 4.0)
	else:
		var role := "over" if OVER.get(style) == joint else ("last" if LAST.get(style) == joint else joint)
		match role:
			"over":
				# One turn between leaving the table and the floor.
				v = h * (0.9 + s * 0.12) + Vector3.UP * 4.5
				w = side * (TAU / _air(4.5, p.global_position.y - 0.16))
				if joint == "fish":   # (head over tail across the thrower's view, once and a half)
					v = h * (1.1 + s * 0.15) + Vector3.UP * 5.2
					w = h * (TAU * 1.5 / _air(5.2, p.global_position.y - 0.12))
				p.linear_damp = 0.0
				p.angular_damp = 0.0
			"last":
				# Higher, so it is down after the pot; upright all the way, as if somebody meant it.
				v = h * (1.1 + s * 0.1) + side * 0.35 + Vector3.UP * 6.6
				w = Vector3.UP * 5.0
				p.linear_damp = 0.0
				p.angular_damp = 0.0
			"saucer", "candle":
				v = h * s * 0.5 + side * lean * 2.0 + Vector3.UP * 2.8
				w = Vector3(r, 1.0, 1.0 - r) * 8.0
			"shelf":
				v = h * s * 1.05 + Vector3.UP * 0.6
				w = side * 4.5
			"folio":
				# Off the shelf and up, flat, turning like a thrown plate.
				v = h * (1.2 + s * 0.2) + side * (0.9 if lean >= 0.0 else -0.9) + Vector3.UP * 4.6
				w = (Vector3.UP * 0.9 + side * 0.25).normalized() * 11.0
				p.linear_damp = 0.1
				p.angular_damp = 0.1
			"postl", "postr":
				v = h * s * 0.45 + side * signf(lean) * 0.9 + Vector3.UP * 0.3
				w = side * 1.3 - h * signf(lean) * 0.9
			"back":
				v = h * s * 0.95 + Vector3.UP * 0.4
				w = side * 1.5
			"base":
				v = h * s * 0.35 + Vector3.UP * 0.3
				w = side * 0.8
			"rail":
				wait = 0.09
				v = h * s * 0.6 + Vector3.UP * 0.5
			"crown":
				wait = 0.24
				v = h * s * 0.25
				w = side * -1.2
			"sidel0", "sidel1", "sider0", "sider1":
				# The box opens like a flower round him.
				v = h * s * (0.35 + 0.1 * int(joint.right(1))) + side * signf(lean) * 1.3 + Vector3.UP * 0.5
				w = side * 1.2 - h * signf(lean) * 1.6
			"back0", "back1":
				v = h * s * 0.8 + Vector3.UP * (0.3 + 0.8 * int(joint.right(1)))
				w = side * (0.8 + 1.4 * int(joint.right(1)))
			"arml", "armr", "shinl", "shinr", "hips", "ribs":
				v = h * s * (0.35 + 0.35 * r) + side * lean * 2.2 + Vector3.UP * (2.0 + 2.0 * r)
				w = (h * (1.0 if lean >= 0.0 else -1.0) + side * (r - 0.3)) * (5.0 + 5.0 * r)
			"blanket":
				# It opens in the air and comes down over somebody.
				wait = 0.12
				v = h * s * 0.55 + Vector3.UP * 3.0
				w = side * 2.5
				p.linear_damp = 1.1
			"runl", "runr", "pole":
				v = h * s * 0.5 + side * signf(lean) * 1.1 + Vector3.UP * 0.8
				w = side * 2.0 - h * signf(lean) * 1.6
			"awna", "awnb":
				# Nothing holds it up any more: it comes down last over whoever is under it.
				wait = 0.3
				v = h * s * 0.3
				w = side * -0.5 - h * signf(lean) * 0.5
				p.linear_damp = 0.9
			_:
				if joint.begins_with("fruit") or joint.begins_with("melon") or joint.begins_with("sprat"):
					v = h * s * (0.3 + 0.6 * r) + side * lean * 1.8 + Vector3.UP * (1.6 + 2.2 * r)
					w = side * (4.0 + 8.0 * r)
				elif joint.begins_with("block"):
					# A wall of ice lets go: the top ones over, the others off along the floor like curling stones.
					var top := int(joint.right(1)) > 5
					v = h * s * (0.75 if top else 0.55 + 0.35 * r) + side * lean * (1.2 if top else 2.2) + Vector3.UP * (1.8 if top else 0.3)
					w = side * (3.0 if top else 0.2) + Vector3.UP * (r - 0.5) * 4.0
				elif joint.begins_with("skate"):
					v = h * s * (0.8 + 0.4 * r) + side * lean * 2.4 + Vector3.UP * 1.4
					w = Vector3.UP * (6.0 + 6.0 * r)
				elif joint.begins_with("bookt"):
					wait = 0.09 + 0.02 * int(joint.right(1))
					v = h * s * (0.4 + 0.3 * r) + side * lean * 1.4 + Vector3.UP * (0.8 + 1.4 * r)
				elif joint.begins_with("book") or joint == "orb":
					v = h * s * (0.6 + 0.4 * r) + side * lean * 1.8 + Vector3.UP * (1.6 + 1.6 * r)
	# A smash blows the light things up and the heavy ones along: nothing waits as long, and the rim of it opens wider.
	if fast > 0.0:
		wait *= 1.0 - 0.6 * fast
		v += (side * lean * 1.6 + Vector3.UP * (1.5 if p.mass < 2.0 else 0.6)) * fast
		w *= 1.0 + 0.8 * fast
	if wait > 0.0:
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
		p.gravity_scale = 0.0
		_late.append([age + wait, p, v, w])
	else:
		p.linear_velocity = v
		p.angular_velocity = w
	var rising := going and joint in [OVER.get(style), LAST.get(style)]
	if rising:
		# Up and out of the wreck first: it meets boards and people again from the top of its arc (`_watch`).
		p.set_meta(&"solid_as", [p.collision_layer, p.collision_mask])
		p.collision_layer = 0
		p.collision_mask = VoxelPart.LAYER_WORLD
	bodies.append({"p": p, "joint": joint, "v": v, "met": false, "rising": rising, "alone": not going})


## Wet fish, lake ice and skates hardly stop on ice or stone; what is round goes on rolling.
func _matter(p: RigidBody3D, joint: String) -> void:
	var fish := joint == "fish" or joint.begins_with("sprat") or joint.begins_with("block") or joint.begins_with("skate")
	if not fish and not (joint in ["pumpkin", "skull"] or joint.begins_with("fruit") or joint.begins_with("melon")):
		return
	var m := PhysicsMaterial.new()
	m.friction = 0.03 if fish else 0.45
	m.bounce = (0.05 if joint.begins_with("block") else 0.2) if fish else 0.4
	p.physics_material_override = m
	p.angular_damp = 0.2


## Seconds from `up` m/s at height `y` until the floor.
static func _air(up: float, y: float) -> float:
	return (up + sqrt(up * up + 2.0 * GRAVITY * maxf(0.0, y))) / GRAVITY


## All of it has gone: what is drawn and heard at once.
func curtain(at: Vector3, dir: Vector3, J: float) -> void:
	cues.append(["curtain", age])
	if Breakable.quiet or not is_instance_valid(Fx.current) or Fx.current.headless:
		return
	var h := Vector3(dir.x, 0, dir.z).normalized()
	var spill: Dictionary = SPILL.get(style, {})
	for b: Dictionary in bodies:
		if spill.has(b.joint) and is_instance_valid(b.p):
			Fx.current.burst("debris", (b.p as Node3D).global_position, 9, (Vector3.UP + h * 0.3).normalized(), 0.8, spill[b.joint])
	if style == "study":
		for b: Dictionary in bodies:
			if b.joint == "folio" and is_instance_valid(b.p):
				pages = Pages.new()
				var calm := is_instance_valid(DuelMatch.current) and is_instance_valid(DuelMatch.current.court) and DuelMatch.current.court.prefers_reduced_motion()
				get_parent().add_child(pages)
				pages.scatter((b.p as Node3D).global_position, h, fling(J), Tuning.arr("party.furniture_pages")[1 if calm else 0], calm)
				Sfx.play("whoosh", at, 0.35)


func _physics_process(dt: float) -> void:
	age += dt
	_loose(age)
	_climb_out(dt)
	for b: Dictionary in bodies:
		if is_instance_valid(b.p) and not (b.p as RigidBody3D).freeze and (b.p as RigidBody3D).is_inside_tree():
			_watch(b)
	if age >= Tuning.f("party.furniture_watch_s"):
		_rest()


## He gets up out of it, and what lies on him and under him slides off: a leg set down among boards and broken paving with
## the whole man behind it shot them up to head height, as if it had all burst a second time. Only near him, only while he
## rises and a moment after, and nothing that is still flying from the crash.
func _climb_out(dt: float) -> void:
	if age < 0.7 or not is_instance_valid(Combat.current):
		return
	var most := Tuning.arr("party.furniture_climb")
	for f: Variant in Combat.current.fighters:      # (one of them may be gone by now)
		if not is_instance_valid(f) or not f.is_inside_tree() or not get_parent().is_ancestor_of(f):
			continue
		var id: int = f.get_instance_id()
		if f.state == "rising":
			_up[id] = float(most[3])
		elif f.state != "stand":
			_up.erase(id)
		if not _up.has(id) or float(_up[id]) <= 0.0:
			continue
		_up[id] = float(_up[id]) - dt
		var at: Vector3 = f.torso.global_position
		for p: Variant in Breakable.pieces:   # (what had gone to sleep under him too)
			if not is_instance_valid(p) or not p is RigidBody3D or p.freeze or not p.is_inside_tree() or Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() > float(most[0]):
				continue
			var v: Vector3 = p.linear_velocity
			# A broken flagstone that lies there bears him, he does not lift it: every push of a leg added to the last.
			if p.mass > float(most[4]) and v.length() < 0.5 and is_instance_valid(Debris.current) and not Debris.stood_on(p).is_empty():
				Debris.current._fix(p)
				continue
			var flat := Vector2(v.x, v.z).limit_length(float(most[1]))
			p.linear_velocity = Vector3(flat.x, minf(v.y, float(most[2])), flat.y)
			p.angular_velocity = (p.angular_velocity as Vector3).limit_length(float(most[2]) * 5.0)


## Those held a beat go when their moment (`until`) has come.
func _loose(until: float) -> void:
	for i in range(_late.size() - 1, -1, -1):
		var l: Array = _late[i]
		if until < float(l[0]):
			continue
		if is_instance_valid(l[1]):
			var p: RigidBody3D = l[1]
			p.gravity_scale = 1.0
			p.linear_velocity += l[2]
			p.angular_velocity += l[3]
			cues.append(["late " + _joint_of(p), age])
		_late.remove_at(i)


func _joint_of(p: Object) -> String:
	for b: Dictionary in bodies:
		if is_same(b.p, p):
			return b.joint
	return ""


func _solid_again(b: Dictionary) -> void:
	b.rising = false
	var as_: Array = (b.p as RigidBody3D).get_meta(&"solid_as")
	(b.p as RigidBody3D).collision_layer = as_[0]
	(b.p as RigidBody3D).collision_mask = as_[1]


## What this piece truly ran into since the last step.
func _watch(b: Dictionary) -> void:
	var p: RigidBody3D = b.p
	var before: Vector3 = b.v
	b.v = p.linear_velocity
	if b.rising and p.linear_velocity.y <= 0.0:
		_solid_again(b)
	if (b.met and not chain) or age > 3.0:
		return
	var st := PhysicsServer3D.body_get_direct_state(p.get_rid())
	if st == null:
		return
	for i in st.get_contact_count():
		var other := st.get_contact_collider_object(i)
		if not (other is StaticBody3D) and (not (other is RigidBody3D) or b.rising or age < 0.5):   # (or on a board already lying)
			continue
		var n := st.get_contact_local_normal(i)
		var into := -before.dot(n)
		if not b.met and into > 0.7 and n.y > 0.4 and age > 0.12:
			b.met = true
			_landed(b.joint, st.get_contact_collider_position(i), into)
			if b.alone and into > CHINA_MPS and String(b.joint).rstrip("0123456789") in CHINA:
				_shatter(b, st.get_contact_collider_position(i))
				return
		if chain and other is Breakable and _may_strike(other):
			var J := p.mass * into
			if J < Tuning.f("party.furniture_chain_min_J"):
				continue
			strikes -= 1
			chain = strikes > 0
			chained = other
			other.set_meta(&"chain_struck", true)
			cues.append(["chain " + b.joint, age])
			(other as Breakable).struck(st.get_contact_collider_position(i), minf(J, Tuning.f("party.furniture_chain_max_J")), before.normalized())
			if not chained.broken:
				chained.remove_meta(&"chain_struck")
			return


## Another prop standing by itself: no floor, wall or column drum of the court's own masonry, nor what it came from.
func _may_strike(b: Breakable) -> bool:
	return b.get_instance_id() != _own and not b.broken and b.structure == null and b.node < 0 and not b.is_queued_for_deletion()


## China that came down alone: shards, what was in it, and nothing of it left whole.
func _shatter(b: Dictionary, at: Vector3) -> void:
	cues.append(["shatter " + b.joint, age])
	var p: RigidBody3D = b.p
	var large := String(b.joint) == "pot"
	if not Breakable.quiet and is_instance_valid(Fx.current):
		Sfx.play("shatter", at, 0.6 if large else 0.35)
		Fx.current.burst("debris", at + Vector3.UP * 0.05, 22 if large else 11, Vector3.UP, 0.9, GLAZE)
		var wet: Variant = (SPILL.get(style, {}) as Dictionary).get(b.joint)
		if wet != null:
			Fx.current.burst("debris", at + Vector3.UP * 0.05, 14 if large else 6, Vector3.UP, 0.7, wet)
	p.freeze = true
	p.collision_layer = 0
	p.visible = false
	p.queue_free()


func _landed(joint: String, at: Vector3, into: float) -> void:
	cues.append(["land " + joint, age])
	if Breakable.quiet:
		return
	match joint:
		"pot":
			Sfx.play("thud", at, 0.55)
			_clink(at, 0, 0.45, 0.62)
		"cup":
			_clink(at, 0, 0.8, 1.0)
		"saucer":
			_clink(at, 1, 0.4, 1.18)
		"fish":
			Sfx.play("flat", at, 0.8)
		"sprout":
			Sfx.play("thud", at, 0.3)
			_clink(at, 1, 0.6, 0.7)
		"snowman":
			Sfx.play("flat", at, 0.5)
			Sfx.play("thud", at, 0.35)
		"retort", "can", "kettle":
			Sfx.play("thud", at, 0.5)
			_clink(at, 1, 0.5, 0.45)
		_:
			if joint.begins_with("block") and _taps < 5:
				_taps += 1
				Sfx.play("thud", at, clampf(into * 0.1, 0.25, 0.6))
				_clink(at, 1, clampf(into * 0.08, 0.15, 0.45), 0.5)
			elif joint == "saw" or joint.begins_with("skate"):
				_clink(at, 1, 0.5, 1.5)
			elif joint.begins_with("flask") or joint.begins_with("jar"):
				_clink(at, 0, 0.7 if joint == LAST.get(style) else 0.35, 0.85)
			elif _taps < 5 and into > 1.5:
				_taps += 1
				Sfx.play("flat" if joint.left(4) in ["book", "foli", "frui", "melo", "pump", "spra", "awna", "awnb"] else "chop", at, clampf(into * 0.09, 0.2, 0.55))


## China on stone: a few partials that do not agree, gone in a sixth of a second (made here, once).
func _clink(at: Vector3, take_: int, gain: float, pitch: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(Sfx):
		return
	if _clinks.is_empty():
		for k in 2:
			_clinks.append(_ring([2630.0, 4170.0, 6890.0, 9140.0] if k == 0 else [3120.0, 4680.0, 7310.0, 9760.0]))
	var a := AudioStreamPlayer3D.new()
	a.stream = _clinks[take_]
	a.bus = "SFX"
	a.max_distance = 40.0
	a.unit_size = 14.0
	a.pitch_scale = pitch
	a.volume_db = linear_to_db(clampf(gain * float(Sfx.volume), 0.01, 1.0))
	a.finished.connect(a.queue_free)
	add_child(a)
	a.global_position = at
	a.play()
	cues.append(["clink", age])


static func _ring(partials: Array) -> AudioStreamWAV:
	var n := int(RATE * 0.17)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in partials.size():
			s += sin(TAU * float(partials[k]) * t) * exp(-t * (24.0 + 13.0 * k)) * (0.42 / (1.0 + 0.55 * k))
		s += sin(t * 91000.0) * 0.18 * exp(-t * 900.0)
		s *= minf(1.0, t * 3000.0) * minf(1.0, (n - i) / 200.0)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


## The scene is over; the wreck stays where it lies, and is the court's rubble from here on (Debris: its budget, its heaps).
## Nothing may still be waiting in the air for its moment, nor rising with no solid: no step comes after this one.
func _rest() -> void:
	set_physics_process(false)
	_loose(INF)
	for b: Dictionary in bodies:
		if b.rising and is_instance_valid(b.p):
			_solid_again(b)
	get_tree().create_timer(1.5, false, true).timeout.connect(queue_free)   # (its last clink may still ring)


## Loose pages: thin leaves that shoot up with the book, lose their speed to the air and come rocking down. One mesh many
## times over; they touch nothing.
class Pages extends MultiMeshInstance3D:
	const LIFE := 4.2
	var age := 0.0
	var leaves: Array = []   # [position, velocity, phase, turn, lies]
	var calm := false

	static func leaf() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var put := func(c: Vector3, s: Vector3, ink: Color) -> void:
			for face in 6:
				var ax := face >> 1
				var n := Vector3.ZERO
				n[ax] = 1.0 if face % 2 == 0 else -1.0
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 1.0
				var v := n.cross(u)
				for q: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
					st.set_color(ink)
					st.set_normal(n)
					st.add_vertex(c + (n + u * q.x + v * q.y) * s * 0.5)
		put.call(Vector3.ZERO, Vector3(0.16, 0.008, 0.22), Color(1, 1, 1))
		for side: float in [-1.0, 1.0]:
			for k in 4:
				put.call(Vector3(-0.012 * (k % 2), 0.005 * side, -0.066 + 0.044 * k), Vector3(0.11 - 0.02 * (k % 2), 0.004, 0.014), Color(0.24, 0.17, 0.2))
		return st.commit()

	func scatter(at: Vector3, h: Vector3, s: float, count: int, calm_: bool) -> void:
		calm = calm_
		name = "LoosePages"
		add_to_group(DEBRIS)
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = leaf()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.9
		material_override = mat
		multimesh.instance_count = count
		custom_aabb = AABB(at - Vector3.ONE * 6.0, Vector3.ONE * 12.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([at.snappedf(0.01), count])
		var side := Vector3.UP.cross(h)
		for i in count:
			var v := h * rng.randf_range(0.2, 1.0) * s + side * rng.randf_range(-2.6, 2.6) + Vector3.UP * rng.randf_range(2.2, 6.2)
			leaves.append([at + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0, 0.2), rng.randf_range(-0.2, 0.2)), v, rng.randf() * TAU, rng.randf_range(-3.0, 3.0), 0.0])
			multimesh.set_instance_color(i, Color(0.95, 0.89, 0.75).lerp(Color(1, 0.97, 0.88), rng.randf()))
		_draw_leaves()

	func _process(dt: float) -> void:
		age += dt
		if age >= LIFE:
			queue_free()
			return
		for l: Array in leaves:
			var p: Vector3 = l[0]
			if p.y <= 0.03:
				l[4] = minf(1.0, float(l[4]) + dt * 6.0)
				continue
			var v: Vector3 = l[1]
			var sway := Vector3(cos(l[2]), 0, sin(l[2])) * sin(age * 3.4 + float(l[2])) * (0.0 if calm else 1.1)
			v = v.lerp(Vector3.DOWN * 1.05 + sway, 1.0 - exp(-dt * 2.6))
			l[1] = v
			l[0] = Vector3(p.x + v.x * dt, maxf(0.03, p.y + v.y * dt), p.z + v.z * dt)
		_draw_leaves()

	func _draw_leaves() -> void:
		var shrink := 1.0 - smoothstep(LIFE - 0.6, LIFE, age)
		for i in leaves.size():
			var l: Array = leaves[i]
			var up := 1.0 - float(l[4])
			var tilt := (0.15 if calm else 0.75) * up * sin(age * 3.4 + float(l[2]))
			var b := Basis(Vector3.UP, float(l[2]) + (0.0 if calm else float(l[3]) * minf(age, 1.6)) ) * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.BACK, tilt * 0.6)
			multimesh.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * maxf(0.001, shrink)), l[0]))
