extends RefCounted
## What a creature does between its blows (docs/bestiary/living_bosses.md, "Between the blows"). It shifts its weight, leans
## after the player, holds its breath while he draws, starts at a spell that went by, coils before a blow and follows it
## through. Everything here is drawn over the bodies (CreatureAnimator.post_visual), so no hit test and no push depends on it.
## Any creature may have one: BossLife.of(a). The motion's numbers are living_bosses.json "life", per creature.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
var a: Creature
var row: Dictionary
var act := ""                 # what it is doing beside its blows (turning, diving...), named by its own rules
var act_until := -INF
var lean := Vector3.ZERO      # how far over it stands, radians about each floor axis (x, z), y: a twist
var push := Vector3.ZERO      # where it is going
var rate := Vector3.ZERO
var lift := 0.0
var hush := 0.0               # it watches him draw
var slump := 0.0              # how far it hangs toward him while it is open (radians), until slump_until
var slump_until := -INF
var starts := 0               # near misses it started at (tests)
var _stance := Vector3.ZERO
var _next := 0.0
var _seen := {}
var _rng := RandomNumberGenerator.new()


static func of(c: Creature) -> RefCounted:
	var life = c.memory.get("life")
	if life == null:
		life = new()
		life.a = c
		life.row = Ground.cfg("life").get(c.cid,Ground.cfg("life").any)
		life._rng.seed = hash([c.cid,c.serial,"life"])
		c.memory.life = life
	return life


func now(what: String, seconds: float) -> void:
	act = what
	act_until = a.age+seconds


## What it is busy with: a blow on its way, the ground, or a move of its body. "" is nothing.
func doing() -> String:
	if a.age < act_until:
		return act
	for key in ["move","phase_move","storm_move"]:
		if String(a.memory.get(key,"")) != "":
			return a.memory[key]
	var g = a.memory.get("ground")
	if is_instance_valid(g) and g.live() != "":
		return g.live()
	return "blow" if a.telegraph > 0.0 else ""


## It is open and helpless for `seconds`: it hangs over, swaying.
func hang(seconds: float, how := 0.3) -> void:
	slump = how
	slump_until = a.age+seconds


## A shove of its own: it throws its weight along `way` (world), `k` radians a second hard.
func lash(way: Vector3, k: float) -> void:
	var flat := Vector3(way.x,0.0,way.z).normalized()
	rate += Vector3(flat.x,0.0,flat.z)*k


func step(dt: float) -> void:
	if dt <= 0.0 or not a.alive:
		return
	var d = a.director
	var to: Vector3 = d.player()-a.pos()
	to.y = 0.0
	var way := to.normalized()
	if a.age >= _next:
		_next = a.age+_rng.randf_range(float(row.shift_s[0]),float(row.shift_s[1]))
		_stance = Vector3(_rng.randf_range(-1.0,1.0),_rng.randf_range(-1.0,1.0),_rng.randf_range(-1.0,1.0))*float(row.shift_rad)
	hush = move_toward(hush,1.0 if d.drawing() or d.yard.caster.charged() else 0.0,dt*4.0)
	var wind := clampf(1.0-a.telegraph/maxf(0.3,float(a.cfg.windup)),0.0,1.0) if a.telegraph > 0.0 else 0.0
	var t: float = a.age+a.serial*1.7
	push = _stance*(1.0-hush)
	push += way*float(row.watch_rad)*(1.0 if to.length() > float(row.near_m) else -1.4)
	push -= way*(float(row.hush_rad)*hush+float(row.coil_rad)*wind)
	push += Vector3(sin(t*float(row.sway_hz)*TAU),0.4*sin(t*float(row.sway_hz)*2.1),cos(t*float(row.sway_hz)*TAU*0.83))*float(row.sway_rad)*(1.0-0.7*hush)
	if a.age < slump_until:
		push = way*slump+Vector3(sin(t*5.0),0.0,cos(t*4.1))*0.04   # (it hangs, and shakes its head)
	_near_miss(d)
	rate += ((push-lean)*float(row.stiff)-rate*float(row.damp))*dt
	lean += rate*dt
	lean = lean.limit_length(float(row.most_rad))
	lift = float(row.bob_m)*sin(t*float(row.sway_hz)*TAU*1.3)


## A spell of his that goes by close makes it start away from the line it flew.
func _near_miss(d) -> void:
	for s: Dictionary in d.projectiles._shots:
		if s.enemy or _seen.has(s.id):
			continue
		var off: Vector3 = a.pos()-s.pos
		var v: Vector3 = (s.v as Vector3).normalized()
		var along := off.dot(v)
		if along > 0.6 or along < -2.5:
			continue
		_seen[s.id] = true
		var gap := (off-v*along)
		if gap.length() < float(row.start_m):
			starts += 1
			lash(gap,float(row.start_k))
			d.cry(a,"start","hit")


## Its drawing leans about its foot (a rooted or standing thing) or its middle (a floating one).
func pose(v: Node3D) -> void:
	if not is_instance_valid(v) or lean.length() < 0.0005 and absf(lift) < 0.0005:
		return
	var inv := (v.get_parent() as Node3D).global_basis.orthonormalized().inverse()
	var turn := Basis.IDENTITY
	var flat := Vector3(lean.x,0.0,lean.z)
	if flat.length() > 0.0005:
		turn = Basis((inv*Vector3.UP.cross(flat.normalized())).normalized(),flat.length())
	turn = Basis(Vector3.UP,lean.y)*turn
	var foot := Vector3.DOWN*a.extent.y*float(row.foot)
	v.transform = Transform3D(turn,foot-turn*foot+Vector3.UP*lift)*v.transform
