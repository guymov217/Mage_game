extends "res://scripts/creatures/courses/course.gd"
## The moths have eaten so many of his strokes that they write themselves. The flock flies out to the corners of a figure
## round him, dust falls along its lines, and each moth goes down its own line: five of them write a star, four a square,
## three a triangle, two a cross, the last one a single stroke. After the last line they rest where it ended, wings open.
## In the corners of the hall hang the next ones in their silk. Whenever the flock is thin some hatch, one at first and
## three together at the last. Fire on the silk only wakes the one in it, and one just hatched or writing is wrapped
## in its own dust: a spell burns the dust off, and the line it meant to write flares all the same. Written, the dust lies on the floor,
## and it burns as he learnt.
var figure := {}      # {phase, at, who:{a: {from,to,lane}}}
var _next := 0.0
var _hatch_at := INF
var silk := {}        # moth -> its silk (VoxelShape, null without a picture), hung at home


func begin() -> void:
	_next = d.clock+num("first_s")
	for spot: Array in row.cocoons:
		var at := Vector3(float(spot[0]),num("hang_m"),float(spot[1]))
		var a: Creature = d.spawn("glyph_moth",at)
		if a == null:
			continue
		a.home = at
		a.memory.state = "silk"
		a.moves.interrupt("silk")
		silk[a] = _wrap(at)


func _wrap(at: Vector3) -> VoxelShape:
	if d.yard.headless:
		return null
	var v := VoxelShape.new()
	d.add_child(v)
	v.top_level = true
	v.global_position = at
	return v


func loose() -> Array:
	return d.active.filter(func(a: Creature) -> bool: return a.alive and not silk.has(a))


func falls(a: Creature) -> bool:
	if silk.has(a):
		_wake(a)
		return true
	if dusty(a):
		_shake(a)
		return true
	if _spared(a):
		return true
	if loose().size() <= int(num("thin"))+1 and not silk.is_empty():
		_hatch_at = minf(_hatch_at,d.clock+(num("hatch_s") if loose().size() > 1 else 0.2))
	return false


## It is out, and flies.
func _wake(a: Creature) -> void:
	_unwrap(a)
	a.memory.state = "drift"
	a.memory.act = part
	a.memory.dust = true
	a.age = maxf(a.age,1.0)
	d.cue(a,"flutter")


func guards(a: Creature) -> bool:
	return silk.has(a) or dusty(a) or _spared(a)


func dusty(a: Creature) -> bool:
	return a.memory.get("dust",false)


## Shaken a moment ago.
func _spared(a: Creature) -> bool:
	return d.clock < float(a.memory.get("safe_until",0.0))


## The silk takes the blow for it, and lets it go too early; the dust takes it.
func took(a: Creature, _school: String, _payload: String, _form: String, _at: Vector3) -> bool:
	if dusty(a):
		_shake(a)
		return true
	if not silk.has(a):
		return _spared(a)
	_wake(a)
	return true


func _shake(a: Creature) -> void:
	if not figure.is_empty():
		figure.who.erase(a)
	a.memory.dust = false
	a.memory.safe_until = d.clock+num("shook_s")   # (that fire is spent on the dust)
	a.memory.state = "drift"
	d.cue(a,"flutter")
	for i in 6:
		d.flash(a.pos()+Vector3(rng.randf_range(-0.4,0.4),rng.randf_range(-0.3,0.3),rng.randf_range(-0.4,0.4)),Color("f2c98a"),0.3)


func _unwrap(a: Creature) -> void:
	if silk.has(a):
		if is_instance_valid(silk[a]):
			silk[a].queue_free()
		silk.erase(a)
		for i in 5:
			d.flash(a.pos()+Vector3(rng.randf_range(-0.3,0.3),rng.randf_range(-0.3,0.3),rng.randf_range(-0.3,0.3)),Color("e6d6c0"),0.25)


func tick(_dt: float) -> void:
	for a: Creature in loose():
		if dusty(a) and d.clock >= float(a.memory.get("fleck",0.0)):
			a.memory.fleck = d.clock+num("fleck_s")
			d.flash(a.pos()-U*0.15,Color("f2c98a"),0.2)
	for a in silk.keys():
		if not is_instance_valid(a) or not a.alive:
			silk.erase(a)
	if d.clock >= _hatch_at:
		_hatch_at = INF
		turn(part+1)
		for i in int(row.hatch[mini(part,row.hatch.size())-1]):
			if silk.is_empty():
				break
			var near: Creature = silk.keys()[0]
			_wake(near)
		if loose().size() <= int(num("thin")) and not silk.is_empty():
			_hatch_at = d.clock+num("hatch_s")
	if figure.is_empty():
		if d.clock >= _next and not loose().is_empty() and not Ground.fallen(d):
			_draw()
		return
	var who: Dictionary = figure.who
	for a in who.keys():
		if not is_instance_valid(a) or not a.alive:
			who.erase(a)
	var t: float = d.clock-float(figure.at)
	match String(figure.phase):
		"out":
			for a: Creature in who:
				sweep(who[a].lane,num("write_mps"))
			if t >= float(row.line.tell) or who.is_empty():
				figure.phase = "write"
				figure.at = d.clock
				figure.last = 0.0
				for a: Creature in who:
					d.cue(a,"flutter")
					figure.last = maxf(figure.last,float(who[a].far)/num("write_mps"))
		"write":
			for a: Creature in who:
				sweep(who[a].lane,num("write_mps"))
			if t >= float(figure.last)+0.15:
				figure.phase = "rest"
				figure.at = d.clock
				for a: Creature in who:
					a.memory.dust = false   # (all of it lies along the line now)
					Life.of(a).now("rest",num("rest_s"))
		"rest":
			if t >= num("rest_s"):
				for a: Creature in who:
					a.memory.state = "drift"
				figure = {}
				_next = d.clock+num("between_s")


## Corners round a middle that is not him: one line of every figure goes through where he stands.
func _draw() -> void:
	var flock := loose().slice(0,5)
	var n := flock.size()
	var big := num("figure_m")
	var turned := rng.randf()*TAU
	var out := Vector3.FORWARD.rotated(U,turned)
	var mid := him()
	var lines := []
	match n:
		1,2:
			for i in n:
				var way := out.rotated(U,PI*0.5*i)
				lines.append([mid-way*big,mid+way*big])
		_:
			var step := 2 if n == 5 else 1
			mid = him().limit_length(6.5)-out*big*cos(PI*step/n)*(1.0 if (him()-out).length() > (him()+out).length() else -1.0)
			var ring := []
			for i in n:
				ring.append(mid+out.rotated(U,TAU*i/n+PI*step/n)*big)
			for i in n:
				lines.append([ring[i],ring[(i+step)%n]])
	figure = {"phase":"out","at":d.clock,"who":{}}
	for i in n:
		var a: Creature = flock[i]
		a.moves.interrupt("write")
		a.memory.dust = true
		var from: Vector3 = lines[i][0]
		var to: Vector3 = lines[i][1]
		var lane: Dictionary = Ground.of(a).open(row.line,{"at":from,"dir":from.direction_to(to),"r1":from.distance_to(to),"cue":"commit" if i == 0 else "","sound":row.line.sound if i == 0 else ""})
		sweep(lane,num("write_mps"))
		figure.who[a] = {"from":from,"to":to,"far":from.distance_to(to),"lane":lane}


func drives(a: Creature, dt: float) -> bool:
	if silk.has(a):
		# It turns and twitches on its thread, more the sooner it hatches.
		var stir := 1.0 if _hatch_at < INF else 0.35
		var hang: Vector3 = a.home+Vector3(sin(a.age*1.3+a.serial),0.0,cos(a.age*1.1+a.serial*2.0))*0.16*stir
		a.torso.gravity_scale = 0.0
		a.seek(hang,1.2,dt)
		a.face(a.pos()+Vector3(sin(a.age*0.8),0.0,cos(a.age*0.8)),dt)
		var v = silk[a]
		if is_instance_valid(v):
			_spin(v,a,stir)
		return true
	if figure.is_empty() or not figure.who.has(a):
		return false
	if a.rx != null and (a.rx.busy() or a.rx.lying()):
		return false   # (thrown out of its line: its dust stays, it does not)
	var line: Dictionary = figure.who[a]
	a.brain.flap += dt
	a.brain.clock += dt
	a.torso.gravity_scale = 0.0
	match String(figure.phase):
		"out":
			a.brain.go("approach")
			a.memory.state = "write"
			a.seek(line.from+U*num("out_high_m"),num("out_mps"),dt)
			a.face(line.to,dt*2.0)
		"write":
			a.brain.go("attack")
			var gone := minf(1.0,(d.clock-float(figure.at))*num("write_mps")/float(line.far))
			a.seek((line.from as Vector3).lerp(line.to,gone)+U*num("write_high_m"),num("write_mps")*1.6,dt)
			a.face(line.to,dt*4.0)
		"rest":
			a.brain.go("idle")
			a.memory.state = "rest"
			a.seek(line.to+U*(num("rest_high_m")+0.05*sin(a.age*7.0)),2.0,dt)
			a.face(d.player(),dt)
	return true


func _spin(v: VoxelShape, a: Creature, stir: float) -> void:
	v.global_position = a.pos()
	var out := []
	var twist: float = a.age*0.7*stir
	for i in 34:
		var y := lerpf(-0.30,0.36,i/33.0)
		var wide := 0.21*sqrt(maxf(0.05,1.0-pow((y-0.03)/0.36,2.0)))
		var ang := i*2.4+twist
		out.append([Vector3(cos(ang)*wide,y,sin(ang)*wide),0.085,Color("e9dfcb").lerp(Color("b29ab8"),0.5+0.5*sin(i*1.7)),0.25+0.5*stir*(0.5+0.5*sin(a.age*6.0)),0.0])
	for i in 12:
		out.append([Vector3(0.0,0.4+i*0.22,0.0),0.035,Color("d9cfc0"),0.1,0.0])
	v.set_cubes(out)
