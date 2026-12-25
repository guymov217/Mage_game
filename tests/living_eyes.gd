extends RefCounted
## Where the scripted player looks in a boss fight (tests/living_bosses.gd): at the fight and the floor before his feet, as a
## player does; up only for what is up there, and at his mark only to send a spell. It also asks of every blow he takes: was its
## warning on his screen in the second before? A blow of the ground is warned by its shape on the floor, any other by the body
## that deals it or the spell on its way.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const DOWN := -12.0         # degrees: the floor round his feet is in the picture
const CALM := -7.0
const UP := 28.0            # how far up he follows a body that leaps over him
const TOP := 22.0           # what he watches may stand this far above the middle of his view
const SEEN_S := 0.2         # a warning counts when it was on the screen for this long in the last second
var aiming := false
var stares := OS.get_environment("LOOK") == "body"   # he never takes his eyes off its body: the worst case for the floor
var until := -INF           # he looks at his mark until then
var host
var d: CreatureDirector
var blows := []             # [name, seconds its warning was in the picture in the second before, when, seconds it was shown at the edge]
var _log := {}              # name of a warning -> the times it was on the screen
var _tick := Callable()
var _n := 0
var _whole := 1.0
var _struck_at := -INF


func begin(h, director: CreatureDirector) -> void:
	host = h
	d = director
	blows = []
	_log = {}
	_whole = 1.0
	aiming = false
	until = -INF
	_struck_at = -INF
	_tick = _step
	h.get_tree().physics_frame.connect(_tick)
	Ground.of(d.active[0]).struck.connect(func(row: Dictionary, landed: bool) -> void:
		if landed:
			_struck_at = d.clock
			_blow(String(row.name),"floor"))


func end() -> void:
	if _tick.is_valid() and host.get_tree().physics_frame.is_connected(_tick):
		host.get_tree().physics_frame.disconnect(_tick)


## [blows taken, of them with the warning in the picture, of the rest those shown at its edge, the names of all those not in the picture].
func report() -> Array:
	var bad := blows.filter(func(b: Array) -> bool: return b[1] < SEEN_S)
	return [blows.size(),blows.size()-bad.size(),bad.filter(func(b: Array) -> bool: return b[3] >= SEEN_S).size(),bad.map(func(b: Array) -> String: return "%s@%.1f" % [b[0],b[2]])]


## Turns the view toward `at` as a hand turns a mouse: fast, and slower as it arrives.
func turn(ci: CasterInput, at: Vector3, most_deg: float, pitch := INF) -> bool:
	if ci.drawing or ci.cam.frozen or ci.held_from("turn"):
		return false
	var cam := ci.cam
	var to := at-cam.global_position
	var high := pitch if is_finite(pitch) else atan2(to.y,Vector2(to.x,to.z).length())
	high = clampf(high,deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
	var off := Vector2(wrapf(atan2(to.x,to.z)-cam.yaw,-PI,PI),high-cam.pitch)
	var hz := float(Engine.physics_ticks_per_second)
	var step := (off*minf(1.0,18.0/hz)).limit_length(deg_to_rad(most_deg)/hz)
	if off.length() < 0.012:
		step = off
	host._motion(-step/deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")))
	return off.length() < 0.002


func _step() -> void:
	if not is_instance_valid(d) or d.finished or host.stopped or d.active.is_empty() or d.guide.calm():
		return
	var a: Creature = d.active[0]
	for other: Creature in d.active:
		if other.alive:
			a = other
			break
	if not is_instance_valid(a) or not a.alive:
		return
	if not aiming and d.clock >= until:
		_gaze(a)
	_n += 1
	if _n%6 == 0:
		_note(a)
	var whole: float = host.vigour(d.wizard.f)
	if whole < _whole-0.03 and d.clock-_struck_at > 0.35:
		_struck_at = d.clock
		_blow(String(a.memory.life.doing()) if a.memory.get("life") != null and a.memory.life.doing() != "" else "blow","body")
	_whole = whole


func _gaze(a: Creature) -> void:
	var p := Ground._flat(d.player())
	var at := a.pos()
	var pitch := CALM
	var cam := d.yard.magister.global_position
	var to := at-cam
	var rise := rad_to_deg(atan2(to.y,maxf(0.5,Vector2(to.x,to.z).length())))
	pitch = clampf(rise-TOP,CALM,6.0)
	if a.memory.get("mode") in ["leap","surface"]:
		pitch = clampf(rise-8.0,CALM,UP)
	if stares:
		turn(d.yard.caster,at,200.0,deg_to_rad(rise))
		return
	var worst := INF
	for h: Dictionary in Ground.of(a).list:
		if h.phase in ["tell","live"] and float(h.J) > 0.0 and d.clock-float(h.born) > 0.25 and Ground.eta(h) < worst and Ground.inside(h,p,1.2):
			worst = Ground.eta(h)
			pitch = DOWN
	if Vector2(at.x-p.x,at.z-p.z).length() < 1.2:
		at = p+d.aim()*3.0   # (it is right under him or over him: he looks ahead)
	turn(d.yard.caster,at,200.0,deg_to_rad(pitch))


## Whether a point of the world is in the picture: 16 to 9, the game's own height of view.
func on_screen(at: Vector3) -> bool:
	var v := d.yard.magister.global_transform.affine_inverse()*at
	if v.z > -0.2:
		return false
	var half := tan(deg_to_rad(Tuning.f("camera.fov_deg")*0.5))*0.97
	return absf(v.y/v.z) < half and absf(v.x/v.z) < half*16.0/9.0


func _note(a: Creature) -> void:
	for h: Dictionary in Ground.of(a).list:
		if not h.phase in ["tell","live"] or float(h.J) <= 0.0:
			continue
		if Ground.of(a).in_picture(h):
			_saw(String(h.name))
		elif Ground.of(a).unseen(h):
			_saw("edge "+String(h.name))
	for other: Creature in d.active:
		if other.alive and other.parts.any(func(q) -> bool: return is_instance_valid(q) and _in_sight(q)):
			_saw("body")


## A part of the boss he can see: over the floor, in the picture, with nothing solid before it.
func _in_sight(q: Node3D) -> bool:
	var at := q.global_position
	return at.y > -0.3 and on_screen(at) and d.projectiles._ray(d.yard.magister.global_position,at).is_empty()


func _saw(what: String) -> void:
	var times: Array = _log.get_or_add(what,[])
	times.append(d.clock)
	while times.size() > 40:
		times.pop_front()


func _blow(what: String, by: String) -> void:
	var times: Array = _log.get(what if by == "floor" else "body",[])
	var dt := 6.0/Engine.physics_ticks_per_second
	var seen: float = times.filter(func(at: float) -> bool: return d.clock-at < 1.0).size()*dt
	var edge: float = (_log.get("edge "+what,[]) as Array).filter(func(at: float) -> bool: return d.clock-at < 1.2).size()*dt
	blows.append([what,seen,d.clock,edge])
