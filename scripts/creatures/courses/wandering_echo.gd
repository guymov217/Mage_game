extends "res://scripts/creatures/courses/course.gd"
## The Echo repeats more than spells. Broken, it does not fall: it winds itself up and walks in his own steps. It runs the way
## he has just gone, a few breaths behind him, and every footprint rings again a moment later: who stands still is caught up
## with, who turns back walks into himself. The second time it repeats the way twice, one echo behind the other; the third
## time faster than he walked it. Each spell that meets it on the way shakes a stretch out of its memory. Where it stops it
## unrolls and listens again, and frost and a stone break it as before; the fourth break is the last.
var steps := []       # [where he was, when], newest last
var walk := {}        # {until, heads: [{at, i}], from}
var _mark := 0.0


func falls(a: Creature) -> bool:
	if a.visual.cell_count() == 0 or part >= row.walks.size():
		return false
	_wind(a)
	return true


func tick(_dt: float) -> void:
	if d.clock >= _mark:
		_mark = d.clock+num("step_s")
		if steps.is_empty() or (steps[-1][0] as Vector3).distance_to(him()) > num("step_m") or d.clock-float(steps[-1][1]) > num("still_s"):
			steps.append([him(),d.clock])
			if steps.size() > 90:
				steps.pop_front()


## It gathers into itself, whole again, at the start of the way.
func _wind(a: Creature) -> void:
	var b = a.brain
	turn(part+1)
	var way: Dictionary = row.walks[part-1]
	for key in ["frozen_until","silenced_until","blind_until","low_until","soft_until"]:
		a.memory.erase(key)
	b.pending = null
	b.listen_left = -1.0
	b._reset_copy()
	b.falling = false
	a.moves.interrupt("wound")
	d.cue(a,"weakness")
	for i in 7:
		d.flash(a.pos()+Vector3.FORWARD.rotated(U,TAU*i/7.0)*0.7+U*rng.randf_range(-0.4,0.4),Color("cfe6ff"),0.3)
	whole(a)
	for p: VoxelPart in a.parts:
		p.gravity_scale = 0.0
	var heads := []
	for late: Variant in way.behind:
		heads.append({"clock":d.clock-float(late),"last":Vector3.INF,"hold":num("wind_s")})
	walk = {"until":d.clock+float(way.for_s)+num("wind_s"),"heads":heads,"pace":float(way.pace),"at":d.clock,"shook":0}


## Where he was at that time.
func trod(when: float) -> Vector3:
	var out: Vector3 = steps[0][0] if not steps.is_empty() else him()
	for i in range(steps.size()-1,-1,-1):
		if float(steps[i][1]) <= when:
			out = steps[i][0]
			if i+1 < steps.size():
				var next: Array = steps[i+1]
				out = out.lerp(next[0],clampf((when-float(steps[i][1]))/maxf(0.05,float(next[1])-float(steps[i][1])),0.0,1.0))
			break
	return out


func drives(a: Creature, dt: float) -> bool:
	if walk.is_empty():
		return false
	var b = a.brain
	b.clock += dt
	b.go("approach")
	a.memory.state = "walk"
	a.memory.frozen_until = -1.0
	Life.of(a).now("walk",0.3)
	for i in walk.heads.size():
		var head: Dictionary = walk.heads[i]
		if float(head.hold) > 0.0:
			head.hold -= dt
			head.clock += dt
		else:
			head.clock = minf(d.clock-num("least_s"),float(head.clock)+dt*float(walk.pace))
		var at := trod(head.clock)
		if head.last == Vector3.INF or (head.last as Vector3).distance_to(at) > num("print_m") or d.clock-float(head.get("rang",-9.0)) > num("again_s"):
			head.last = at
			head.rang = d.clock
			if float(head.hold) <= 0.0:
				Ground.of(a).open(row.footprint,{"at":at,"sound":row.footprint.sound if i == 0 else ""})
		if i == 0:
			var whirl: float = d.clock*7.0
			var to := at+U*(num("low_m")+0.18*sin(whirl))
			a.seek(to,num("run_mps"),dt)
			a.face(a.pos()+Vector3(sin(whirl),0.0,cos(whirl)),dt*6.0)
	if d.clock >= float(walk.until):
		walk = {}
		a.memory.state = "drift"
		b.orbit = atan2(a.pos().z-him().z,a.pos().x-him().x)
		Life.of(a).now("unroll",num("unroll_s"))
		d.cue(a,"redraw")
	return true


func guards(_a: Creature) -> bool:
	return not walk.is_empty()


## On the way it is wound tight: a blow only shakes a stretch of the way out of it.
func took(a: Creature, _school: String, _payload: String, _form: String, at: Vector3) -> bool:
	if walk.is_empty():
		return false
	d.flash(at,Color("cfe6ff"),0.35)
	if int(walk.shook) < int(num("shakes")):
		walk.shook += 1
		walk.until = float(walk.until)-num("shake_s")
		for head: Dictionary in walk.heads:
			head.clock -= num("shake_s")*0.5
		d.cue(a,"listen")
	return true
