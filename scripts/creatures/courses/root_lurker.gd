extends "res://scripts/creatures/courses/course.gd"
## The Root Lurker has more than one head. A cut one falls and lies there; the stump goes under the floor, only the crest of
## its leaves shows, and it hunts. Three hunts, no two alike: it runs at him through the floor; it runs and leaves thorns
## standing in its furrow; it walls him in with a ring of thorns that has one gap and bursts up in the middle. Then the next
## head is out, and fire and a cut end it as before (lurker_lesson.gd). A spell that meets the running crest stops the hunt:
## it comes up where it was struck, dazed and bare.
var hunt := {}       # {left, phase, at, lane, dir, far, from}
var _way := 0


func falls(a: Creature) -> bool:
	if part >= int(num("heads"))-1 or a.visual.cell_count() == 0:
		return false
	if hunt.is_empty():
		_dive(a)
	return true


func _dive(a: Creature) -> void:
	turn(part+1)
	var lesson = a.memory.root_lesson
	a.moves.interrupt("submerge")
	a.brain.set_mode("hunt")
	a.brain.cue("submerge")
	lesson.moving = true
	lesson.visible = true
	lesson._take = 0
	lesson._ash.clear()
	lesson._base = 0
	lesson._lost = 0
	lesson._glow_until = -1.0
	ghost(a)   # (its body is under the floor: what comes at him is the strip)
	hunt = {"left":int(row.runs[part-1]),"phase":"down","at":d.clock,"grown":false}
	Life.of(a).now("hunt",num("down_s"))
	d.flash(a.pos(),Color("8a6a3a"),0.6)


func drives(a: Creature, dt: float) -> bool:
	if hunt.is_empty():
		return false
	var lesson = a.memory.root_lesson
	var t: float = d.clock-float(hunt.at)
	if not lesson.moving:
		_caught(a)
		return false
	a.brain.go("burrow")
	Life.of(a).now("hunt",0.3)
	var deep := num("deep_m")
	match String(hunt.phase):
		"down":
			lesson._dip = deep*smoothstep(0.0,num("down_s"),t)
			if t >= num("down_s"):
				# Out of sight the next bud has opened: a whole head again.
				whole(a)
				a._row = a.react_row().duplicate(true)
				a._row.no_sever = true
				lesson._find_neck()
				_next(a)
		"aim":
			a.torso.linear_velocity = a.torso.linear_velocity*Vector3(0.8,1.0,0.8)
			a.face(d.player(),dt*2.0)
			lesson._dip = deep+num("shiver_m")*sin(t*40.0)
			sweep(hunt.lane,num("run_mps"))
			if t >= float(hunt.lane.near):
				hunt.phase = "run"
				hunt.at = d.clock
		"run":
			sweep(hunt.lane,num("run_mps"))
			lesson._dip = deep
			a.seek(hunt.to,num("run_mps"),dt)
			_furrow(a)
			if t >= float(hunt.far)/num("run_mps") or flat(a.pos()).distance_to(hunt.to) < 0.4:
				_next(a)
		"ring":
			var ang := float(hunt.turn)*clampf(t/num("ring_s"),0.0,1.0)*TAU
			var post: Vector3 = (hunt.mid as Vector3)+(hunt.first as Vector3).rotated(U,ang)*num("ring_m")
			lesson._dip = deep
			a.seek(post,num("ring_m")*TAU/num("ring_s")*1.25,dt)
			while int(hunt.laid) < int(num("ring_sides"))-1 and t/num("ring_s") > (float(hunt.laid)+0.6)/num("ring_sides"):
				_side(a,int(hunt.laid))
				hunt.laid += 1
			if t >= num("ring_s"):
				hunt.phase = "under"
				hunt.at = d.clock
				hunt.to = hunt.mid
				hunt.burst = Ground.of(a).open(row.burst,{"at":hunt.mid,"cue":"windup"})
		"under":
			lesson._dip = deep+0.3
			a.seek(hunt.to,num("run_mps"),dt)
			if hunt.burst.phase != "tell":
				_rise(a,false)
	return true


## The next run, the ring that ends the last hunt, or the burst under his feet.
func _next(a: Creature) -> void:
	hunt.at = d.clock
	if int(hunt.left) <= 0:
		if part == int(num("heads"))-1 and not hunt.has("mid"):
			hunt.phase = "ring"
			hunt.mid = keep(him(),num("ring_edge_m"))
			hunt.first = (flat(a.pos())-hunt.mid).normalized() if flat(a.pos()).distance_to(hunt.mid) > 0.3 else Vector3.RIGHT
			hunt.turn = 1.0 if rng.randf() < 0.5 else -1.0
			hunt.laid = 0
			a.brain.cue("snare")
			return
		hunt.phase = "under"
		var at := keep(him()+(flat(a.pos())-him()).limit_length(1.0)*0.4)
		hunt.to = at
		hunt.burst = Ground.of(a).open(row.burst,{"at":at,"cue":"windup"})
		return
	hunt.left -= 1
	hunt.phase = "aim"
	hunt.cut = 0.0
	var from := flat(a.pos())
	var to := him()-from
	var far := to.length()+num("past_m")
	to = to.normalized() if to.length() > 0.2 else a.torso.global_basis.z.slide(U).normalized()
	hunt.from = from
	hunt.to = keep(from+to*far)
	hunt.far = maxf(2.0,from.distance_to(hunt.to))
	hunt.lane = Ground.of(a).open(row.run,{"at":from,"dir":from.direction_to(hunt.to),"r1":hunt.far,"cue":"snare"})
	sweep(hunt.lane,num("run_mps"))


## The thorns it leaves in its furrow (from the second hunt on).
func _furrow(a: Creature) -> void:
	if part < 2:
		return
	var gone: float = flat(a.pos()).distance_to(hunt.from)
	if gone-float(hunt.cut) > num("hedge_every_m"):
		hunt.cut = gone
		Ground.of(a).open(row.hedge,{"at":flat(a.pos()),"dir":(hunt.from as Vector3).direction_to(hunt.to)})


func _side(a: Creature, i: int) -> void:
	var n := num("ring_sides")
	var out: Vector3 = (hunt.first as Vector3).rotated(U,float(hunt.turn)*TAU*(i+0.5)/n)
	var half := num("ring_m")*sin(PI/n)
	var dir := out.cross(U)
	Ground.of(a).open(row.hedge,{"at":(hunt.mid as Vector3)+out*num("ring_m")*cos(PI/n)-dir*half,"dir":dir,"r0":0.0,"r1":half*2.0,"stay":num("ring_stay_s")})


## The crest was struck: it comes up there, and its bare neck needs no fire.
func _caught(a: Creature) -> void:
	Ground.of(a).cancel()
	_rise(a,true)


func _rise(a: Creature, dazed: bool) -> void:
	var lesson = a.memory.root_lesson
	if hunt.phase == "down":
		whole(a)
		a._row = a.react_row().duplicate(true)
		a._row.no_sever = true
		lesson._find_neck()
	hunt = {}
	lesson._rise()
	lesson.safe_until = a.age+0.6
	if dazed:
		lesson._glow_until = a.age+num("bare_s")
		Life.of(a).now("caught",num("bare_s"))
	a.visual.position.y = 0.0


## What shows of it above the floor while it hunts.
func crest(a: Creature) -> Vector3:
	return flat(a.pos())+U*num("crest_m")
