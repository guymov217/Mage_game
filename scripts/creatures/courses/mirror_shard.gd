extends "res://scripts/creatures/courses/course.gd"
## The pair of mirrors pass one light between them. They fly to opposite sides of him, whirl, and the ray that joins them
## goes round like the hand of a clock, knee high: he jumps it, or walks round with it. Their light spent, they hang there:
## frost and a stone, as he learnt. Each mirror has two skins of glass: the first blow that would shatter it takes the outer
## facets off and it flies, cold to the core for a while yet, and the ray comes again, faster. The last mirror has no
## partner: it stands splinters of the fallen one round him and sends its light from one to the next; a splinter he breaks
## is a turn the light cannot take, and each light wears one down.
const SKIN := ["rear_spike","crown","lower","west"]
var ray := {}         # {phase, at, mid, arms, live, spin}
var _next := 0.0
var blocks := []      # the standing splinters
var broken := 0
var _round := 0.0
var sent_light := false   # (the last mirror stands behind its splinters until it has sent its light through them once)
var _iced := {}
var _lights := 0


func begin() -> void:
	_next = d.clock+num("first_s")
	for a: Creature in d.active:
		a.memory.skin = 0


func falls(a: Creature) -> bool:
	if a.visual.cell_count() == 0:
		return false
	broken += 1
	if int(a.memory.get("skin",0)) == 0:
		_shed(a)
		sent_light = false
		_lights = 0            # (cold and small, the last one hides behind its light once more)
		return true
	if d.active.size() > 1:
		turn(2)
		_next = d.clock+num("alone_s")
		_end_ray()
		_stand(a)
	else:
		_clear_blocks()
	return false


func _shed(a: Creature) -> void:
	var m := a.memory
	m.skin = 1
	m.cracked = false
	m.facet_frost_until = a.age+num("skin_frost_s") if a.age < float(m.get("facet_frost_until",-1.0)) else -1.0   # (the cold goes in under the skin)
	m.erase("stored")
	m.reflection = null
	a.telegraph = 0.0
	a.moves.interrupt("shed")
	for facet: String in SKIN:
		if a.active_part(facet) and a.part_target(facet) != Vector3.INF:
			a.sever_piece(facet)
	d.cue(a,"weakness")
	d.flash(a.pos(),Color("eaf6ff"),0.8)
	var out := flat(a.pos()-d.player()).normalized()
	a.kick((out*num("fly_mps")+U*1.2)*a.total_mass())
	_next = minf(_next,d.clock+num("again_s")) if ray.is_empty() else _next
	if part == 0:
		turn(1)


func tick(dt: float) -> void:
	for a in _iced:
		if is_instance_valid(a) and a.alive:
			a.memory.facet_frost_until = maxf(float(a.memory.get("facet_frost_until",-1.0)),a.age+num("frost_s"))
	_iced.clear()
	if ray.is_empty():
		if d.clock >= _next and not Ground.fallen(d) and not d.active.is_empty():
			if d.active.size() > 1:
				_open_ray()
			elif part == 2:
				_relay()
		return
	var t: float = d.clock-float(ray.at)
	if ray.phase == "relay":
		if t >= float(ray.live):
			_lights += 1
			sent_light = _lights >= int(num("lights"))
			_end_ray()
			# The light has worn the last stone it turned at: that one goes.
			var left := standing()
			if not left.is_empty():
				left[-1].burst_now(left[-1].global_position+U,Vector3.UP,40.0)
		return
	ray.dir = (ray.arms[0] as Dictionary).dir
	ray.turned = float(ray.turned)+dt*float(ray.whirl)
	if ray.arms[0].phase == "gone" or ray.arms[0].phase == "over":
		_end_ray()


## Both mirrors to the ends of one line through him; the line shows on the floor before it burns.
func _open_ray() -> void:
	var pair: Array = d.active
	var mid := him().limit_length(num("mid_m"))
	var dir := flat(pair[0].pos()-mid)
	dir = dir.normalized() if dir.length() > 0.3 else Vector3.RIGHT
	var fast := num("spin")*(1.0+num("spin_more")*broken)
	var way := 1.0 if rng.randf() < 0.5 else -1.0
	var arms := []
	for k: float in [1.0,-1.0]:
		arms.append(Ground.of(pair[0]).open(row.ray,{"at":mid,"dir":dir*k,"spin":fast*way,"r1":num("post_m")}))
	ray = {"phase":"ray","at":d.clock,"mid":mid,"dir":dir,"arms":arms,"pair":pair.duplicate(),"turned":0.0,"whirl":TAU*num("whirl_rps"),"slowed":false}
	for a: Creature in pair:
		a.moves.interrupt("ray")
		a.telegraph = 0.0
		d.cue(a,"glint")
	if part == 0:
		turn(1)


func _end_ray() -> void:
	if ray.is_empty():
		return
	var more: bool = part == 2 and not sent_light
	for a in d.active:
		if is_instance_valid(a) and a.alive and not more:
			a.brain.unshape()
			a.brain.step_t = -1.0
			Life.of(a).now("spent",num("spent_s"))
			a.memory.spent_until = a.age+num("spent_s")
			var off := flat(a.pos())-him()
			_round = atan2(-off.x,-off.z)
			Ground.of(a).end("mirror_ray")
	ray = {}
	_next = d.clock+(num("between_s") if more else num("spent_s"))


func whirling() -> bool:
	return not ray.is_empty()


func guards(a: Creature) -> bool:
	if part == 2 and not sent_light:
		return d.active.has(a)
	return whirling() and ray.phase == "ray" and d.active.has(a)


## It whirls: a spell rings off its edges. Frost clogs the whirl, and the ray slows down.
func took(a: Creature, school: String, payload: String, _form: String, at: Vector3) -> bool:
	if not whirling() and (part < 2 or sent_light):
		if "ice" in [school,payload]:
			_iced[a] = true
		return false
	d.flash(at,Color("d8ecff"),0.3)
	if "ice" in [school,payload]:
		# The frost sits in the edges until the light is spent: then a stone finds it brittle.
		var left := num("spent_s")+num("frost_left_s")
		for h: Dictionary in ray.get("arms",[]):
			left = maxf(left,num("spent_s")+(float(h.tell)+float(row.ray.active) if h.phase == "tell" else float(h.active))-float(h.age)*(1.0 if h.phase == "tell" else 0.0))
		a.memory.facet_frost_until = maxf(float(a.memory.get("facet_frost_until",-1.0)),a.age+left)
	if ray.get("phase","") == "ray" and "ice" in [school,payload] and not ray.slowed:
		ray.slowed = true
		ray.whirl = float(ray.whirl)*0.4
		for h: Dictionary in ray.arms:
			h.spin = float(h.spin)*num("frost_k")
			h.active = minf(float(h.active),float(h.age)+num("frost_left_s")) if h.phase == "live" else num("frost_left_s")
		d.flash(a.pos(),Color("a5e1ff"),0.5)
	elif ray.get("phase","") == "relay" and sent_light and "ice" not in [school,payload]:
		return false   # (the last mirror only sends: a stone finds it as ever)
	return true


func drives(a: Creature, dt: float) -> bool:
	if ray.is_empty():
		if a.age < float(a.memory.get("spent_until",-1.0)) and not a.moves.busy():
			# Its light is spent: it sinks and sways in place, its face to him, and gathers.
			a.brain._face(dt)
			a.seek(Vector3(a.pos().x,a.home.y-num("sag_m")+0.08*sin(a.age*5.0),a.pos().z),1.6,dt)
			a.brain.shape(Vector3.ONE,Vector3(0.10*sin(a.age*3.1),0.0,0.16*sin(a.age*4.3)))
			return true
		if part == 2 and not a.moves.busy() and (a.rx == null or not a.rx.busy()):
			# Alone, it does not stay: it circles behind its splinters, edge on, looking for the next angle.
			_round += dt*num("round_rps")*TAU
			var way := him()+Vector3.FORWARD.rotated(U,_round)*num("round_m")
			way = way.limit_length(num("round_edge_m"))
			a.brain._face(dt)
			a.seek(Vector3(way.x,a.home.y+0.18*sin(a.age*2.3),way.z),num("round_mps"),dt)
			a.brain.shape(Vector3.ONE,Vector3(0.0,0.6*sin(a.age*2.0),0.22))
			return true
		return false
	if ray.phase == "relay":
		a.brain._face(dt)
		var goal := keep((ray.post as Vector3))
		a.seek(Vector3(goal.x,a.home.y+0.2,goal.z),4.0,dt)
		a.brain.shape(Vector3.ONE*(1.0+0.06*sin(d.clock*20.0)),Vector3(0.0,0.35*sin(d.clock*9.0),0.0))
		return true
	var i: int = ray.pair.find(a)
	var post: Vector3 = (ray.mid as Vector3)+(ray.dir as Vector3)*num("post_m")*(1.0 if i == 0 else -1.0)
	a.seek(Vector3(post.x,num("ray_high_m"),post.z),num("post_mps"),dt)
	a.brain.shape(Vector3.ONE,Vector3(0.0,ray.turned,0.35))
	return true


# ----------------------------------------------------------------------------------------------------- the last mirror

## What fell off the first one stands in the floor round him.
func _stand(a: Creature) -> void:
	var mid := him().limit_length(num("mid_m"))
	var n := int(num("blocks"))
	var from := rng.randf()*TAU
	for i in n:
		var out := Vector3.FORWARD.rotated(U,from+TAU*i/n)
		var at := mid+out*num("block_m")
		var size: Array = row.block_size
		var block := Breakable.make(d,"sp_wall_ice","ice",at,atan2(out.x,out.z),_box(Vector3(size[0],size[1],size[2])),U*float(size[1])*0.5,[],{},not d.yard.headless)
		blocks.append(block)
		d.flash(at+U*0.8,Color("eaf6ff"),0.5)
	sound("spell.ice.cast",a.pos())


func _box(size: Vector3) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return box


func standing() -> Array:
	return blocks.filter(func(b) -> bool: return is_instance_valid(b) and not b.broken)


## The light goes from the mirror to a splinter, to the next, and from the last one at him. All of it shows, leg by leg.
func _relay() -> void:
	var a: Creature = d.active[0]
	var left := standing()
	var at := flat(a.pos())
	var ground := Ground.of(a)
	var legs := []
	left.sort_custom(func(x: Node3D, y: Node3D) -> bool: return flat(x.global_position).distance_to(at) < flat(y.global_position).distance_to(at))
	var wait := 0.0
	for b: Node3D in left:
		var to := flat(b.global_position)
		legs.append(ground.open(row.leg,{"at":at,"dir":at.direction_to(to),"r1":at.distance_to(to),"wait":wait}))
		wait += num("leg_s")
		at = to
	var last := at
	if sent_light:
		sent_light = false
		_lights = 0
	legs.append(ground.open(row.leg,{"at":last,"dir":last.direction_to(him()),"r1":num("leg_far_m"),"wait":wait,"cue":"glint",
		"track":func(h: Dictionary) -> void:
			var way := him()-last
			if way.length() > 0.3:
				h.dir = way.normalized()}))
	ray = {"phase":"relay","at":d.clock,"live":float((legs[-1] as Dictionary).tell)+float(row.leg.active),"post":flat(a.pos()),"legs":legs}
	a.moves.interrupt("ray")
	a.telegraph = 0.0


func _clear_blocks() -> void:
	for b in standing():
		b.burst_now(b.global_position+U,Vector3.UP,60.0)
