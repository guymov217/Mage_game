extends "res://scripts/creatures/courses/course.gd"
## The crane of the library calls the leaves of its book. Every page that burns to the end lets the next ones loose: they
## slide out from above the shelves, fold in the air into a frog, a box, a crane, and each has to be burnt or opened on its
## own terms (chapter_ai.gd). The last three are cranes that fly as one: a line of wings along the wall, three strips marked
## on the floor, and the pass, a stride above it; between two passes they dive at his hand as cranes do.
const Paper := preload("res://scripts/creatures/chapter_ai.gd")
var flight := {}       # the pass under way: {posts, way, lanes, at, phase}
var _fly_at := INF
var _turns := 0
var _coming := {}      # page -> where it lands, while it slides down
var _swoop := {}       # the page of a wave that comes down across him: page -> {from, lane}


func falls(a: Creature) -> bool:
	if d.active.size()-1 <= int(row.waves[mini(part,row.waves.size()-1)].left) and part < row.waves.size():
		_call(a.pos())
	return false


func _call(from: Vector3) -> void:
	var wave: Dictionary = row.waves[part]
	turn(part+1)
	var out := flat(from-d.player())
	out = out.normalized() if out.length() > 0.5 else Vector3.RIGHT
	for i in wave.pages.size():
		var page: Array = wave.pages[i]
		var at := _clear(him(),out.rotated(U,deg_to_rad(float(page[1]))),float(page[2]))
		var from_: Vector3 = at*float(row.shelf_k)
		var late := num("slide_s")
		if i == 0:
			from_ = _clear(him(),(him()-at).normalized(),num("swoop_from_m"))
		var a: Creature = d.spawn("foldling_crane",from_+U*num("shelf_m"),Paper.SHEET)
		if a == null:
			continue
		if i == 0:
			# The first one comes from over his shoulder: a sheet on its edge, down across the place where he stands.
			var way := him()-from_
			var h: Dictionary = Ground.of(a).open(row.swoop,{"at":from_,"dir":way.normalized(),"r1":way.length()+num("swoop_past_m"),"cue":"dive"})
			sweep(h,num("pass_mps"))
			_swoop[a] = {"from":from_,"lane":h}
			late = float(h.near)+float(h.r1)/num("pass_mps")
			at = keep(from_+way.normalized()*float(h.r1),num("page_edge_m"))
		Paper._fold(a,String(page[0]),true)
		a.memory.fold_start = a.age+late-0.4
		a.memory.fold_at = a.age+late
		a.memory.act = part
		a.next_attack = a.age+late+rng.randf_range(0.3,1.2)
		_coming[a] = at+U*(float(a.cfg.lift) if page[0] == Paper.CRANE else 0.4)
	_fly_at = d.clock+num("slide_s")+num("first_pass_s") if bool(wave.get("flock",false)) else INF
	sound("world.robe_move",d.player()+out*3.0)


## So far from him that way; where the hall ends, the other way round.
func _clear(from: Vector3, way: Vector3, far: float) -> Vector3:
	for i in 8:
		var at := from+way.rotated(U,TAU*i/8.0*(1.0 if i%2 == 0 else -1.0))*far
		if keep(at,num("page_edge_m")) == at:
			return at
	return keep(from+way*far,num("page_edge_m"))


func tick(_dt: float) -> void:
	for a in _coming.keys():
		if not is_instance_valid(a) or not a.alive or a.memory.fold_target == "":
			_coming.erase(a)
			_swoop.erase(a)
	for a: Creature in _swoop:
		sweep(_swoop[a].lane,num("pass_mps"))
	if flight.is_empty():
		if d.clock >= _fly_at:
			_line_up()
		return
	var wing: Array = flight.wing.filter(func(a) -> bool: return is_instance_valid(a) and a.alive and _able(a))
	flight.wing = wing
	if wing.is_empty():
		_over()
		return
	if flight.phase == "line" and (d.clock-float(flight.at) > num("line_s") or wing.all(func(a: Creature) -> bool: return a.pos().distance_to(flight.posts[a]) < 0.5)):
		flight.phase = "aim"
		flight.at = d.clock
		for a: Creature in wing:
			var from := flat(flight.posts[a])
			var g := Ground.of(a)
			var h: Dictionary = g.open(row.pass,{"at":from,"dir":flight.way,"cue":"dive"})
			sweep(h,num("pass_mps"))
			flight.lanes[a] = h
	elif flight.phase == "aim" and d.clock-float(flight.at) >= float((flight.lanes.values()[0] as Dictionary).near):
		flight.phase = "pass"
		flight.at = d.clock
		for a: Creature in wing:
			d.cue(a,"wing")
	elif flight.phase == "pass" and (d.clock-float(flight.at) > float(row.pass.r1)/num("pass_mps")+num("late_s") or wing.all(func(a: Creature) -> bool: return _along(a) > float(row.pass.r1)-0.4)):
		_over()
		return
	for a: Creature in wing:
		if flight.lanes.has(a):
			sweep(flight.lanes[a],num("pass_mps"))


## Fit to fly in the line: a whole crane that does not burn and is not folding.
func _able(a: Creature) -> bool:
	var m := a.memory
	return a.model_id == Paper.CRANE and m.fold_target == "" and m.burning.is_empty() and m.charred.is_empty() and not m.fallen \
		and Paper._free_to_move(a) and d.held != a


func _along(a: Creature) -> float:
	return (a.pos()-(flight.posts[a] as Vector3)).dot(flight.way)


func _line_up() -> void:
	var wing: Array = d.active.filter(func(a: Creature) -> bool: return _able(a) and not _coming.has(a))
	if wing.is_empty():
		_fly_at = d.clock+0.5
		return
	_turns += 1
	var way := Vector3.LEFT if _turns%2 == 1 else (Vector3.FORWARD if him().z > 0.0 else Vector3.BACK)
	var side := way.cross(U)
	var mid := him().dot(side)
	flight = {"wing":wing,"way":way,"posts":{},"lanes":{},"at":d.clock,"phase":"line"}
	var half: float = num("gap_m")*(wing.size()-1)*0.5
	mid = clampf(mid,-num("edge_m")+half,num("edge_m")-half)
	wing.sort_custom(func(x: Creature, y: Creature) -> bool: return x.pos().dot(side) < y.pos().dot(side))
	for i in wing.size():
		flight.posts[wing[i]] = -way*float(row.pass.r1)*0.5+side*(mid+num("gap_m")*i-half)+U*num("line_m")
		wing[i].telegraph = 0.0
		wing[i].memory.flying_until = 0.0


func _over() -> void:
	for a in flight.wing:
		a.next_attack = maxf(a.next_attack,a.age+rng.randf_range(0.3,1.0))
	flight = {}
	_fly_at = d.clock+num("between_s")


func drives(a: Creature, dt: float) -> bool:
	var out := flat(a.pos())
	var strays: bool = keep(out,num("page_edge_m")) != out or a.pos().y > num("page_high_m")
	if strays and not (not flight.is_empty() and a in flight.wing) and not _coming.has(a) and d.held != a:
		# Never up among the shelves, where no spell reaches it: it comes back over the floor first.
		var way := keep(out,num("page_edge_m")-0.6)
		if a.model_id == Paper.CRANE or a.pos().y > num("page_high_m"):
			slip(a,way+U*minf(a.pos().y,2.6),num("slide_mps"),dt)
			Paper._burn(a)
			Paper._paper_dead(a)
			return a.memory.fold_target == ""
	if _swoop.has(a):
		var h: Dictionary = _swoop[a].lane
		var gone: float = (d.clock-float(h.born)-float(h.near))*num("pass_mps")
		var along: Vector3 = _swoop[a].from+(h.dir as Vector3)*clampf(gone,0.0,float(h.r1))
		var dip := smoothstep(0.0,1.0,clampf(gone/maxf(0.5,float(h.r1)-num("swoop_past_m")),0.0,1.0))
		a.face(along+(h.dir as Vector3)*2.0,dt*4.0)
		a.seek(along+U*(lerpf(num("shelf_m"),num("low_m"),dip)+(0.08*sin(a.age*23.0) if gone < 0.0 else 0.0)),num("pass_mps")*1.3,dt)
		return false
	if _coming.has(a):
		a.seek(_coming[a],num("slide_mps"),dt)
		return false
	var m := a.memory
	if a.model_id == Paper.SHEET and m.fold_target == "" and a.age > float(m.hold)+num("spent_s") and d.held != a:
		var holes: Dictionary = a.visual.paper_holes()
		if [Paper.CRANE,Paper.FROG,Paper.BOX].all(func(shape: String) -> bool: return Paper.Fold.locked(shape,holes)):
			a.visual.fade_knot()   # (too torn to be anything any more: its ink goes out)
			d.defeat(a)
			return true
	if a.model_id == Paper.BOX and m.fold_target == "" and a.age > float(m.hold)+0.3 and Paper._free_to_move(a) and not a.moves.busy() and d.held != a:
		# Too torn to fold into anything else: it rolls after him, lid clapping, until it is opened or eaten by the fire.
		Paper._burn(a)
		if not Paper._paper_dead(a) and flat(a.pos()).distance_to(him()) > num("clap_m"):
			Paper._tumble(a,d.player(),dt)
			return true
		return false
	if flight.is_empty() or not a in flight.wing or not _able(a):
		return false
	if a.age >= m.beat:
		d.cue(a,"wing")
		m.beat = a.age+0.5/float(m.spec.motion.crane_beat_hz)
	if flight.phase == "pass":
		var low := lerpf(num("line_m"),num("low_m"),clampf(_along(a)/3.0,0.0,1.0))
		var to: Vector3 = (flight.posts[a] as Vector3)+flight.way*(float(row.pass.r1)+1.0)
		a.face(to,dt*3.0)
		a.seek(Vector3(to.x,low,to.z),num("pass_mps"),dt)
	else:
		a.seek(flight.posts[a],num("gather_mps"),dt)
		a.face(a.pos()+flight.way,dt*2.0)
	return true
