extends Node3D
## ONE WHOLE THING STOOD ON ITS EDGE AND TURNING LIKE A COIN (Spinner; docs/tech/whole_mover.md). WholeMover holds it, this says
## how it stands: turned by `yaw` about the upright line, its top leaning by `tip` (0 on its feet, a quarter turn on its edge, a half
## turn on its face), itself turned by `roll` in its own plane, its lowest corner always on the floor.
##   UP     it shakes off its cups, kicks and stands up, turning from the start
##   RUN    it goes down the lane; the edge that leads takes a man out of it SIDEWAYS, to the side it turns to; off walls it glances
##   SLOW   it has struck, or its way is at its end
##   COIN   it turns on the spot, lower, wider and quicker, and claps down on its face
##   HOLD   it turns where its spell puts it (`place`) until `end`
##   WAIT   one corner lifted, asleep (`go` wakes it)
## Who hits the flat of it hard on the way lays it down; who hits it in COIN sends it off along his blow, whoever he is.
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
const Braced := preload("res://scripts/duel/pairs/wind_step.gd")
const UP := Vector3.UP
const AIR := Color("eef3f0")
enum {WAIT, STAND, RUN, SLOW, COIN, HOLD, DOWN, GONE}

var cast: Node                # PairForms
var mover: Whole
var h: Whole.Held
var cfg: Dictionary
var state := STAND
var t := 0.0
var yaw := 0.0
var tip := 0.0
var roll := 0.0
var roll0 := 0.0
var w := 0.0                  # rad/s about the upright line, as it turns when it is up; its sign is its side
var rate := 0.0               # and as it turns now
var half := 0.5               # from the middle to the edge that goes round
var wide := 0.4               # half its height on edge
var off := 0.25               # the upright line goes so far behind its top
var at := Vector3.ZERO        # where that line meets the floor
var from := Vector3.ZERO
var q0 := Quaternion.IDENTITY
var way := Vector3.FORWARD
var left := 8.0               # metres to go
var mps := 5.5
var bend := Vector3.INF       # first it goes there, then to `to` (INF: straight)
var to := Vector3.ZERO
var then := RUN               # after STAND
var light := false            # a stool, a bucket: one ankle, no flight
var turned := false           # somebody has sent it off his own way
var ward := false
var end := INF                # HOLD: when it claps down
var hands: Callable           # HOLD: what becomes of whom it meets, (coin, fighter, parts) -> void; else it bats him aside
var bats := 90.0              # N s: a shot up to this is batted aside (0: none)
var met := []                 # seats it has struck (tests, the bot)
var knocks := 0
var glances := 0
var _bat := {}
var _puff := 0.0
var _trail: MeshInstance3D
var _due := 0.0
var _shed := INF


## It takes `b` for `c` (the pair's cast); null when somebody has it or there is no standing room for it. `o`: {way, side: 1 to the
## right of `way` and -1 to the left, at: where it is to stand up, then, m, mps, wait, bend, to: round a corner}
static func take(c: Node, b: Breakable, o := {}) -> Node3D:
	var s := new()
	s.cast = c
	s.cfg = c.cfg
	s.mover = Whole.of(c.court)
	c.add_child(s)
	s.h = s.mover.take(b, s, c.source.slot, {"hp": INF})
	if s.h == null:
		s.queue_free()
		return null
	s._begin(o)
	return s


func _begin(o: Dictionary) -> void:
	var size := h.box.size
	var along_x := size.x >= size.z
	half = (size.x if along_x else size.z) * 0.5
	wide = (size.z if along_x else size.x) * 0.5
	light = h.kg < float(cfg.light_kg)
	off = minf(float(cfg.off_m), h.tall * 0.4)
	q0 = h.b.global_basis.orthonormalized().get_rotation_quaternion()
	roll0 = 0.0 if along_x else PI * 0.5
	roll = roll0
	var ax := h.b.global_basis.x if along_x else -h.b.global_basis.z
	yaw = atan2(-ax.z, ax.x)
	from = h.b.global_transform * Vector3(h.mid.x, h.tall - off, h.mid.z)
	var floor_ := _floor(h.middle(), 4.0)
	from.y = floor_.y if floor_.is_finite() else h.b.global_position.y
	at = o.get("at", from)
	way = (o.get("way", cast.flat_aim()) as Vector3).slide(UP).normalized()
	bend = o.get("bend", Vector3.INF)
	to = o.get("to", at)
	if bend.is_finite():
		way = (bend - at).slide(UP).normalized()
	w = -float(o.get("side", 1.0)) * minf(float(cfg.edge_mps) / half, float(cfg.turn_max) * TAU)
	then = int(o.get("then", RUN))
	left = float(o.get("m", cfg.run_m))
	mps = float(o.get("mps", cfg.run_mps))
	bats = float(o.get("bats", cfg.bat_J))
	if o.get("wait", false):
		state = WAIT
		return
	_rise()


func _rise() -> void:
	state = STAND
	t = 0.0
	_shed = h.age + float(cfg.shed_s[0])
	for f: Variant in h.riders:
		if is_instance_valid(f) and not cast.friend(f):
			mover.strike(h, f, [f.torso], f.torso.global_position, UP, 2.0, {"v": UP * 2.2 + _side() * 2.0, "wound": 0.0})
	mover.solid(h, false)
	cast.cue("wood_groan", h.middle())
	if not light:
		cast.cue("bone_click", h.middle() + UP * 0.3)


## WAIT is over: it gets up now and goes to `to`, through it and `past` metres on, there `secs` from now.
func go(to: Vector3, secs: float, past := 2.0) -> void:
	if state != WAIT:
		return
	way = (to - at).slide(UP).normalized()
	var far := (to - at).slide(UP).length()
	var up := minf(float(cfg.stand_s), secs * 0.45)
	mps = clampf(far / maxf(0.1, secs - up), float(cfg.run_mps) * 0.6, float(cfg.rush_mps))
	left = far + past
	_rise()
	t = float(cfg.stand_s) - up


## The side it turns to, seen down its way.
func _side() -> Vector3:
	return way.cross(UP).normalized() * -signf(w)


func alive() -> bool:
	return state != GONE


## The floor there, itself left out.
func _floor(p: Vector3, down: float) -> Vector3:
	var hit := mover.ray(p + UP * 0.3, p + UP * -down, VoxelPart.LAYER_WORLD, [h.b.get_rid()])
	return hit.position if not hit.is_empty() and (hit.normal as Vector3).y > 0.5 else Vector3.INF


## How it stands at this moment.
func pose(lift := 0.0) -> Transform3D:
	var q := Basis(UP, yaw) * Basis(Vector3.RIGHT, tip) * Basis(UP, roll)
	var p := q * Vector3(h.mid.x, h.tall - off, h.mid.z)
	return Transform3D(q, Vector3(at.x - p.x, at.y + mover.height(h, q) + lift, at.z - p.z))


func step(dt: float) -> void:
	if state == GONE:
		return
	if h == null or not h.alive() or (not mover.held.has(h.b.get_instance_id())):
		state = GONE
		return
	t += dt
	_puff = maxf(0.0, _puff - dt * 2.0)
	# What stands on it goes off it one by one, the pot last.
	if state in [STAND, RUN, SLOW, HOLD] and h.age >= _shed:
		_shed = h.age + float(cfg.shed_s[1])
		if not mover.shed(h, (UP + way * 0.5).normalized()):
			_shed = INF
	match state:
		WAIT:
			var u := smoothstep(0.0, 1.0, t / 0.3)
			var q := Basis(Basis(q0).x.slerp(Basis(q0).z, 0.5).normalized(), (0.12 + 0.015 * sin(t * 2.6)) * u) * Basis(q0)
			var p := q * h.mid
			var m := h.home * h.mid
			mover.move(h, Transform3D(q, Vector3(m.x - p.x, from.y + mover.height(h, q), m.z - p.z)))
		STAND:
			_standing(dt)
		RUN, SLOW:
			_run(dt)
		COIN:
			_coin(dt)
		HOLD:
			_turn(dt, w)
			mover.move(h, pose())
			for id: int in h.hit.keys():       # (who comes back into it is batted again)
				if h.age - float(h.hit[id]) > float(cfg.again_s):
					h.hit.erase(id)
			_meet()
			if t >= end:
				ring()
		DOWN:
			pass


func _standing(dt: float) -> void:
	var u := clampf(t / (float(cfg.stand_s) + maxf(0.0, from.distance_to(at) - 0.9) / float(cfg.rush_mps)), 0.0, 1.0)
	_turn(dt, w * smoothstep(0.0, 0.9, u))
	tip = PI * 0.5
	var goal := (Basis(UP, yaw) * Basis(Vector3.RIGHT, tip) * Basis(UP, roll)).get_rotation_quaternion()
	# (A kick first: the far edge comes up with a jerk, then the whole of it.)
	var k := u * u * (3.0 - 2.0 * u) + 0.10 * sin(u * TAU) * (1.0 - u)
	var q := Basis(q0.slerp(goal, clampf(k, 0.0, 1.0)))
	var here := from.lerp(at, smoothstep(0.0, 1.0, u))
	var p := q * Vector3(h.mid.x, h.tall - off, h.mid.z)
	var spot := Transform3D(q, Vector3(here.x - p.x, at.y + mover.height(h, q) + (0.11 if not light else 0.06) * sin(PI * u), here.z - p.z))
	mover.move(h, spot)
	if u >= 1.0:
		_dust(6, 0.9)
		state = then
		t = 0.0


func _turn(dt: float, r: float) -> void:
	rate = r
	var was := floori(yaw / PI)
	yaw += r * dt
	if floori(yaw / PI) != was and state in [RUN, HOLD] and not light:
		cast.cue("snow_wind", h.middle())


# ------------------------------------------------------------------------------------------------ down the lane

func _run(dt: float) -> void:
	_turn(dt, w)
	tip = PI * 0.5
	var v := mps
	if state == SLOW:
		v *= maxf(0.0, 1.0 - t / float(cfg.slow_s))
		if v <= 0.01:
			ring()
			return
	if bend.is_finite() and (bend - at).slide(UP).dot(way) <= v * dt:
		# Round the corner, and on to him.
		bend = Vector3.INF
		way = (to - at).slide(UP).normalized()
		left = maxf(float(cfg.run_m), (to - at).slide(UP).length() + 0.5)
		cast.note("bends", at)
	var next := at + way * v * dt
	var wall := bar(next)
	if not wall.is_empty():
		_glance(wall)
		next = at
	else:
		var floor_ := _floor(next, 1.2)
		if not floor_.is_finite() or absf(floor_.y - at.y) > float(cfg.step_m):
			next = at      # (the edge of a bridge, a pool, a stair: it stays up here and rings down)
			_slow()
		else:
			next.y = floor_.y
			left -= v * dt
	at = next
	mover.move(h, pose())
	_meet()
	if state == RUN and left <= 0.0:
		_slow()


func _slow() -> void:
	if state == RUN:
		state = SLOW
		t = 0.0


## What bars it there: the round room it needs to turn in. {n, thing, point} or {}.
func bar(there: Vector3, r := -1.0) -> Dictionary:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CylinderShape3D.new()
	c.radius = half * 0.96 if r < 0.0 else r
	c.height = maxf(0.2, wide * 2.0 - float(cfg.step_m) + 0.1)
	q.shape = c
	q.transform.origin = there + UP * (float(cfg.step_m) + c.height * 0.5)
	q.collision_mask = VoxelPart.LAYER_WORLD
	q.exclude = [h.b.get_rid()]
	var hit := get_world_3d().direct_space_state.get_rest_info(q)
	if hit.is_empty():
		return {}
	var n := (there - (hit.point as Vector3)).slide(UP)
	return {"n": n.normalized() if n.length() > 0.01 else -way, "thing": instance_from_id(hit.collider_id), "point": hit.point}


func _glance(wall: Dictionary) -> void:
	var n: Vector3 = wall.n
	glances += 1
	bend = Vector3.INF
	cast.note("glanced", [wall.point, wall.thing])
	cast.cue("log_land", wall.point)
	_puff = 1.0
	mover.knock(h, wall.thing, wall.point, way, float(cfg.knock_J))
	if glances > 3 or n.dot(way) > -0.05:
		if n.dot(way) >= 0.0:
			at += n * 0.03
		_slow()
		return
	way = way.bounce(n).slide(UP).normalized()
	left = minf(left, float(cfg.glance_m))


## Whom it strikes may be struck by it: not its caster, nor his friends, until somebody else has sent it off.
func _may(f: Fighter) -> bool:
	if not f.alive or h.hit.has(f.get_instance_id()) or DuelDodge.passing(f) or cast.other_gust(f):
		return false
	if turned:
		return f.slot != h.slot or f is Creature
	return f != cast.source and not cast.friend(f) and (f is Creature or cast.home.can_hit(f))


func _meet() -> void:
	for f: Fighter in cast.Growth.bodies() + ([cast.source] if turned else []):
		if not is_instance_valid(f) or not is_instance_valid(f.torso):
			continue
		var d := (f.torso.global_position - at).slide(UP)
		if d.length() > half + 1.2 and not f is Creature:
			continue
		if not _may(f):
			continue
		# Who has stepped out of its line is missed by it, whatever hangs off him.
		if state in [RUN, SLOW] and not f is Creature and absf(d.dot(way.cross(UP).normalized())) > half + float(cfg.graze_m if light else cfg.miss_m):
			continue
		# (Things that stand in a row or go round him turn like cogs: nobody slips through between two edges.)
		var parts := _touched(f) if not hands.is_valid() else ([f.torso] if d.length() < half + float(cfg.cog_m) else [])
		if parts.is_empty():
			continue
		if hands.is_valid():
			hands.call(self, f, parts)
		else:
			slap(f, parts)
		if state not in [RUN, SLOW, HOLD]:
			return
	_batting()


## The parts of him that its own solids touch, the nearest first.
func _touched(f: Fighter) -> Array:
	var out := []
	for r: Dictionary in mover.touching(h, h.b.global_transform, VoxelPart.LAYER_BODY, [], 24):
		var p := r.collider as VoxelPart
		if p == null:
			continue
		p = p.host_part(int(r.shape))
		if is_instance_valid(p) and p.fighter == f and not p.severed and not p.missing and not out.has(p):
			out.append(p)
	var mid := h.middle()
	out.sort_custom(func(a: VoxelPart, b: VoxelPart) -> bool: return a.global_position.distance_to(mid) + (0.0 if a == f.torso else 0.15) < b.global_position.distance_to(mid) + (0.0 if b == f.torso else 0.15))
	return out


func braced(f: Fighter) -> bool:
	if Braced.anchored(cast, f):
		return true
	if f is Creature or not f.ripple_braced:
		return false
	for k in 4:
		if not cast.thing_ahead(f, Vector3.FORWARD.rotated(UP, k * PI * 0.5), 0.5).is_empty():
			return true
	return false


## THE SLAP: off his feet and out of the lane, to the side its leading edge goes.
func slap(f: Fighter, parts: Array, v := -1.0) -> void:
	var side := _side()
	var part: VoxelPart = parts[0]
	if light:
		var legs := parts.filter(func(p: VoxelPart) -> bool: return String(p.part_name).left(4) in ["shin", "foot", "thig"])
		part = legs[0] if not legs.is_empty() else part
	var on := Whole.spot(part, side)
	if v < 0.0:
		v = float(cfg.slap_mps)
	var hard := Vector2(v, float(cfg.run_mps)).length() if state == RUN else v     # (the edge comes round, and the whole of it comes on)
	met.append(f.slot)
	var said := ""
	if f is Creature:
		h.hit[f.get_instance_id()] = h.age
		var m := Knockback.body_mass(f)
		cast.blow(f, part, on, (side + UP * 0.1).normalized(), minf(h.kg * v * 0.5, m * v), "animation")
		# (A beast heavier than a man goes as far as a man would, a boss its own share of that.)
		var push := v * minf(m, Knockback.body_mass(cast.source)) * maxf(0.2, cast.home.room.yields(f)) if is_instance_valid(cast.source) else v * m
		Knockback.push_only(f, push / maxf(0.2, Knockback.school_k("air")), side, on, "air", false, part)
		cast.note("paid_off", f)
		said = "felled"
	elif braced(f):
		cast.note("braced", f.get_instance_id())
		said = mover.strike(h, f, [part], on, side, v * 0.5, {"stagger": true, "v": side * float(cfg.brace_mps), "wound": 0.6})
	elif light:
		said = mover.strike(h, f, [part], on, side, v * 0.6, {"stagger": true, "v": side * float(cfg.ankle_mps), "wound": 0.8})
		f.reel_t = maxf(f.reel_t, float(cfg.stumble_s))
		f.reel_s = maxf(f.reel_s, float(cfg.stumble_s))
	else:
		said = mover.strike(h, f, parts, on, side, hard, {"v": side * v + UP * float(cfg.slap_up), "school": "animation", "from": way if state in [RUN, SLOW] else side})
	if said == "ward":
		cast.blocked[f.get_instance_id()] = true
		cast.note("ward")
		ward = true
	elif said != "untouched":
		cast.struck[f.get_instance_id()] = true
		cast.body_affected.emit(f)
		cast.note("pressure", f.get_instance_id())
		cast.note("swept", f.get_instance_id())
		cast.note("sideways", side * v)
	cast.cue("log_land", on)
	Sfx.play("thump", on, 0.4 if light else 1.0)
	if not light and said not in ["ward", "untouched"]:
		# A dull knock of oak on bone, and it is seen where: splinters, and his own cells.
		Sfx.play("thud", on, 1.0)
		Sfx.play("crunch", on, 0.55)
		if is_instance_valid(Fx.current):
			Fx.current.burst("debris", on, 16, (side + UP * 0.5).normalized(), 1.3, Color("b07a48"))
			if said != "guarded" and not f is Creature:
				Fx.current.burst("blood", on, 18, (side + UP * 0.4).normalized(), 1.0)
	_dust(4, 0.6)
	_crack(on, side)
	if state == RUN:
		_slow()


## It pays for it with one board's chips.
func _crack(on: Vector3, dir: Vector3) -> void:
	if not h.alive() or not is_instance_valid(h.b):
		return
	var hp := h.b.hp
	var answers := h.by
	h.by = null
	h.b.hp = maxf(hp, 60.0)
	h.b.struck(on, float(cfg.crack_J), -dir)
	if h.alive():
		h.b.hp = maxf(1.0, hp - float(cfg.crack_hp))
	h.by = answers


## Shots that come into its round are batted off to the side it turns to.
func _batting() -> void:
	if bats <= 0.0:
		return
	var dt := get_physics_process_delta_time()
	for p: SolidPieces.Piece in cast.court.solid.live():
		if p.state != SolidPieces.FLY or p.vel.length_squared() < 1.0 or _bat.has(p.id) or p.has_meta(&"catcher_hold"):
			continue
		if p.caster == cast.source or (is_instance_valid(p.caster) and cast.friend(p.caster)) or p.mass_kg * p.vel.length() > bats or p.p0 > bats:
			continue
		var d := p.pos - at
		var flat := d.slide(UP)
		if d.y < -0.1 or d.y > wide * 2.0 + 0.15 or flat.length() > half + 0.15 + p.vel.length() * dt * 1.5 or flat.dot(p.vel) >= 0.0:
			continue
		_bat[p.id] = true
		var v := p.vel.length()
		var turn := UP.cross(flat.normalized()) * signf(w)
		p.vel = (turn * 0.92 + flat.normalized() * 0.3 + UP * 0.12).normalized() * v * 0.8
		cast.note("batted", p.id)
		cast.cue("brand_clang" if p.school == "metal" else "log_land", p.pos)
		_puff = 1.0
		_crack(p.pos, -turn)


# ------------------------------------------------------------------------------------------------ the coin

## It stops and rings down.
func ring() -> void:
	if state in [COIN, DOWN, GONE, WAIT]:
		return
	state = COIN
	t = 0.0
	knocks = 0
	bats = 0.0
	h.hit.clear()
	cast.note("coin", at)


func _coin(dt: float) -> void:
	var long := float(cfg.coin_s) * (0.6 if light else 1.0)
	var u := clampf(t / long, 0.0, 1.0)
	var lean := PI * 0.5 * pow(1.0 - u, float(cfg.lean_pow))
	var r := minf(absf(w) * float(cfg.coin_turn) / sqrt(maxf(0.02, sin(lean))), float(cfg.coin_max) * TAU) * signf(w)
	off = move_toward(off, 0.0, dt * 0.6)
	_turn(dt, r)
	roll -= r * cos(lean) * dt
	tip = PI - lean
	mover.move(h, pose())
	# Each half turn it knocks on the floor: quicker and higher.
	_due -= dt
	if _due <= 0.0 or _due > 1.0:
		_due = maxf(0.055, PI / absf(r))
		knocks += 1
		_knock(u)
	for f: Fighter in cast.Growth.bodies() + [cast.source]:
		if is_instance_valid(f) and f.alive and not f is Creature:
			var d := (f.torso.global_position - at).slide(UP)
			if d.length() < half + 0.18:
				mover.nudge(f, d.normalized() if d.length() > 0.05 else way, 2.2)
	if u >= 1.0 or lean < 0.05:
		clap()


func _knock(u: float) -> void:
	var rim := at + Vector3(sin(yaw), 0, cos(yaw)) * wide
	var d := VfxDirector.current
	if is_instance_valid(d) and DisplayServer.get_name() != "headless":
		d.cues.schedule_tone("rock_knock", d.frame, rim, cast.cast_id + knocks, lerpf(0.72, 1.45, u) * (1.15 if light else 1.0))
	if not light and knocks % 3 == 0:
		_dust(2, 0.5, rim)


## Flat on its face.
func clap() -> void:
	state = DOWN
	cast.cue("flat_slap", at)
	cast.cue("log_land", at)
	Sfx.play("thud", at, 0.5 if light else 1.0)
	_dust(8 if light else 26, 2.2)
	cast.note("clapped", at)
	mover.lay(h)


func let_down() -> void:
	if state in [DOWN, GONE]:
		return
	state = DOWN
	mover.lay(h)


## WholeMover: it lies, or it is no more.
func whole_ended(_h: Whole.Held, how: String) -> void:
	state = GONE
	if is_instance_valid(cast) and not cast.is_queued_for_deletion():
		cast.note("lies" if how == "lies" else "broken", at)


func whole_lost(_h: Whole.Held) -> void:
	state = GONE


## Who hits it. On its way: flat on its face and hard, and it goes over at once. As a coin: off it runs along his blow.
func whole_struck(_h: Whole.Held, on: Vector3, J: float, dir: Vector3) -> float:
	for id: int in h.hit:
		if h.age - float(h.hit[id]) < 0.5:
			return 0.0        # (he whom it has just struck does not break it as he goes)
	if J > float(cfg.break_J) or state in [DOWN, GONE, WAIT]:
		return J
	var flat := dir.slide(UP).normalized()
	match state:
		COIN:
			if J >= float(cfg.send_J) and flat != Vector3.ZERO:
				_sent(flat, on)
		HOLD:
			var arm := (on - at).slide(UP)
			if arm.length() > half * 0.4 and absf(arm.normalized().dot(flat)) < 0.75 and signf(arm.cross(flat).y) == -signf(w):
				w = -w
				cast.note("reversed", on)
				cast.cue("log_land", on)
		RUN, SLOW, STAND:
			if J >= float(cfg.fell_J) and absf(h.b.global_basis.y.normalized().dot(dir.normalized())) > 0.7:
				_over(dir)
	return minf(J * 0.25, float(cfg.keep_J))


func _sent(dir: Vector3, on: Vector3) -> void:
	# Whose blow was it? He from whom it came.
	var best := 0.5
	for f: Fighter in cast.Growth.bodies() + [cast.source]:
		if not is_instance_valid(f) or f is Creature or not f.alive:
			continue
		var d := (at - f.torso.global_position).slide(UP)
		if d.length() < 14.0 and d.normalized().dot(dir) > best:
			best = d.normalized().dot(dir)
			h.slot = f.slot
	turned = true
	bend = Vector3.INF
	way = dir
	left = float(cfg.send_m)
	mps = float(cfg.send_mps)
	glances = 0
	h.hit.clear()
	off = minf(float(cfg.off_m), h.tall * 0.4)
	roll = roll0
	state = RUN
	t = 0.0
	bats = float(cfg.bat_J)
	_due = 0.0
	cast.note("sent", dir)
	cast.cue("log_land", on)
	_dust(6, 1.2)


## It tips over where it stands, away from the blow: on its feet or on its face.
func _over(dir: Vector3) -> void:
	state = DOWN
	cast.note("toppled", dir)
	var feet := h.b.global_basis.y.dot(dir) < 0.0      # (from behind its top: the legs come down)
	var q := Basis(UP, yaw) * (Basis.IDENTITY if feet else Basis(Vector3.RIGHT, PI)) * Basis(UP, roll)
	cast.cue("wood_groan", h.middle())
	mover.lay(h, q)
	_dust(12, 1.4)


# ------------------------------------------------------------------------------------------------ the picture

func _dust(n: int, v: float, where := Vector3.INF) -> void:
	if where.is_finite():
		cast.splash(where + UP * 0.04, UP, n, v, 0.05, [Color("cfc4ae"), Color("a99c86")], 0.0)
		return
	for i in n:
		var a := TAU * i / n
		var d := Vector3(cos(a), 0, sin(a))
		cast.fling(at + d * half * 0.8 + UP * 0.05, d * v * (0.7 + 0.6 * cast.rnd(i, knocks)) + UP * v * 0.35, 0.05 + 0.04 * cast.rnd(i, 3), Color("cfc4ae") if i % 2 else Color("a99c86"), 0.0, 0.9)


func _process(_dt: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _trail == null:
		_trail = MeshInstance3D.new()
		_trail.top_level = true
		_trail.mesh = ImmediateMesh.new()
		_trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		_trail.material_override = m
		add_child(_trail)
	var mesh := _trail.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var k := 0.0
	if state == RUN:
		k = smoothstep(0.0, 0.15, t)
	elif state == SLOW:
		k = maxf(0.0, 1.0 - t / float(cfg.slow_s))
	elif state == HOLD:
		k = 0.45
	if k <= 0.02:
		return
	# Three open bows, each higher and further behind, their ends trailing: only air that moves is drawn.
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var r := half + 0.12 + 0.1 * i
		var mid := at + UP * wide * (0.35 + 0.65 * i) - (way * (0.18 + 0.34 * i) if state != HOLD else Vector3.ZERO)
		var back := -way if state != HOLD else Vector3.RIGHT.rotated(UP, yaw + TAU * i / 3.0)
		var span := float(cfg.bow_m) / r
		var n := 18
		for j in n:
			var a := (float(j) / n - 0.5) * span
			var b := (float(j + 1) / n - 0.5) * span
			var fade := sin(PI * (j + 0.5) / n)
			var p := mid + back.rotated(UP, a) * r - back * absf(a) * -0.05
			var q := mid + back.rotated(UP, b) * r - back * absf(b) * -0.05
			var tall := UP * 0.05 * (0.35 + 0.65 * fade)
			mesh.surface_set_color(Color(AIR, float(cfg.bow_alpha) * k * fade))
			for v: Vector3 in [p - tall, q - tall, q + tall, p - tall, q + tall, p + tall]:
				mesh.surface_add_vertex(v)
	mesh.surface_end()
