extends RefCounted
## The Devouring Cloud is broken four times, and each time its hunger is used in another way (docs/tech/boss_fights.md; numbers
## in living_bosses.json devouring_cloud.acts):
##   EYE     starve it: its eye opens in a wall of hail, and only from the calm under it does steam reach its heart.
##   HEAVY   it hangs too high to be reached. What it swallows stays in its belly: stone and water drag it down to the floor,
##           and there it is too full to swallow: whatever burns bursts it.
##   TWINS   two of it share one hunger. What one eats is taken from the other, whose eye springs open: strike that one, and
##           not with what the first has just eaten.
##   LAST    it draws its own hail in over itself and the calm shrinks. From inside it, make it eat until it bursts.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Look := preload("res://scripts/creatures/boss_ground_look.gd")
enum {EYE,HEAVY,TWINS,LAST}
const NEVER := 1.0e6
const UP := Vector3.UP


static func cfg() -> Dictionary:
	return Ground.cfg("devouring_cloud").acts


## Only the story's own storm (the Master's keeps its older order; tests of its body hold its will or set memory.plain).
static func on(a: Creature) -> bool:
	return is_finite(a.next_attack) and a.memory.has("beat") and is_finite(float(a.memory.beat_at)) \
		and not a.memory.hard and a.director.activity == "" and not a.memory.get("plain",false)


static func act(a: Creature) -> int:
	return clampi(int(a.memory.breaks),EYE,LAST) if on(a) else EYE


static func twin(a: Creature) -> Creature:
	for other: Creature in a.director.Boss.Storm._cells(a):
		if other != a:
			return other
	return null


static func sunk(a: Creature) -> bool:
	return on(a) and act(a) == HEAVY and a.memory.hungry


## How long it must be starved until it opens by itself (in some parts it never does).
static func fast(a: Creature) -> float:
	var s := float((cfg().fast_s as Array)[act(a)])
	return s if s > 0.0 and not (act(a) == TWINS and twin(a) != null) else (NEVER if act(a) != TWINS else float(cfg().fast_s[EYE]))


static func step(a: Creature, dt: float) -> void:
	var m := a.memory
	if not on(a):
		return
	if int(m.beat) > 0:
		m.break_goal = int(cfg().goal)   # (from its first blow on it is the fight in parts)
	m.fast_s = fast(a)
	if not m.has("belly") or int(m.get("belly_of",-1)) != act(a):
		m.belly = []
		m.belly_of = act(a)
		m.ate = ""
	if act(a) == HEAVY and not m.hungry and m.get("full",false):
		m.full = false   # (it has shaken some of it off, and climbs)
		m.belly = m.belly.slice(0,int(cfg().keep))
	if act(a) == LAST and m.hungry:
		var wall: Dictionary = Ground.of(a).find("hail_wall")
		if not wall.is_empty() and wall.phase == "live":
			wall.r0 = move_toward(float(wall.r0),float(cfg().calm_m[0]),float(cfg().shrink_mps)*dt)
			_redraw(a,wall)


static func _redraw(a: Creature, wall: Dictionary) -> void:
	if a.director.yard.headless or absf(float(wall.r0)-float(wall.get("drawn_r0",-9.0))) < 0.3:
		return
	wall.drawn_r0 = float(wall.r0)
	Look.recast(Ground.of(a),wall)


## Its eye has opened: how long it stays so.
static func opened(a: Creature) -> void:
	if on(a) and act(a) == LAST:
		a.memory.cool_until = a.age+float(cfg().last_s)
		a.memory.cool_cap = a.memory.cool_until


static func shut(a: Creature) -> void:
	if on(a) and act(a) == LAST and not a.memory.belly.is_empty():
		a.memory.belly.pop_back()


## A spell reaches it. True: this part has dealt with it.
static func hit(a: Creature, school: String, payload: String, steam: bool, walled: bool, at: Vector3) -> bool:
	if not on(a) or not a.memory.has("belly"):
		return false
	var m := a.memory
	var c := cfg()
	var d = a.director
	match act(a):
		EYE:
			if not m.hungry:
				return false
			if walled:
				d.flash(at,d.Boss.Storm.COOL,0.9)   # (the hail takes whatever comes from outside the calm)
				return true
			_wound(a,at,steam)
			return true
		HEAVY:
			if m.hungry:
				_wound(a,at,steam or school in c.burst_with or payload in c.burst_with)
				return true
			if not school in c.heavy and not payload in c.heavy:
				return false
			_swallow(a,school if school in c.heavy else payload,at)
			m.fed = a.age
			if m.belly.size() >= int(c.need):
				m.full = true
				_gape(a,float(c.sunk_s))
			return true
		TWINS:
			var other := twin(a)
			if m.hungry:
				if school != String(m.ate) or steam:
					_burst(a,at)
				return true   # (what it has just eaten through the other one does it no harm)
			if other == null:
				return false
			_swallow(a,school,at)
			m.fed = a.age
			other.memory.ate = school
			if a.age >= float(other.memory.recover_until):
				_gape(other,float(c.twin_open_s))
			return true
		LAST:
			if not m.hungry:
				return false
			if walled:
				d.flash(at,d.Boss.Storm.COOL,0.9)
				return true
			for i in (2 if steam else 1):
				_swallow(a,school if i == 0 else payload,at)
			var wall: Dictionary = Ground.of(a).find("hail_wall")
			if not wall.is_empty():
				wall.r0 = minf(float(wall.r0)+float(c.push_m),float(c.calm_m[1]))
				_redraw(a,wall)
			if m.belly.size() >= int(c.gorge):
				_burst(a,at)
			return true
	return false


## A spell in its open eye. What is right for this part bursts it at once, anything else does half of that.
static func _wound(a: Creature, at: Vector3, right: bool) -> void:
	if right or a.memory.get("half",false):
		_burst(a,at)
		return
	a.memory.half = true
	a.director.flash(at,Color.WHITE,0.7)
	a.director.cue(a,"hit")
	Life.of(a).lash(at-a.pos()+Vector3.UP,0.8)


## It is struck where it is open. In some parts that has to be done more than once: it spills half of what it holds, and shuts.
static func _burst(a: Creature, at: Vector3) -> void:
	var m := a.memory
	var other := twin(a)
	m.half = false
	var n := int(m.get("bursts",0))+1
	if n >= int((cfg().bursts as Array)[act(a)]):
		m.bursts = 0
		if other != null:
			other.memory.bursts = 0
		a.director.Boss.Storm._break(a,at)
		return
	m.bursts = n
	if other != null:
		other.memory.bursts = n
	m.belly = m.belly.slice(0,int(cfg().keep))
	m.full = false
	m.hungry = false
	m.ate = ""
	m.fed = a.age
	Ground.of(a).end("hail_wall")
	a.next_attack = maxf(a.next_attack,a.age+float(cfg().reel_s))
	m.beat_at = maxf(float(m.beat_at),a.next_attack)
	a.director.flash(at,Color.WHITE,1.0)
	a.director.cue(a,"hit")
	Life.of(a).lash(at-a.pos()+Vector3.UP*2.0,1.3)
	if not a.director.yard.headless:
		a.director.Boss.Storm.CloudArt.burst(a)


static func _swallow(a: Creature, school: String, at: Vector3) -> void:
	a.memory.belly.append(school)
	a.memory.swelled = a.age
	a.director.flash(at,Wizard.school_color(school),0.8)
	a.director.cue(a,"hit")
	Life.of(a).lash(Vector3.DOWN,0.6)


## It hangs open, helpless, for a while.
static func _gape(a: Creature, seconds: float) -> void:
	var m := a.memory
	a.director.Boss.Storm._interrupt(a)
	a.director.Boss.Storm._clear_charges(m)
	m.hail.clear()
	m.hungry = true
	m.open_at = a.age
	m.cool_until = a.age+seconds
	m.cool_cap = m.cool_until
	Ground.of(a).cancel()
	a.director.flash(a.pos(),a.director.Boss.Storm.COOL,1.1)
	a.director.cue(a,"weakness")
	Life.of(a).lash(Vector3.DOWN,0.9)


# ---------------------------------------------------------------------------------------------------------- the next step

## The storm's next step, from its own state (boss_clue.gd).
static func next(a: Creature) -> Dictionary:
	var d = a.director
	var Clue = d.Clue
	var c := cfg()
	var part := act(a)
	var cells: Array = d.Boss.Storm._cells(a)
	if cells.is_empty():
		return {}
	var mark := a
	for cell: Creature in cells:
		if cell.memory.hungry and cell.age >= float(cell.memory.recover_until):
			mark = cell
	var m := mark.memory
	var out: Dictionary = Clue.row("shut","Wait for the eye to open. Dodge the storm.","",mark.pos(),{"shut":true})
	var wide := {"wide":1.0,"out":1.2,"open":true,"until":float(m.cool_until),"span":float(m.cool_until)-float(m.get("open_at",m.cool_until))}
	if mark.age < float(m.recover_until):
		pass
	elif m.hungry:
		var wall: Dictionary = Ground.of(mark).find("hail_wall")
		var calm: bool = wall.is_empty() or Ground._flat(d.player()).distance_to(wall.at) <= float(wall.r0)
		if not calm:
			out = Clue.row("calm","Step into the calm under its eye.","",(wall.at as Vector3)+UP*0.15,{"walk":true,"stand":wall.at,"wide":float(wall.r0)*0.8,"until":wide.until,"span":wide.span})
		elif part == LAST:
			out = Clue.row("gorge","Feed it any spell from inside until it bursts!","earth",mark.pos(),wide.merged({"any":true}))
		elif part == TWINS:
			out = Clue.row("twin_open","Strike the open eye, but not with what it has just eaten!","fire" if String(m.ate) != "fire" else "earth",mark.pos(),
				wide.merged({"any":true,"but":[String(m.ate)]}))
		elif part == HEAVY:
			out = Clue.row("sunk","It is too full to fly. Burst it with Fire!","fire",mark.pos(),wide.merged({"any":true}))
		else:
			out = Clue.row("eye","Aim a Fire and Water Bolt at the open eye.","fire",mark.pos(),wide.merged({"payload":"water","combo":true,"any":on(a)}))
	elif part == EYE and int(m.charges) > 0:
		out = Clue.row("drain","Hold fire. Ice drains a charge.","ice",mark.pos())
	elif part == HEAVY:
		out = Clue.row("feed","Feed it Earth until it is too heavy to fly.","earth",mark.pos(),{"with":c.heavy,"wide":1.0,"out":1.2})
	elif part == TWINS and cells.size() > 1:
		for cell: Creature in cells:
			if twin(cell).age >= float(twin(cell).memory.recover_until) and cell.age >= float(cell.memory.recover_until):
				out = Clue.row("twin","Strike one with any spell: the eye of the other opens.","earth",cell.pos(),{"any":true,"wide":1.0,"out":1.2})
				break
	var meals := 0
	for cell: Creature in cells:
		meals += (cell.memory.get("belly",[]) as Array).size()
	out.done = [int(m.breaks),int(m.get("bursts",0)),int(m.get("half",false)),cells.any(func(x: Creature) -> bool: return x.memory.hungry),meals]
	out.parts = [m.get("belly",[]).size(),int(c.need)] if part == HEAVY and not m.hungry else [m.get("belly",[]).size(),int(c.gorge)] if part == LAST \
		else [int(m.get("bursts",0)),int((c.bursts as Array)[part])]
	return out


# ------------------------------------------------------------------------------------------------------------ how it looks

## Where it hangs: every stone in it drags it lower.
static func place(a: Creature, goal: Vector3) -> Vector3:
	if not on(a) or act(a) != HEAVY or a.age < float(a.memory.recover_until):
		return goal
	var full := clampf(float(a.memory.get("belly",[]).size())/float(cfg().need),0.0,1.0)
	if a.memory.hungry:
		goal = a.pos()
		full = 1.0
	goal.y = lerpf(float(cfg().high_m),float(cfg().sag_m),full)
	return goal


static func swell(a: Creature) -> float:
	if not on(a) or not a.memory.has("belly"):
		return 1.0
	var bump := 0.10*exp(-3.0*(a.age-float(a.memory.get("swelled",-9.0))))*sin((a.age-float(a.memory.get("swelled",-9.0)))*16.0)
	return 1.0+float(cfg().swell)*a.memory.belly.size()+bump


## What it has swallowed is seen turning in its belly.
static func cells(a: Creature, side: Vector3, face: Vector3, size: float) -> Array:
	var out := []
	if not on(a) or not a.memory.has("belly"):
		return out
	var n: int = a.memory.belly.size()
	for i in n:
		var hue := Wizard.school_color(a.memory.belly[i])
		var turn := a.age*0.9+TAU*i/maxf(1.0,n)
		var p := face*0.86+(side*cos(turn)*0.95+face.normalized()*sin(turn)*0.35+Vector3.DOWN*(0.62+0.12*sin(a.age*2.1+i)))*size
		for k in 7:
			out.append(VoxelShape.cube(p+Vector3(sin(k*2.4),cos(k*1.7),sin(k*4.1))*0.17,0.24-0.02*(k%3),hue.darkened(0.12*(k%3)),0.0 if k%3 else 1.1))
	return out
