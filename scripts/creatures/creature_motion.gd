class_name CreatureMotion
extends RefCounted
## How a creature with bones (CreatureBones) moves its body. Each has a file of its own in scripts/creatures/motion/<model>.gd with
## `pose(dt)`; everything here is what they share: time, eased moods, a look at the player, blinking, breath, the pull of the
## body's own weight, and handing the bend to the drawing and the colliders. Numbers: data/creatures/motion.json, a row a model.
const DIR := "res://scripts/creatures/motion/"
const NUMBERS := "res://data/creatures/motion.json"
static var _rows := {}

var b: CreatureBones
var a: Creature
var row: Dictionary
var t := 0.0
var speed := 0.0                    # how fast it goes, eased
var vel := Vector3.ZERO             # in its own frame, eased
var wind := 0.0                     # 0..1: a blow on its way
var fire := 0.0                     # 1 at the blow, gone soon after
var open_ := 0.0                    # 0..1: it lies open and helpless
var act := ""                       # the move it is busy with, as its own rules call it (BossLife.now), and how far that is, 0..1
var rise := 0.0
var _act_from := 0.0
var _act_until := 0.0
var _over := {}                     # a move that is over: how long ago
var _mood := {}
var _loose := PackedFloat32Array()
var _blink := 2.0
var _charged := false
var _at := {}
var _rng := RandomNumberGenerator.new()


static func of(key: String, bones: CreatureBones) -> CreatureMotion:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(NUMBERS))
	if not ResourceLoader.exists(DIR+key+".gd"):
		return null
	var m: CreatureMotion = load(DIR+key+".gd").new()
	m.b = bones
	m.row = _rows.get(key,{})
	m._loose.resize(bones.ids.size())
	for id: String in m.row.get("loose",{}):
		m._loose[bones.index(id)] = float(m.row.loose[id])
	m.start()
	return m


func start() -> void:
	pass


func pose(_dt: float) -> void:
	pass


func _watch(dt: float) -> void:
	for id: String in _over:
		_over[id] += dt
	var life = a.memory.get("life")
	if life == null:
		return
	var until: float = life.act_until
	var now := String(life.act) if a.age < until else ""
	if now != act or now != "" and until > _act_until+0.001:
		if act != "":
			_over[act] = 0.0
		act = now
		_act_from = a.age
	_act_until = until
	rise = clampf((a.age-_act_from)/maxf(0.05,until-_act_from),0.0,1.0) if act != "" else 0.0


## How far it is wound up for that move of its own, 0..1.
func build(id: String, dt: float) -> float:
	return soft("act_"+id,smoothstep(0.0,0.7,rise) if act == id else 0.0,16.0 if act != id else 9.0,dt)


## The blow of that move going through a limb: up at once, down slowly, `lag` seconds after the first limb that leads it.
func after(id: String, lag := 0.0, span := 0.6) -> float:
	return beat(float(_over.get(id,INF))-lag,span)


static func beat(x: float, span: float) -> float:
	x /= span
	return 0.0 if x <= 0.0 or x >= 1.0 else smoothstep(0.0,0.22,x) if x < 0.22 else 1.0-smoothstep(0.22,1.0,x)


## A wanted value reached softly: `ease("jaw", 0.6, 5.0, dt)`.
func soft(id: String, goal: float, rate: float, dt: float) -> float:
	var v := lerpf(float(_mood.get(id,goal)),goal,1.0-exp(-rate*dt))
	_mood[id] = v
	return v


func nod(id: String, x: float) -> void:
	b.rot[_i(id)].x += x


func turn(id: String, y: float) -> void:
	b.rot[_i(id)].y += y


func roll(id: String, z: float) -> void:
	b.rot[_i(id)].z += z


## The whole of it turned about a place it stands on (`base`, metres from its middle; `by`: radians about the model's own axes).
func lean(id: String, base: Vector3, by: Vector3) -> void:
	var i := _i(id)
	var turned := Basis.from_euler(by)
	b.rot[i] += (b.frame[i].transposed()*turned*b.frame[i]).get_euler()
	b.shift[i] += base+turned*(b.at[i]-base)-b.at[i]


## The same said in the model's own axes (x: over its side towards the front, y: about itself, z: over its front), whatever way
## the bone lies.
func _bend(id: String, by: Vector3) -> void:
	var i := _i(id)
	b.rot[i] += b.frame[i].transposed()*by


func grow(id: String, k: Vector3) -> void:
	b.size[_i(id)] *= k


func _i(id: String) -> int:
	if not _at.has(id):
		_at[id] = b.index(id)
		assert(_at[id] >= 0,"no bone "+id)
	return _at[id]


## Where the wizard it looks at is, from its own middle and in its own frame. In a room shared by several: the one it has chosen.
func player() -> Vector3:
	var d = a.director
	var at := Vector3.INF
	if d != null and d.has_method("player"):
		at = d.player()
	elif d != null and d.get("m") is DuelMatch:
		var slot := int(a.memory.get("target_slot",-1))
		if slot < 0:
			slot = d.nearest(a.pos())
		if slot >= 0:
			at = d.m.wizard(slot).f.torso.global_position
	return a.torso.global_basis.orthonormalized().inverse()*(at-a.pos()) if at.is_finite() else Vector3.BACK*4.0


## 1 with the eyes open, 0 shut: now and then both lids at once, twice in a row sometimes.
func lids(dt: float) -> float:
	_blink -= dt
	if _blink < -0.22:
		_blink = 0.12 if _rng.randf() < 0.2 else _rng.randf_range(1.6,5.0)
	return clampf(absf(_blink+0.11)/0.11,0.08,1.0) if _blink < 0.0 else 1.0


## Dead: whatever it was doing goes out of it in a moment, and it hangs as `limp` says.
var _last := PackedVector3Array()
var _dead := 0.0
func fall(v: Node3D, dt: float) -> void:
	var span := float(row.get("limp_s",0.9))
	if _dead >= span+0.5:
		return
	if _last.is_empty():
		_last = b.rot.duplicate()
	_dead += dt
	b.rest()
	limp()
	var k := smoothstep(0.0,span,_dead)
	for i in b.rot.size():
		b.rot[i] = _last[i].lerp(b.rot[i],k)
	b.settle()
	v.show_bones()


func limp() -> void:
	pass


func step(who: Creature, v: Node3D, dt: float) -> void:
	if a == null:
		a = who
		_rng.seed = hash([a.cid,a.serial,"motion"])
	if dt <= 0.0 or not is_instance_valid(a.torso):
		return
	t += dt
	var velocity := a.torso.linear_velocity
	vel = vel.lerp(a.torso.global_basis.orthonormalized().inverse()*velocity,1.0-exp(-8.0*dt))
	speed = vel.length()
	var charging := a.telegraph > 0.0
	wind = soft("wind",clampf(1.0-a.telegraph/maxf(0.3,float(a.cfg.windup)),0.15,1.0) if charging else 0.0,9.0 if charging else 14.0,dt)
	if _charged and not charging and a.stagger <= 0.0:
		fire = 1.0
	_charged = charging
	fire = move_toward(fire,0.0,dt*2.4)
	_watch(dt)
	b.rest()
	pose(dt)
	var gain := float(row.get("gain",1.0))
	if gain != 1.0:
		for i in b.rot.size():
			b.rot[i] *= gain
	b.follow_through(a.torso,velocity,a.torso.angular_velocity,dt,_loose,float(row.get("back",26.0)),float(row.get("still",5.0)),float(row.get("most",0.5)))
	b.settle()
	a.follow_bones(int(row.get("boxes_a_step",20)))
	if DisplayServer.get_name() != "headless":
		v.show_bones()
