class_name Gaze
extends RefCounted
## The stare that turns a man to stone (Stone): the Basilisk's and Medusa's. Host only (the guests are told, and draw it: GazeFx).
## It is seen coming and it can be answered, by anyone: the eyes flare and a line of sick light is laid out in the air along where
## the stare will fall (WIND seconds), and where it is laid it stays; whoever is out of the line when the time is up is not touched,
## a wall or a shield in the way takes it, whoever is in it turns. Where the stare is aimed is the creature's own (its eyes and
## where its head points, and the man it picked out to look at), never a player's screen: the same on every machine.
##   Basilisk: one look, one limb (the one nearest the line) turned to stone, for good: it is the physician's to wake (Body.stone). (Only the campaign
##   has a physician: in any other mode that stone is the Basilisk's, as Medusa's is, and goes when it dies.)
##   Medusa: the stare is held, and sweeps after the man it began on; each STEP seconds he is in it another limb of him turns
##   (the stone climbs to the trunk last: a statue), and all of it lets go the moment she is dead (the stone's `stone_src` is hers).
##   Gust (the Griffin's and the Phoenix's): the same laid line, drawn as a cone of dust: its wings go up, and then beat, and whoever is in the cone
##   is driven back along it (more the nearer and the more in the middle he is), his feet off the sand, floored if it takes him close; a shield
##   held up takes half of it, a giant hardly stirs. It harms nothing: it is the beast's next move that does.

const SPECS := {
	# range (m), w0 and k: the line is w0 wide at the eyes and grows k to the metre; wind, hold, step, rest: seconds; bind: whether what it
	# turns lets go with it; track: how fast the held stare follows him (rad/s); statue: whether it goes on to the trunk
	"basilisk": {"range": 6.5, "w0": 0.5, "k": 0.1, "first": 4.0, "wind": 1.1, "hold": 0.0, "step": 0.0, "rest": 9.0, "bind": false, "track": 0.0, "statue": false},
	"medusa": {"range": 8.0, "w0": 0.55, "k": 0.12, "first": 3.0, "wind": 1.3, "hold": 3.2, "step": 0.8, "rest": 7.0, "bind": true, "track": 0.8, "statue": true},
	# effect "push": whoever is in it is driven back (dv: the speed it gives a man in the middle of it, close to the beast)
	"gust": {"range": 8.5, "w0": 0.9, "k": 0.4, "first": 5.0, "wind": 0.95, "hold": 0.0, "step": 0.0, "rest": 7.0, "bind": false, "track": 0.0, "statue": false, "effect": "push", "dv": 6.5},
}
## How wide, from the eyes' line, a man is looked for to begin a stare on (rad), before the line is laid.
const ACQUIRE := 0.55

var m   # the Match
var sources: Array = []   # the entities that stare
var states := {}          # entity id -> {phase: idle | wind | hold | rest, t, o, d, step}

func _init(match_) -> void:
	m = match_

## What a body stares as ("" for none): a Basilisk, a Griffin's or a Phoenix's gust, or a man whose type says he does (`mods.gaze`).
static func kind_of(f) -> String:
	if f == null:
		return ""
	if f is Beast:
		match String(f.species):
			"basilisk":
				return "basilisk"
			"griffin", "phoenix":
				return "gust"
		return ""
	var k = f.mods.get("gaze") if f.get("mods") is Dictionary else null
	return String(k) if k is String and SPECS.has(String(k)) else ""

func add(e: Dictionary) -> void:
	if not sources.has(e):
		sources.append(e)

## Where a body's eyes are and which way its head points.
static func eye_of(f) -> Array:
	if f is Beast:
		var h: VoxelPart = f.breath_part()
		return [h.global_transform * Vector3(0, 0.25 * h.half_ext.y, h.half_ext.z * 0.8), f.mouth_dir()]
	var hd: VoxelPart = f.head
	return [hd.global_transform * Vector3(0, 0.1 * hd.half_ext.y, hd.half_ext.z * 0.8), (PD.quat_of(hd) * Vector3(0, 0, 1)).normalized()]

## Whether the point `p` is in the line laid from `o` along `d`.
static func in_line(p: Vector3, o: Vector3, d: Vector3, spec: Dictionary) -> bool:
	var v := p - o
	var along := v.dot(d)
	if along < 0.5 or along > float(spec.range):
		return false
	return (v - d * along).length() <= float(spec.w0) + along * float(spec.k)

## The men a creature may turn: not its own side, men and not beasts, standing in the bout and not stone through already.
func _prey(e: Dictionary) -> Array:
	return m.entities.filter(func(x): return x.team != e.team and is_instance_valid(x.f) and x.f.alive and not (x.f is Beast) and not x.f.petrified and not x.get("harmless", false))

## Whether a wall (or the sand's edge) is between the eyes and the point.
func _walled(o: Vector3, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(o, p, VoxelPart.LAYER_WORLD)
	return not m.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Whether a shield he holds up takes the stare (what takes a blow along `d` at `p` takes this).
static func shielded(f, d: Vector3, p: Vector3) -> bool:
	for side in ["L", "R"]:
		var sh = f.weapons[side]
		if sh == null or not is_instance_valid(sh) or not sh.is_shield or sh.holder != f:
			continue
		var box: AABB = sh.local_box()
		if box.size == Vector3.ZERO:
			continue
		var inv: Transform3D = sh.global_transform.affine_inverse()
		if box.grow(sh.vs).intersects_segment(inv * (p - d * 0.7 * f.S), inv * p) != null:
			return true
	return false

## The men the line reaches: in it, no wall between, no shield.
func in_the_line(e: Dictionary, spec: Dictionary, o: Vector3, d: Vector3) -> Array:
	var out := []
	for x in _prey(e):
		var p: Vector3 = x.f.torso.global_position
		if in_line(p, o, d, spec) and not _walled(o, p) and not shielded(x.f, d, p):
			out.append(x)
	return out

func update(dt: float) -> void:
	for e in sources.duplicate():
		var f = e.f
		if not is_instance_valid(f) or not f.alive:
			if states.has(e.id) and String(states[e.id].phase) in ["wind", "hold"]:
				m.gaze_event(e, "off", Vector3.ZERO, Vector3.ZERO, 0.0)
			states.erase(e.id)
			sources.erase(e)
			continue
		var spec: Dictionary = SPECS[String(e.gaze)]
		var st: Dictionary = states.get(e.id, {})
		if st.is_empty():
			st = {"phase": "idle", "t": float(spec.first), "o": Vector3.ZERO, "d": Vector3.FORWARD, "step": 0.0, "aim_t": 0.0}
			states[e.id] = st
		st.t = float(st.t) - dt
		match String(st.phase):
			"idle":
				if float(st.t) <= 0.0 and (f is Beast or f.state == "stand") and not f.is_beaten() and not (String(spec.get("effect", "stone")) == "push" and _down(f)):
					_begin(e, spec, st)
			"wind":
				if float(st.t) <= 0.0:
					_fire(e, spec, st)
			"hold":
				_hold(e, spec, st, dt)
			"rest":
				if float(st.t) <= 0.0:
					st.phase = "idle"
					st.t = 0.0

## Whether a beast is down (on its belly, legs gone or bled out, or floored): it beats no wings.
static func _down(f) -> bool:
	return f is Beast and (float(f.down_t) > 0.0 or bool(f.collapsed_now))

## The first man in front of it (nearest) is looked at: the line is laid to him, from where the eyes are now, and stays.
func _begin(e: Dictionary, spec: Dictionary, st: Dictionary) -> void:
	var eye := eye_of(e.f)
	var o: Vector3 = eye[0]
	var fwd: Vector3 = eye[1]
	var best = null
	var bd := INF
	for x in _prey(e):
		var to: Vector3 = x.f.torso.global_position - o
		var dist := to.length()
		if dist < 1.0 or dist > float(spec.range) * 0.95:
			continue
		if fwd.angle_to(to) > ACQUIRE or _walled(o, x.f.torso.global_position):
			continue
		if dist < bd:
			bd = dist
			best = x
	if best == null:
		st.t = 0.25   # (nobody in front: look again in a moment)
		return
	st.phase = "wind"
	st.t = float(spec.wind)
	st.o = o
	st.d = ((best.f.torso.global_position - o)).normalized()
	st.who = best.id
	m.gaze_event(e, "wind", st.o, st.d, float(spec.wind))

func _fire(e: Dictionary, spec: Dictionary, st: Dictionary) -> void:
	_strike(e, spec, st)
	if float(spec.hold) > 0.0:
		st.phase = "hold"
		st.t = float(spec.hold)
		st.step = float(spec.step)
		m.gaze_event(e, "fire", st.o, st.d, float(spec.hold))
	else:
		st.phase = "rest"
		st.t = float(spec.rest)
		m.gaze_event(e, "fire", st.o, st.d, 0.0)
		m.gaze_event(e, "off", st.o, st.d, 0.0)

## The held stare: it follows the man it began on, turned as fast as it can (spec.track), from where its eyes are; every step more of the men in it turn.
func _hold(e: Dictionary, spec: Dictionary, st: Dictionary, dt: float) -> void:
	var eye := eye_of(e.f)
	st.o = eye[0]
	var who = m.entity_by_id(int(st.get("who", -1)))
	if who != null and is_instance_valid(who.f) and who.f.alive and not who.f.petrified:
		var want: Vector3 = (who.f.torso.global_position - st.o).normalized()
		var a: float = (st.d as Vector3).angle_to(want)
		if a > 0.001:
			st.d = (st.d as Vector3).slerp(want, minf(1.0, float(spec.track) * dt / a)).normalized()
	st.aim_t = float(st.aim_t) + dt
	if st.aim_t >= 0.12:
		st.aim_t = 0.0
		m.gaze_event(e, "aim", st.o, st.d, float(st.t))
	st.step = float(st.step) - dt
	if float(st.step) <= 0.0:
		st.step = float(spec.step)
		_strike(e, spec, st)
	if float(st.t) <= 0.0 or not e.f.alive:
		st.phase = "rest"
		st.t = float(spec.rest)
		m.gaze_event(e, "off", st.o, st.d, 0.0)

## Every man in the line turns, a limb of him (the stone's next); in a gust's cone he is driven back.
func _strike(e: Dictionary, spec: Dictionary, st: Dictionary) -> void:
	if String(spec.get("effect", "stone")) == "push":
		for x in _prey(e):
			blow(e, x.f, spec, st.o, st.d)
		return
	# (What nothing holds is carried to the physician, and only the campaign has one: anywhere else the stone is its keeper's, and lets go when it dies.)
	var src := int(e.id) if bool(spec.bind) or m.mode != "campaign" else -1
	for x in in_the_line(e, spec, st.o, st.d):
		turn_next(x.f, spec, src, st.o, st.d)

## How hard a gust takes the man `t` (0: not at all, 1: in the middle of it, close to the beast): by how far along the cone he is, how near its
## edge, how big he is; a shield held up before him takes half.
func strength_on(t: Fighter, spec: Dictionary, o: Vector3, d: Vector3) -> float:
	var p: Vector3 = t.torso.global_position
	if not in_line(p, o, d, spec) or _walled(o, p):
		return 0.0
	var v := p - o
	var along := v.dot(d)
	var edge := (v - d * along).length() / (float(spec.w0) + along * float(spec.k))
	var near := 1.0 - clampf(along / float(spec.range), 0.0, 1.0)
	var k := (0.35 + 0.65 * near) * (1.0 - 0.45 * clampf(edge, 0.0, 1.0)) / maxf(1.0, pow(t.S, 1.5))
	return k * (0.5 if shielded(t, d, p) else 1.0)

## The gust on a man (as Social.shove drives one back): every part of him is pushed along the cone, his feet come off the sand, he reels, and
## from the middle of it near the beast he is floored.
func blow(e: Dictionary, t: Fighter, spec: Dictionary, o: Vector3, d: Vector3) -> float:
	var k := strength_on(t, spec, o, d)
	if k <= 0.0:
		return 0.0
	var flat := Vector3(d.x, 0.0, d.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3(0, 0, 1)
	var dv := float(spec.dv) * k * (0.5 if t.state != "stand" else 1.0)
	for part in t.parts:
		if not part.severed:
			part.apply_central_impulse(Vector3(flat.x * dv, dv * 0.12, flat.z * dv) * part.mass)
	for side in t.feet:
		if t.feet[side]:
			t.feet[side].swing = true
	t.stagger = minf(1.0, t.stagger + 0.55 * k)
	t.jolt_t = t.time
	t.last_attacker = e.f
	if k >= 0.6 and t.state == "stand":
		t.fall(1.1)
	return k

## The next of him to turn: the limb nearest the line that is not stone yet; the trunk when his limbs are all stone, if the stare goes on to it
## (and the stone, then, is the whole of him: a statue).
static func turn_next(f, spec: Dictionary, src: int, o: Vector3, d: Vector3) -> bool:
	var order := []
	for g in Stone.LIMBS:
		if Stone.has(f, g):
			continue
		var ps := Stone.parts_of(f, g)
		if ps.is_empty() or not Stone.can_turn(ps.back()):
			continue
		var p: Vector3 = ps.back().global_position
		var v := p - o
		order.append([(v - d * v.dot(d)).length(), g, p])
	order.sort_custom(func(a, b): return a[0] < b[0])
	for it in order:
		if Stone.petrify(f, String(it[1]), src, it[2]):
			return true
	if bool(spec.statue) and not f.petrified and Stone.can_turn(f.torso):
		return Stone.petrify(f, "torso", src, f.torso.global_position)
	return false
