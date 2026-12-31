extends Node3D
## A hint is a promise (docs/tech/boss_fights.md). Each boss, and each longer fight, has one function that says from its own state
## what the next step is: `next`. Everything that tells the player anything reads that one answer: the strip and its glyph
## (trial_view._guide), the mark at the edge of the picture (_focus), the ring of gold beads round the place that can be struck
## now, and the thread of light. There is no second copy of it anywhere.
##   id      the step's name; {} or "" is: nothing to say
##   say     its few words (an English key of the locales)
##   school, payload, combo, bolt    the spell its glyph shows, which always works
##   any     every other school does it too (more slowly, if it is not the one shown); `with` names those that do, if not all
##   at      the place to strike, in the world (INF: none now)
##   via     floor points on the way there, when it cannot be reached from where he stands; `stand` is the last of them
##   until, span   when the opening ends (the creature's age) and how long it was: the beads go out one by one
##   but     the schools that do nothing here although `any` is set
##   walk    `at` is a place to stand in, not to strike: the ring lies on the floor there
##   shut    the place cannot be struck yet (no ring): a wait, or a dodge, with its own words
##   done    everything he has achieved, as an array: it changes when, and only when, a blow has counted
##   parts   [done, needed] of the small steps inside this act (the marks under the boss's bar)
## The looks and times are data/creatures/boss_clue.json.
const TABLE := "res://data/creatures/boss_clue.json"
const UP := Vector3.UP

static var _table := {}
var d                           # CreatureDirector
var step := {}                  # the next step, as of this tick
var stuck := 0.0                # seconds of the fight without progress
var pulls := 0                  # threads that came by themselves since the last progress
var refusals := 0               # blows that did not count, each of them answered (tests)
var threads := 0                # threads drawn (tests)
var thread := {}                # the one on its way: {path, long, t, k}
var drift := Vector3.ZERO       # how the marked place moves now, m/s
var sent := {}                  # the root each spell let go inside the ring was sent at: {cast: slot}
var _done: Variant = null
var _grace := -INF
var _counted := -1              # the cast that has done something: what is left of it is no wrong try
var _next_pull := INF
var _last_knock := -INF
var _t := 0.0
var _frame := -1
var _ring: VoxelShape
var _line: VoxelShape
var _chips: VoxelShape
var _sparks := []


static func cfg(part: String) -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table[part]


static func create(director) -> Node3D:
	var out = load("res://scripts/creatures/boss_clue.gd").new()
	out.d = director
	out.name = "BossClue"
	return out


## What the fight's own state says now.
static func next(director) -> Dictionary:
	if director.active.is_empty():
		return {}
	var a: Creature = director.active[0]
	if a.memory.has("anchors"):
		return director.Boss.Green.next(a)
	if a.memory.has("storm"):
		return director.Boss.Storm.Acts.next(a)
	if a.memory.has("atlas"):
		return director.Boss.Atlas.Acts.next(a)
	if a.memory.has("vault"):
		return director.Boss.Whale.Acts.next(a)
	return {}


## A step with every key in its place.
static func row(id: String, say: String, school: String, at: Vector3, more := {}) -> Dictionary:
	var out := {"id":id,"say":say,"school":school,"at":at,"bolt":true,"any":false,"with":[],"but":[],"walk":false,"via":[],"stand":Vector3.INF,
		"until":INF,"span":0.0,"shut":false,"done":[],"parts":[0,0],"wide":0.5,"out":0.45,"open":false}
	out.merge(more,true)
	return out


## The plan the strip and its glyph show ({}: this fight has none here).
func plan() -> Dictionary:
	return shown(next(d))


static func shown(s: Dictionary) -> Dictionary:
	if s.is_empty() or s.id == "":
		return {}
	var out := {"goal":Loc.t(s.say)}
	if s.shut or s.school == "":
		out.release = true
		return out
	out.school = s.school
	for key: String in ["bolt","combo","payload","beam","nova"]:
		if s.has(key):
			out[key] = s[key]
	return out


func focus() -> Vector3:
	return step.get("at",Vector3.INF)


## Which of his spells he can really draw here: the first of `wish` that is open to him.
static func known(director, wish: Array) -> String:
	for school: String in wish:
		if director.caster.symbols.has(director.glyph(school)):
			return school
	return ""


# ---------------------------------------------------------------------------------------------------- did my blow count

## Before a contact is resolved, and after it: the same question, asked of the same function.
func before() -> Array:
	var s := next(d)
	return [s.get("id",""),s.get("done",[]).duplicate(true)]


## `had`: what before() said. Returns whether the blow counted.
func judge(had: Array, at: Vector3, serial := 0) -> bool:
	if d.finished:
		return true
	var s := next(d)
	if had[1] != s.get("done",[]):
		_moved_on()
		_counted = serial
		_grace = d.clock+float(cfg("wrong").grace_s)
		return true
	if String(s.get("id","")) == "" or s.get("done",[]).is_empty() or serial > 0 and serial == _counted or d.clock < _grace:
		return false
	refuse(at,s)
	return false


## A blow on a shut place: a dull knock, sparks that slide off, and the thread from there to what comes first.
func refuse(at: Vector3, s: Dictionary) -> void:
	var w := cfg("wrong")
	if d.clock-_last_knock < float(w.every_s):
		return
	_last_knock = d.clock
	refusals += 1
	_sound(w.sound,at,float(w.db))
	if (s.at as Vector3).is_finite():
		draw(at,s,1.0)
	if d.yard.headless:
		return
	var from: Vector3 = d.hand()
	var back := at.direction_to(from)
	for i in int(w.sparks):
		var turn := TAU*(i+0.35*sin(i*7.3))/float(w.sparks)
		var side := back.cross(UP).normalized()*cos(turn)+UP*(0.55+0.5*sin(turn))
		_sparks.append([at+back*0.12,(side+back*0.5)*float(w.side_mps)*(0.6+0.4*absf(sin(i*3.7))),0.0])


## The ring round the Heart of the Pot promises that a spell sent off inside it strikes the place it stands round. So the spell he
## lets go there flies to that place, and to where it will have swung by then. Outside the ring, without one, or in the Master's trials his aim is
## his own. `point`: where his crosshair lies. Returns {from, to, over}, or {} when it is left as he aimed it.
func lead(tip: Vector3, point: Vector3, mps: float, thick := 0.28) -> Dictionary:
	var at: Vector3 = step.get("at",Vector3.INF)
	if d.active.is_empty() or not d.active[0].memory.has("anchors"):
		return {}   # (the tree alone: its vines, benches and dead roots leave narrow ways. At every other boss his aim is his own)
	if d.difficulty == "hard" or d.finished or not at.is_finite() or step.shut or step.walk or not point.is_finite():
		return {}
	var eye: Vector3 = d.yard.magister.global_position
	var far := maxf(0.5,at.distance_to(eye))
	var r := float(step.wide)*clampf(far/9.0,1.0,1.7)
	if eye.direction_to(point).angle_to(eye.direction_to(at)) > atan2(r,far):
		return {}
	var now := at
	at += (drift*tip.distance_to(at)/maxf(mps,1.0)).limit_length(0.7)
	# (a line that passes the trunk by a finger's breadth is taken only when none leaves it more room)
	for spare: float in cfg("lead").spare_m:
		for to: Vector3 in [at,now]:
			var way: Dictionary = d.Boss.Green.Acts.line(d.active[0],tip,to,thick,spare)
			if way.open:
				return {"from":way.from,"to":way.to,"over":way.over}
	return {}


func _sound(name_: String, at: Vector3, db := 0.0) -> void:
	if SoundDirector.current != null:
		SoundDirector.current.play(name_,at,"",db)


# ------------------------------------------------------------------------------------------------- the thread of light

## Beads of light run from `from` to the place of step `s`, by the way that leads there.
func draw(from: Vector3, s: Dictionary, k := 1.0) -> void:
	if not (s.get("at",Vector3.INF) as Vector3).is_finite() or not from.is_finite():
		return
	threads += 1
	var c := cfg("thread")
	var path := [from]
	for p: Vector3 in s.via:
		path.append(Vector3(p.x,float(c.knee_m),p.z))
	if (s.via as Array).is_empty():
		var mid := from.lerp(s.at,0.5)
		path.append(mid+UP*(float(c.rise_m)+0.06*from.distance_to(s.at)))
	path.append(s.at)
	var smooth := Curve3D.new()
	for i in path.size():
		var p: Vector3 = path[i]
		var way := Vector3.ZERO
		if i > 0 and i < path.size()-1:
			way = ((path[i+1] as Vector3)-(path[i-1] as Vector3))/6.0
		smooth.add_point(p,-way,way)
	thread = {"path":smooth,"long":smooth.get_baked_length(),"t":0.0,"k":k,"to":s.at}


func _pull(k: float) -> void:
	var him: Vector3 = d.player()
	if not (step.at as Vector3).is_finite():
		return
	draw(him+d.aim().slide(UP).normalized()*0.7+UP*-0.25,step,k)


# --------------------------------------------------------------------------------------------------------- every tick

func advance(dt: float) -> void:
	_t += dt
	var was := step
	step = next(d)
	if step.is_empty():
		_hide()
		return
	if _done == null:
		_done = step.done.duplicate(true)
		_next_pull = float(cfg("stuck").beaten_s) if d.guide.losses > 0 else float(cfg("stuck").first_s)
	var moved := (step.at as Vector3)-(was.at as Vector3) if not was.is_empty() and (was.at as Vector3).is_finite() and (step.at as Vector3).is_finite() else Vector3.INF
	drift = drift.lerp(moved/maxf(dt,0.001),1.0-exp(-dt*12.0)) if moved.is_finite() and moved.length() < 8.0*dt+0.02 else Vector3.ZERO
	stuck += dt
	if step.done != _done:
		if _more(step.done,_done):
			_moved_on()
		_done = step.done.duplicate(true)
	if not was.is_empty() and was.id != step.id:
		# Each step hands over to the next: the light goes from the place he has just struck to the one that comes now.
		if (was.at as Vector3).is_finite() and not step.shut:
			draw(was.at,step,1.0)
		if step.open and d.active.size() > 0:
			d.cue(d.active[0],"weakness")
		elif is_finite(float(was.until)) and d.active[0].age >= float(was.until)-0.05:
			_sound(cfg("lapse").sound,was.at)   # (what was open has closed)
	if stuck >= _next_pull and not step.shut:
		var c := cfg("stuck")
		_pull(1.0+float(c.grow)*mini(pulls,int(c.grow_most)))
		pulls += 1
		_next_pull = stuck+float(c.again_s)
	if not thread.is_empty():
		thread.t += dt
		if thread.t > thread.long/float(cfg("thread").mps)+float(cfg("thread").hold_s):
			thread = {}
	if not d.yard.headless and floori(_t*float(cfg("look").fps)) != _frame:
		_frame = floori(_t*float(cfg("look").fps))
		_paint(1.0/float(cfg("look").fps))


func _moved_on() -> void:
	stuck = 0.0
	pulls = 0
	_next_pull = float(cfg("stuck").first_s)


## Farther than before: the first of the numbers that differs has grown. (What closes by itself is no progress.)
static func _more(now: Array, was: Array) -> bool:
	for i in mini(now.size(),was.size()):
		if now[i] != was[i]:
			return not now[i] is String and float(now[i]) > float(was[i])
	return false


func _hide() -> void:
	for s in [_ring,_line,_chips]:
		if is_instance_valid(s):
			s.visible = false


func _shape(now: Variant) -> VoxelShape:
	if is_instance_valid(now):
		return now
	var out := VoxelShape.new()
	add_child(out)
	return out


func _paint(dt: float) -> void:
	_ring = _shape(_ring)
	_line = _shape(_line)
	_chips = _shape(_chips)
	var l := cfg("look")
	var gold := Color(l.gold)
	var at: Vector3 = step.at
	_ring.visible = at.is_finite() and not step.shut
	if _ring.visible:
		var cam: Camera3D = d.yard.magister
		var to := at.direction_to(cam.global_position)
		var side := UP.cross(to).normalized()
		var up := to.cross(side)
		if step.walk:
			side = Vector3.RIGHT
			up = Vector3.FORWARD
		var n := int(l.beads)
		var share := 1.0
		var hz := float(l.pulse_hz)
		if is_finite(float(step.until)):
			var left := maxf(0.0,float(step.until)-d.active[0].age)
			share = left/maxf(0.1,float(step.span))
			if left < float(l.hurry_s):
				hz = float(l.hurry_hz)
		var beat := 0.5+0.5*sin(_t*TAU*hz)
		var r := float(step.wide)*(1.0+float(l.swing)*beat)
		var far := clampf(at.distance_to(cam.global_position)/9.0,1.0,1.7)   # (as large in the picture from across the hall)
		var out := []
		var centre := at+(UP*0.1 if step.walk else to*float(step.out))
		if step.walk:
			far = 1.0
		for i in n:
			if i >= ceili(share*n-0.001):
				continue
			var turn := TAU*i/n
			var p := centre+(side*sin(turn)+up*cos(turn))*r*far
			out.append([p,float(l.cube_m)*far*(1.5 if i%4 == 0 else 1.0),gold,float(l.glow)*(0.55+0.65*beat),0.0])
		_ring.set_cubes(out)
	_line.visible = not thread.is_empty()
	if _line.visible:
		var c := cfg("thread")
		var head := float(thread.t)*float(c.mps)
		var tail := float(c.tail_m)*float(thread.k)
		var fade := clampf((thread.long/float(c.mps)+float(c.hold_s)-thread.t)/0.4,0.0,1.0)
		var out := []
		var s := maxf(0.0,minf(head,thread.long)-tail)
		while s < minf(head,thread.long) and out.size() < int(c.most):
			var u := clampf(1.0-(head-s)/(tail+0.01),0.15,1.0)
			var p: Vector3 = (thread.path as Curve3D).sample_baked(s)
			out.append([p+UP*0.05*sin(s*5.0-_t*9.0),float(c.bead_m)*float(thread.k)*(0.6+0.7*u)*fade,gold.lerp(Color(l.white),u*u),float(l.glow)*u*fade,0.0])
			s += float(c.gap_m)
		_line.set_cubes(out)
	_chips.visible = not _sparks.is_empty()
	if _chips.visible:
		var w := cfg("wrong")
		var out := []
		for p: Array in _sparks:
			p[2] += dt
			p[1] += Vector3.DOWN*float(w.fall_mps2)*dt
			p[0] += p[1]*dt
			out.append([p[0],float(w.spark_m)*(1.0-p[2]/float(w.last_s)*0.7),Color(l.steel),0.0,0.6])
		_sparks = _sparks.filter(func(p: Array) -> bool: return p[2] < float(w.last_s))
		_chips.set_cubes(out)
