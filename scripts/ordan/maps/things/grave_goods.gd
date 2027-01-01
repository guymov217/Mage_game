extends Node3D
## What lies in the graveyard's tombs (the stone angel's among them), dealt anew every round from the round's own seed, the same
## on every machine: nothing, a skeleton, or a dead wizard, old and dried, in a faded robe. Bones and body are ordinary matter:
## they fall, break, are struck, blown about and thrown like all rubble and all dead, each machine its own; they fight nobody.
##   the gag   he who was thrown into a tomb with a skeleton comes up with its skull in his empty hand, looks at it and lets it
##             fall; or with a bony arm round his shoulders. By the tomb's own clock, so that everybody sees it at once.
const Art := preload("res://scripts/ordan/maps/things/grave_art.gd")
const Look := preload("res://scripts/ordan/look/look_data.gd")
enum { EMPTY, BONES, BODY }
const ROBES := ["stone", "ash_brown", "lichen", "dusty_rose"]
const SITS := {   # the tenant sits: bone -> [turn about x, about y, where its own joint goes] (his own frame, his face to +z)
	"hips": [Vector3(0, 0.96, 0), 0.0, Vector3(0, 0.14, -0.06)], "ribs": [Vector3(0, 1.04, -0.05), 0.12, Vector3(0, 0.23, -0.10)],
	"thighl": [Vector3(-0.12, 0.9, 0), -2.75, Vector3(-0.12, 0.13, -0.02)], "thighr": [Vector3(0.12, 0.9, 0), -2.65, Vector3(0.12, 0.13, -0.02)],
	"shinl": [Vector3(-0.12, 0.44, 0), 0.0, Vector3(-0.13, 0.50, 0.13)], "shinr": [Vector3(0.12, 0.44, 0), 0.1, Vector3(0.13, 0.48, 0.15)],
	"armr": [Vector3(0.24, 1.42, 0), -0.5, Vector3(0.23, 0.61, -0.06)], "arml": [Vector3(-0.24, 1.42, 0), -0.75, Vector3(-0.23, 0.61, -0.06)],
}
const KG := {"skull": 1.6, "ribs": 2.6, "hips": 2.0}
const LIE_OFF_M := 0.95        # rubble nearer than this to the middle of a man who lies or rises does not press on him (unburden)
static var force := []        # tests and films: what is in the first, second, ... tomb of the map

var board: Node3D
var deal := {}                # thing -> EMPTY, BONES or BODY
var dead := {}                # thing -> Wizard
var bones := {}               # thing -> {bone: Bone}
var _keeps: Array = []        # {thing, bone, f, slot, side, from, to, how, let}
var _glances: Array = []      # (host) [the dead one, he who stands up beside him, the thing]
var _eased: Array = []        # (host) [Fighter, until (s), {the lumps let through: true}]
var _unmask: Array = []       # [Fighter of the dead, the one he lies on, until (the thing's age), thing, he is off him]


## One bone, or the two of an arm. It snaps in the middle where something hits it hard, and splinters fly.
class Bone extends Breakable.Piece:
	var id := ""
	var lumps: Array = []
	var held := false
	var _v := Vector3.ZERO

	func _physics_process(dt: float) -> void:
		if held or freeze:
			_v = Vector3.ZERO
			return
		super(dt)
		var jolt := linear_velocity - _v
		_v = linear_velocity
		if age > 0.2 and jolt.length() > float(Tuning.value("party.graves").snap_mps):
			_snap(jolt)

	func _snap(jolt: Vector3) -> void:
		DustFx.specks(global_position, -jolt.normalized(), 2.0, Color("cdbf98"), 20.0)
		Sfx.play("crack", global_position, 0.5)
		if lumps.size() < 2:
			return
		var parts := []
		for c: Node in get_children():
			if c is CollisionShape3D:
				parts.append(c)
		if parts.size() < 2:
			return
		var other := Bone.new()
		other.id = id
		other.lumps = [lumps.pop_back()]
		Art._outfit(other, mass * 0.5)
		mass *= 0.5
		get_parent().add_child(other)
		var cs: CollisionShape3D = parts[-1]
		other.global_transform = global_transform * cs.transform
		for c: Node in get_children():
			if (c is CollisionShape3D or c is MeshInstance3D) and (c as Node3D).transform.is_equal_approx(cs.transform) and c != cs:
				remove_child(c)
				other.add_child(c)
				(c as Node3D).transform = Transform3D.IDENTITY
		remove_child(cs)
		other.add_child(cs)
		cs.transform = Transform3D.IDENTITY
		other.linear_velocity = linear_velocity + global_basis.y * 0.8
		other.angular_velocity = angular_velocity + Vector3(2.0, 1.0, -2.0)
		other._v = other.linear_velocity
		Debris.count(other)


static func num(key: String) -> float:
	return float(Tuning.value("party.graves")[key])


## Dealt over all the tombs of the map: never all alike. The dead wizards are made here, before the fight, and wait unseen.
static func deal_out(b: Node3D, tombs: Array) -> Node3D:
	var g := new()
	g.name = "GraveGoods"
	g.board = b
	b.add_child(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("graves %d" % b.court.build_seed)
	var n := tombs.size()
	var kinds := []
	var bodies := 0 if n < 2 else (3 if n >= 12 else clampi(rng.randi_range(1, 2), 1, n - 1))
	var skeletons := clampi(roundi(n * rng.randf_range(0.36, 0.5)), 1, maxi(1, n - bodies))
	for i in n:
		kinds.append(BODY if i < bodies else (BONES if i < bodies + skeletons else EMPTY))
	for i in range(n - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var was: int = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = was
	for i in n:
		g.deal[tombs[i]] = force[i] if i < force.size() else kinds[i]
		tombs[i].goods = g
	return g


## Nobody at home: one old moth comes up out of the dust, looks round, and sits down on the head of him who came in until he
## walks off. Only for the eye, each machine its own.
class Moth extends Node3D:
	var _wings: Array = []
	var _f: Fighter
	var _from := Vector3.ZERO
	var _t := 0.0
	var _sat := 0.0
	var _v := Vector3.UP * 0.5

	func fly(t: Node3D, f: Fighter) -> void:
		_f = f
		scale = Vector3.ONE * 1.5
		_from = t.global_position + Vector3.UP * 0.55
		_t = -0.7 if t.kind == "grave" else -2.3
		top_level = true
		visible = false
		global_position = _from
		var shades := [Color("d9d0ba"), Color("a8997c"), Color("6f6250")]
		for side: float in [-1.0, 1.0]:
			var wing := Node3D.new()
			for c: Array in [[0.05, 0.035, 0.07, 0.07, 0], [0.11, 0.05, 0.06, 0.06, 1], [0.05, -0.04, 0.06, 0.06, 1], [0.09, 0.03, 0.02, 0.02, 2]]:
				wing.add_child(_box(Vector3(float(c[2]), 0.010 if c[4] != 2 else 0.014, float(c[3])), Vector3(side * float(c[0]), 0, float(c[1])), shades[c[4]]))
			add_child(wing)
			_wings.append([wing, side])
		add_child(_box(Vector3(0.028, 0.028, 0.10), Vector3.ZERO, shades[2]))

	func _box(size: Vector3, at: Vector3, colour: Color) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.roughness = 1.0
		b.material = mat
		m.mesh = b
		m.position = at
		return m

	func _process(dt: float) -> void:
		_t += dt
		if _t < 0.0:
			return
		visible = true
		var goal := _from + Vector3(sin(_t * 3.1) * 0.45, minf(1.5, 0.2 + _t * 0.7) + 0.08 * sin(_t * 9.0), cos(_t * 3.1) * 0.45)
		var sits := false
		if is_instance_valid(_f) and _f.alive and _f.state == "stand" and _sat < 2.6 and not _f.head.severed:
			goal = _f.head.global_position + Vector3.UP * (_f.head.half_ext.y + 0.03)
			sits = global_position.distance_to(goal) < 0.07
			_sat += dt if sits else 0.0
		elif _sat > 0.0 or _t > 5.0:
			goal = global_position + Vector3(sin(_t * 2.0), 1.2, cos(_t * 2.0))
			if _t > 11.0:
				queue_free()
		if sits:
			global_position = goal
			_v = Vector3.ZERO
		else:
			var gap := goal - global_position
			_v = _v.lerp((gap * 4.0).limit_length(2.0), 1.0 - exp(-7.0 * dt))
			global_position += _v * dt
			if _v.slide(Vector3.UP).length() > 0.05:
				rotation.y = lerp_angle(rotation.y, atan2(_v.x, _v.z), 1.0 - exp(-6.0 * dt))
		var beat := sin(_t * 34.0) * 0.95 + 0.25 if not sits else 0.85 + 0.3 * sin(_t * 4.0)      # (it sits with its wings up, and breathes)
		for w: Array in _wings:
			w[0].rotation.z = float(w[1]) * beat


## Once the living are there: the dead of this round.
func wake() -> void:
	var n := 0
	for t: Node3D in deal:
		if deal[t] == BODY:
			dead[t] = _corpse(t, n)
			n += 1


## What is in it this time. (Where a tomb stands again in the open arena its tenant has been used: bones, or nothing.) By the
## tomb's own row, never by what this machine has seen: a guest may have come after it was opened before.
func inside(t: Node3D) -> int:
	var kind: int = deal.get(t, EMPTY)
	var before: int = int(t.extra) / t.USED
	return kind if before == 0 else posmod(kind + before, 2)


## The host, as it is set off: for the tomb's `extra`, in units of its USED. 0: never opened before; then 1 and 2 by turns.
static func used(t: Node3D) -> int:
	var n: int = t.get_meta(&"opened", 0)
	return 0 if n == 0 else 1 + (n - 1) % 2


func _corpse(t: Node3D, n: int) -> Wizard:
	var look := Look.clean({"frame": "spare", "face": "old_long", "hat": ["crooked", "long_droop", "wide_fold"][n % 3], "skin": "s7", "hair_c": "white", "beard_c": "white",
		"robe": ROBES[(absi(board.court.build_seed) + n) % ROBES.size()], "trim": "ash", "lining": "oat", "sash": "ash", "boots": "grey", "wood": "ash"})
	var at: Transform3D = t.bed()
	var w := Wizard.spawn(board.court, at.origin, at * Vector3(0, 0, 1), Color.WHITE, -1, "earth", "GraveWizard%d" % n, "adept", look)
	var f := w.f
	for side: String in ["R", "L"]:
		var wand: Variant = f.weapons.get(side)
		f.release(side)
		if is_instance_valid(wand):
			wand.queue_free()
	f.untouchable = false
	f.blood = 0.0
	f.die("grave")
	# Laid as the tomb wants him: all of him turned as one.
	var turn: Transform3D = at * Transform3D(Basis(Vector3.UP, atan2(at.basis.z.x, at.basis.z.z)), at.origin).affine_inverse()
	for q: Node in w.find_children("*", "RigidBody3D", true, false):
		(q as Node3D).global_transform = turn * (q as Node3D).global_transform
	w.visible = false
	w.process_mode = Node.PROCESS_MODE_DISABLED
	return w


# ------------------------------------------------------------------------------------------------------ it is opened

## Everywhere, as it bursts. `v`: what of the blow reaches them; `f`: who came in (null: nobody).
func open(t: Node3D, v: Vector3, f: Fighter, quiet := false) -> void:
	var kind := inside(t)
	t.set_meta(&"opened", int(t.get_meta(&"opened", 0)) + 1)
	match kind:
		EMPTY:
			if not quiet and DisplayServer.get_name() != "headless":
				var moth := Moth.new()
				board.add_child(moth)
				moth.fly(t, f)
		BONES: _spill(t, v, f, quiet)
		BODY:
			var w: Variant = dead.get(t)
			if not is_instance_valid(w):
				return
			w.visible = true
			w.process_mode = Node.PROCESS_MODE_INHERIT
			for q: VoxelPart in w.f.parts:
				if is_instance_valid(q):
					q.linear_velocity = v * num("body_k") + Vector3.UP * 0.4
					if f != null and not quiet and t.kind == "grave":
						# He who comes in takes his legs, and he folds down over him (_nuzzle).
						q.linear_velocity = v.normalized() * lerpf(1.2, -1.3, clampf((q.global_position.y - t.global_position.y) / 1.6, 0.0, 1.0)) + Vector3.UP * 0.8
					if f != null and not quiet:
						q.collision_mask |= VoxelPart.LAYER_BODY   # (he comes to lie ON him; let through before he has to rise)
			if f != null and not quiet:
				_unmask.append([w.f, f, num("off_him_s"), t, false])
				_glances.append([w.f, f, t])


func _spill(t: Node3D, v: Vector3, f: Fighter, quiet := false) -> void:
	var at: Transform3D = t.seat_of()
	var set_ := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bones %d %d" % [board.court.build_seed, board.things.find(t)])
	for id: String in ["hips", "ribs", "thighl", "thighr", "shinl", "shinr", "arml", "armr", "skull"]:
		var where: Transform3D
		if id == "skull":
			where = at * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.86, -0.02))
		else:
			var s: Array = SITS[id]
			where = at * Transform3D(Basis(Vector3.RIGHT, s[1]), s[2]) * Transform3D(Basis.IDENTITY, -(s[0] as Vector3))
		var push := v * rng.randf_range(0.35, 0.8) + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(0.3, 1.5), rng.randf_range(-0.7, 0.7))
		if f != null and not quiet:
			push = _toss(t, id, set_.size(), where, rng)
		var spin := Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		set_[id] = _bone(id, where, push, spin)
		if f != null and not quiet:
			_clear_of_stone(set_[id], t)
	bones[t] = set_
	if f != null and is_instance_valid(f):
		_keep(t, set_, f, rng.randf() < 0.62)


## Up and apart, and down again on him who came in: the skull last, on his chest. Of those in the angel's tomb every other one
## leaves it by the hole.
func _toss(t: Node3D, id: String, n: int, where: Transform3D, rng: RandomNumberGenerator) -> Vector3:
	var way: Vector3 = t.way()
	var aside := way.cross(Vector3.UP)
	var takes := rng.randf_range(0.55, 0.85) if id != "skull" else 0.95
	var to := t.global_position + way * rng.randf_range(-0.35, 0.4) + aside * rng.randf_range(-0.4, 0.4) + Vector3.UP * 0.55
	if t.kind != "grave":
		takes = rng.randf_range(0.3, 0.42)
		to = t.global_position + way * rng.randf_range(-0.5, 0.2) + aside * rng.randf_range(-0.3, 0.3) + Vector3.UP * 0.45
		if n % 2 == 1:
			to = t.global_position - way * rng.randf_range(1.5, 1.9) + aside * rng.randf_range(-0.7, 0.7) + Vector3.UP * 0.1
	return (to - where.origin) / takes + Vector3.UP * 4.9 * takes


## Rubble that does not press on him who came in, from `after` (the thing's age, s) till he is on his feet: he neither lies on a heap
## in there nor climbs up against one.
func spare(b: RigidBody3D, t: Node3D, after := 0.0) -> void:
	if after <= 0.0:
		_bodies(b.get_instance_id(), false)
	else:
		later(after, _bodies.bind(b.get_instance_id(), false))
	later(maxf(0.1, num("spare_s") - board.age_of(t)), _bodies.bind(b.get_instance_id(), true))


## (By its number: a lump may be gone by then, and a callable that holds a freed thing is an error every time.)
func later(s: float, what: Callable) -> void:
	get_tree().create_timer(s, false, true).timeout.connect(what)


func _bodies(id: int, on: bool) -> void:
	var b := instance_from_id(id) as RigidBody3D
	if b != null and not on:
		b.collision_mask &= ~VoxelPart.LAYER_BODY
	elif b != null and b.collision_layer != 0:
		b.collision_mask |= VoxelPart.LAYER_BODY


## The host: he whom the stone felled lies under what it burst into. It has struck him; now none of the rubble about him presses
## on him till he is on his feet, `most` seconds at the longest, and then not before he is clear of it.
func unburden(f: Fighter, most: float) -> void:
	_eased.append([f, most, {}])


func _unburden(dt: float) -> void:
	for i in range(_eased.size() - 1, -1, -1):
		var e: Array = _eased[i]
		e[1] -= dt
		var f: Fighter = e[0] if is_instance_valid(e[0]) else null
		var there := f != null and f.torso != null and f.is_inside_tree()
		var lies: bool = there and f.alive and f.state in ["down", "rising"] and e[1] > 0.0
		if lies:
			for b: Variant in Breakable.pieces:
				if is_instance_valid(b) and b is RigidBody3D and b.collision_mask & VoxelPart.LAYER_BODY != 0 and _near(b, f):
					_bodies(b.get_instance_id(), false)
					e[2][b.get_instance_id()] = true
			continue
		for id: int in e[2].keys():
			var b := instance_from_id(id) as RigidBody3D
			if b == null or not there or not _near(b, f) or e[1] < -3.0:
				_bodies(id, true)
				e[2].erase(id)
		if e[2].is_empty():
			_eased.remove_at(i)


static func _near(b: Node3D, f: Fighter) -> bool:
	return b.global_position.distance_squared_to(f.torso.global_position) < LIE_OFF_M * LIE_OFF_M \
		or b.global_position.distance_squared_to((f.by_name["thighL"] as Node3D).global_position) < LIE_OFF_M * LIE_OFF_M


## (grave.gd) The dead man who stood among these lumps is clear of them now.
func solid_to_the_dead(ids: Array) -> void:
	for id: int in ids:
		var b := instance_from_id(id) as RigidBody3D
		if b != null:
			b.collision_mask |= VoxelPart.LAYER_CORPSE


## It comes out from among the lumps before they are solid to it.
func _clear_of_stone(b: Bone, t: Node3D) -> void:
	var layer := b.collision_layer
	var mask := b.collision_mask
	b.collision_layer = 0
	b.collision_mask = 0
	later(0.3, _solid_again.bind(b.get_instance_id(), layer, mask, t))


func _solid_again(id: int, layer: int, mask: int, t: Node3D) -> void:
	var b := instance_from_id(id) as Bone
	if b != null and not b.held:
		b.collision_layer = layer
		b.collision_mask = mask
		spare(b, t, 0.0 if t.kind != "grave" else 1.0)


func _bone(id: String, at: Transform3D, v: Vector3, spin: Vector3) -> Bone:
	var b := Bone.new()
	b.id = id
	b.lumps = [0, 1] if id != "hips" else [0]
	if not id.begins_with("arm"):
		Art.fling(board.court, id, b.lumps, at, v, spin, float(KG.get(id, 0.9)), b)
		return b
	# An arm: the upper one as it hangs, the lower bent at the elbow, one body.
	var side := id.right(1)
	b.lumps = [0, 1, 2, 3]
	Art._outfit(b, 1.5)
	b.set_meta("litres", 2.0)
	board.court.add_child(b)
	var out := -1.0 if side == "l" else 1.0
	var elbow := Vector3(out * 0.29, 1.09, 0)
	b.global_transform = at * Transform3D(Basis.IDENTITY, elbow)
	for n in 2:
		Art.dress(b, "upper" + side, n, Transform3D(Basis.IDENTITY, Art.part("upper" + side).lumps[n].c - elbow))
	var bend := Transform3D(Basis(Vector3.RIGHT, -1.15))
	for n in 2:
		Art.dress(b, "fore" + side, n, bend * Transform3D(Basis.IDENTITY, Art.part("fore" + side).lumps[n].c - elbow))
	b.linear_velocity = v
	b.angular_velocity = spin
	ChunkSound.knocker(b, "stone", 2.0)
	Debris.count(b)
	return b


# --------------------------------------------------------------------------------------------- what he comes up with

func _keep(t: Node3D, set_: Dictionary, f: Fighter, skull: bool) -> void:
	var w: Wizard = f.get_parent() as Wizard
	if w == null:
		return
	var side := CastBody.other(w.wand_side())
	if skull and (not CastBody.hand_there(w, side) or f.arm_broken(side)):
		skull = false
	var it: Bone = set_["skull" if skull else ("arml" if side == "L" else "armr")]
	Breakable.pieces.erase(it)      # (the rubble's budget may not fix or sink it before he has had it)
	Debris.forget(it)
	_keeps.append({"thing": t, "bone": it, "f": f, "w": w, "side": side,
		"how": "skull" if skull else "arm", "from": num("keep_from_s"), "to": num("skull_to_s") if skull else num("arm_to_s"), "on": false, "k": 0.0, "start": Transform3D.IDENTITY})


## (Tests) what he is holding now, "" nothing.
func kept(f: Fighter) -> String:
	for k: Dictionary in _keeps:
		if k.f == f and k.on:
			return k.how
	return ""


func _physics_process(dt: float) -> void:
	for i in range(_unmask.size() - 1, -1, -1):
		var u: Array = _unmask[i]
		var age_: float = board.age_of(u[3])
		var both: bool = is_instance_valid(u[0]) and is_instance_valid(u[1])
		if both and not u[4] and age_ < float(u[2]) and (u[1] as Fighter).state == "down":
			_nuzzle(u[0], u[1], age_, dt)
			continue
		if both and not u[4]:
			# He is shrugged off, to one side, and is in nobody's way while the other gets up.
			u[4] = true
			var off: Vector3 = (u[3].way() as Vector3).cross(Vector3.UP) * (1.7 if board.things.find(u[3]) % 2 == 0 else -1.7) + Vector3.UP * 1.5
			for q: VoxelPart in (u[0] as Fighter).parts:
				if is_instance_valid(q):
					q.linear_velocity = off
			_pass(u[0], u[1], true)
		if both and (u[1] as Fighter).alive and (u[1] as Fighter).state != "stand" and age_ < num("spare_s") + 1.0:
			continue
		if both:
			_pass(u[0], u[1], false)
		_unmask.remove_at(i)
	if not board._replica:
		_unburden(dt)
		_glance()
	for i in range(_keeps.size() - 1, -1, -1):
		var k: Dictionary = _keeps[i]
		if not is_instance_valid(k.bone) or not is_instance_valid(k.f) or not is_instance_valid(k.w):
			_keeps.remove_at(i)
			continue
		var age: float = board.age_of(k.thing)
		var f: Fighter = k.f
		if age < float(k.from):
			continue
		if not k.on:
			if (k.bone as Node).has_meta(&"taken") or (k.bone as RigidBody3D).freeze:
				_keeps.remove_at(i)
				continue
			k.on = true
			k.start = k.bone.global_transform
			k.bone.held = true
			k.bone.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			k.bone.freeze = true
			k.bone.collision_layer = 0
			k.bone.collision_mask = 0
		if age >= float(k.to) or not f.alive or (k.how == "skull" and (f.arm[k.side].fore as VoxelPart).severed):
			_let(k)
			_keeps.remove_at(i)
			continue
		k.k = minf(1.0, float(k.k) + dt / 0.35)
		if not board._replica:
			_gesture(k, age)


func _pass(a: Fighter, b: Fighter, on: bool) -> void:
	for p: VoxelPart in a.parts:
		for q: VoxelPart in b.parts:
			if is_instance_valid(p) and is_instance_valid(q):
				if on:
					p.add_collision_exception_with(q)
				else:
					p.remove_collision_exception_with(q)


## Limp as he is, he comes down with his face by the face of him who came in: his head leads, the rest of him follows it.
func _nuzzle(dead_: Fighter, f: Fighter, age: float, dt: float) -> void:
	if age < 0.25 or dead_.head.severed or f.head.severed:
		return
	var want := ((f.head.global_position + Vector3.UP * 0.26 - dead_.head.global_position) * 5.0).limit_length(1.6)
	dead_.head.linear_velocity += (want - dead_.head.linear_velocity).limit_length(9.0 * dt)


## The host: on his feet he looks at who lies there. Whatever he does comes first.
func _glance() -> void:
	for i in range(_glances.size() - 1, -1, -1):
		var g: Array = _glances[i]
		var there: bool = is_instance_valid(g[0]) and is_instance_valid(g[1])
		var f: Fighter = g[1] if there else null
		if not there or board.age_of(g[2]) > num("skull_to_s"):
			if there:
				f.gaze = null
			_glances.remove_at(i)
		elif f.state == "stand":
			var w := f.get_parent() as Wizard
			f.gaze = (g[0] as Fighter).head.global_position if w != null and w.aim_point == null and w.move_world.length_squared() < 1e-6 else null


func _process(_dt: float) -> void:
	for k: Dictionary in _keeps:
		if k.on and is_instance_valid(k.bone) and is_instance_valid(k.f):
			var at := _place(k)
			var s := smoothstep(0.0, 1.0, float(k.k))
			(k.bone as Node3D).global_transform = (k.start as Transform3D).interpolate_with(at, s)


## In his palm, its face to his; or round his neck from behind, the bony hand on his chest.
func _place(k: Dictionary) -> Transform3D:
	var f: Fighter = k.f
	if k.how == "skull":
		var fore: Node3D = f.arm[k.side].fore
		var palm := f.hand_world(k.side) + (f.hand_world(k.side) - fore.global_position).normalized() * 0.04 + Vector3.UP * 0.12
		var to := f.head.global_position - palm
		to = to.normalized() if to.length() > 0.05 else Vector3.BACK
		var up := Vector3.UP if absf(to.y) < 0.92 else f.torso.global_basis.z.normalized()
		return Transform3D(Basis.looking_at(-to, up), palm)
	# The elbow over his shoulder: the upper arm goes on behind his neck, the lower one hangs down before his chest.
	var out := 1.0 if k.side == "L" else -1.0
	var up_ := Vector3(-out * 0.85, 0.1, -0.5).normalized()
	var fore_ := (Vector3(0, -0.75, 0.66) + up_ * 0.41).normalized()
	fore_ = (fore_ - up_ * fore_.dot(up_)).normalized()
	var chest := f.torso.global_transform.orthonormalized()
	return chest * Transform3D(Basis(up_.cross(fore_), up_, fore_), Vector3(out * f.torso.half_ext.x * 0.7, f.torso.half_ext.y + 0.05, 0.03))


## The host: on his feet he lifts it before his face and looks it in the eyes. A step, a stroke or a blow comes first.
func _gesture(k: Dictionary, age: float) -> void:
	var w: Wizard = k.w
	var f: Fighter = k.f
	var free := f.state == "stand" and f.alive and f.reel_t <= 0.0 and w.aim_point == null and w.move_world.length_squared() < 1e-6 and w.dash_v.length_squared() == 0.0
	if not free or age > float(k.to) - 0.25:
		_hand_off(k)
		return
	if k.how == "skull":
		var front := f.head.global_transform.orthonormalized()
		w.hauled[k.side] = front * Vector3(0.10 if k.side == "L" else -0.10, -0.16, 0.42)
		k["hauled"] = w.hauled[k.side]
	f.gaze = (k.bone as Node3D).global_position
	k["gazed"] = true


func _hand_off(k: Dictionary) -> void:
	if k.has("hauled") and is_instance_valid(k.w) and k.w.hauled.get(k.side) == k.hauled:
		k.w.hauled.erase(k.side)
	k.erase("hauled")
	if k.get("gazed", false) and is_instance_valid(k.f):
		k.f.gaze = null
	k.gazed = false


func _let(k: Dictionary) -> void:
	_hand_off(k)
	var b: Bone = k.bone
	b.held = false
	b.freeze = false
	b.age = 0.0
	b.still = 0.0
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	var ahead: Vector3 = k.f.torso.global_basis.z.slide(Vector3.UP).normalized() if is_instance_valid(k.f) else Vector3.ZERO
	b.linear_velocity = ahead * (1.3 if k.how == "skull" else 0.4) + Vector3.UP * (1.1 if k.how == "skull" else 0.0)
	b.angular_velocity = Vector3(3.0, 1.0, -2.0)
	if not b.is_physics_processing():
		b.set_physics_process(true)
	Debris.count(b)


func _exit_tree() -> void:
	for k: Dictionary in _keeps:
		_hand_off(k)
