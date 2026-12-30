extends "res://scripts/duel/pairs/red_shutter.gd"
## A single paid, wet cut primes real nearby furniture. The second
## contact is made by the furniture, spending the remaining budget.
const Walker := preload("res://scripts/duel/pairs/red_spring_body.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var pile := false
var walkers := []
var reservations := []
var used_stock := {}
var sweep_at := -1.0
var arm_tip: Weapon
var wrist := -1.0
var lash := {}


func eligible(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _candidate(b: Breakable) -> Dictionary:
	if not is_instance_valid(b) or not court.is_ancestor_of(b) or not Stock._accept(b,false):
		return {}
	var box := Growth.box_of(b)
	var litres := b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0
	var kg := litres*float(Breakable.KINDS[b.kind].density)
	var k := clampf(sqrt(kg/float(Tuning.value("combo.animation").weight_kg)),0.54,1.0)
	return {"body":b,"at":box.get_center(),"model":b.model,"kg":kg,"kind":b.kind,"k":k}


func _queue_item(at: Vector3,direct: Breakable=null,local := false) -> void:
	if retired or not home.live() or not is_instance_valid(source) or not source.alive or spec.form=="imbue":
		return
	var cap := Tuning.i("duel.max_summons") if spec.form in ["burst","wall","beam","raise"] else 1
	if reservations.size()+used_stock.size()>=cap:
		return
	var item := _candidate(direct) if is_instance_valid(direct) else Stock.nearest(court,at,false)
	if item.is_empty() or not is_instance_valid(item.body):
		note("no_prop")
		return
	if local and at.distance_to(item.at)>float(cfg.reach_m):
		return
	var id: int = item.body.get_instance_id()
	if used_stock.has(id) or reservations.any(func(q):return q.ref==id):
		return
	reservations.append({"item":item,"from":at,"ref":id})


func _wake_item(q: Dictionary) -> void:
	if not Slots.enough(self):
		note("full")
		return
	var item: Dictionary = q.item
	if not is_instance_valid(item.body) or item.body.is_queued_for_deletion() or not court.is_ancestor_of(item.body):
		note("lost")
		return
	var b: Node3D = item.body
	if b is Breakable.Piece and b.linear_velocity.length()>=1.0:
		return
	if b is Breakable and not Stock._accept(b,false):
		return
	var a := Growth.box_of(b).get_center() if b is Breakable else b.global_position
	if a.distance_to(q.from)>float(Tuning.value("combo.animation").prop_reach):
		return
	var ignore: Array[RID] = [item.body.get_rid()]
	var ray := PhysicsRayQueryParameters3D.create(q.from,a,Stock.MASK,ignore)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return
	var tool := Walker.new()
	var spot := tool.fit(self,a,ignore)
	if not spot.is_finite() or not Stock.take(item):
		tool.free()
		note("lost")
		return
	used_stock[q.ref] = true
	var dir := (source.torso.global_position-spot).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	tool.assemble(self,item,spot,-dir,0)
	tool.hp *= Tuning.f("combo.payload_share")
	tool.dries = age+Tuning.f("combo.blood_animation.wet_s")
	walkers.append(tool)
	note("wet_body",tool.origin_id)
	note("start_hp",tool.hp)
	cue("rain_blown",spot)


func _land(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster!=source or p.has_meta(&"catcher_hold"):
		return
	super(p,hit)
	if retired or not hit.get("first",false) or hit.get("curtain",false) or p.ward_hit or hit.get("ward",false) or is_instance_valid(hit.get("fighter")):
		return
	var b := SolidPieces.breakable_of(hit.get("collider"))
	_queue_item(hit.at,b,true)


func receive(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	if not is_instance_valid(f) or not eligible(f):
		return
	if spec.form=="imbue" and (not is_instance_valid(arm_tip) or not source.weapons.values().has(arm_tip) or age>=wrist):
		return
	super(f,p,at,d)
	if spec.form=="imbue" and told.get("returned",-1)==f.get_instance_id():
		var axis := arm_tip.global_basis.y.cross(arm_tip.global_position.direction_to(at))
		if not arm_tip.freeze and not axis.is_zero_approx():
			arm_tip.apply_torque_impulse(axis.normalized()*arm_tip.mass*0.01)
		lash = {"end":age+0.24,"at":at}


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	if spec.form=="imbue":
		if is_instance_valid(arm_tip):
			note("staff",arm_tip.get_instance_id())
		return
	_queue_item(at)


func imbue() -> void:
	super()
	arm_tip = preload("res://scripts/duel/pairs/emerald_socket.gd").wand(source)
	if is_instance_valid(arm_tip):
		wrist = age+minf(coat,Tuning.f("combo.blood_animation.wet_s"))


func nova() -> void:
	super()
	_queue_item(source.torso.global_position)


func spray(dt: float) -> void:
	super(dt)
	if jet.is_empty() or age<sweep_at:
		return
	sweep_at = age+float(cfg.step_s)
	for body: Walker in walkers:
		if not is_instance_valid(body) or body.dead:
			continue
		var a := body.global_position
		if a.distance_to(Geometry3D.get_closest_point_to_segment(a,jet.from,jet.to))<=0.48 and body._clear(jet.from):
			body.wet_again()
	var b := SolidPieces.breakable_of(jet.hit.get("collider"))
	if is_instance_valid(b):
		_queue_item(jet.to,b,true)


func smash(body: Walker,f: Fighter,p: VoxelPart) -> bool:
	if retired or not eligible(f) or body.pilot!=source or body.dead or age>=body.dries or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var j := minf(left_for(f),budget*float(cfg.fight_k)*body.weight)
	var h := blow(f,p,p.global_position,body.axis,j,"animation","blunt")
	if h==null:
		return false
	h.wet = float(cfg.soak)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"origin_piece",body.origin_id)
	eats(h,float(cfg.pit_m)*0.69)
	note("ram",body.origin_id)
	note("soaked",f.get_instance_id())
	cue("rock_knock",p.global_position)
	return true


func try_pin(_body: Walker,_f: Fighter) -> bool:
	# The tool need not retire on a single hit. It never grabs.
	return true


func _stock_in_zone() -> void:
	if age<sweep_at or reservations.size()>0 or not Slots.enough(self):
		return
	sweep_at = age+float(cfg.step_s)
	if not trap.is_empty() and age>=float(trap.arm):
		_queue_item(trap.at+UP*0.29,null,true)
		if not reservations.is_empty():
			trap.clear()
	for q: Dictionary in line:
		if age>=float(cfg.arm_s):
			_queue_item(q.at+UP*0.43,null,true)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	if spec.form in ["rune","wall","raise"]:
		_stock_in_zone()
	for q: Dictionary in reservations.duplicate():
		reservations.erase(q)
		_wake_item(q)
	for body: Variant in walkers.duplicate():
		if not is_instance_valid(body) or body.dead:
			walkers.erase(body)
		else:
			body.step(dt)


func _weather(school: String,at: Vector3,r: float) -> void:
	for body: Walker in walkers:
		if not is_instance_valid(body) or body.dead or body.global_position.distance_to(at)>r+0.42 or (not body.global_position.is_equal_approx(at) and not body._clear(at)):
			continue
		if school=="water":
			body.wet_again()
		else:
			body.dry("unbound" if school=="necromancy" else "dried")
	if is_instance_valid(arm_tip) and arm_tip.global_position.distance_to(at)<r+0.5:
		if school=="water" and age<wrist:
			wrist = age+Tuning.f("combo.blood_animation.wet_s")
		elif school!="water":
			wrist = -1.0
			coat = 0.0
			note("dried",arm_tip.get_instance_id())


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if not retired and school in ["air","fire","water","necromancy"]:
		_weather(school,at,r)
	elif school=="life":
		super(school,at,r,energy,from)


func gust(at: Vector3,r: float) -> void:
	_weather("air",at,r)


func flame(at: Vector3,r: float) -> void:
	_weather("fire",at,r)


func water(at: Vector3,r: float) -> void:
	_weather("water",at,r)


func busy() -> bool:
	return super() or (not lash.is_empty() and age<float(lash.end)) or not walkers.is_empty() or not reservations.is_empty()


func retire() -> void:
	for body: Variant in walkers:
		if is_instance_valid(body) and not body.dead:
			body.retire()
	walkers.clear()
	reservations.clear()
	arm_tip = null
	super()


func paint(out: Array) -> void:
	super(out)
	if held>=0.0 and not jet.is_empty():
		var ray_head: Vector3 = jet.from
		var ray_tail: Vector3 = jet.to
		var steps := clampi(ceili(ray_head.distance_to(ray_tail)/0.116),1,264)
		var phase := 0.0 if calm else age*8.00
		for bead: int in steps:
			var along := (bead+0.5)/steps
			var lit := fposmod(along*4.0-phase,1.0)<0.21
			var point := ray_head.lerp(ray_tail,along)
			out.append(VoxelShape.cube(point,0.142+(0.019 if lit else 0.0),Color("ffc97f") if lit else INK[3],1.27 if lit else 0.89))
	if spec.form=="wall":
		# A live spring is wound tighter at its foot. Extinguished posts vanish with line.
		var coil_axis := flat_aim().cross(UP)
		var coil_time := 0.0 if calm else age
		for stud: Dictionary in line:
			var rise := clampf(age/float(cfg.arm_s),0.14,1.0)
			var last: Vector3 = stud.at+UP*0.06
			for turn: int in 16:
				var lift := (turn+1)/16.0
				var radius := minf(0.37,float(stud.r))*(0.66+lift*0.34)
				var circle := coil_axis.rotated(UP,lift*TAU*2.0+coil_time*2.3)
				var coil: Vector3 = stud.at+circle*radius+UP*(0.06+rise*lift*(1.91+0.14*sin(5.2*coil_time)))
				Ink.line(out,last,coil,0.094,INK[3] if turn%4==0 else INK[2],0.85)
				last = coil
			out.append(VoxelShape.cube(last,0.183,INK[3],1.24))
	for body: Walker in walkers:
		if is_instance_valid(body) and not body.dead:
			body.paint(out,0.0 if calm else age)
	if is_instance_valid(arm_tip) and not lash.is_empty() and age<float(lash.end):
		var wrist_at := arm_tip.global_position
		var mid := wrist_at.lerp(lash.at,0.5)+UP*(float(lash.end)-age)
		Ink.line(out,wrist_at,mid,0.131,INK[1],0.88)
		Ink.line(out,mid,lash.at,0.087,INK[2],1.11)
	if is_instance_valid(arm_tip) and age<wrist and coat>0.0:
		var a := arm_tip.global_position
		var d := arm_tip.global_basis.y.normalized()
		for i in 8:
			var u := i*0.05
			Ink.line(out,a+d*u,a+d*(u+0.06),0.072,INK[2] if i%2 else INK[1],0.87)
