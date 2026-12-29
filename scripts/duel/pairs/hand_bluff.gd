extends "res://scripts/duel/pairs/seedstone.gd"
## Only cargo enters the flight map. Never change or acquire a sample
## for a fake throw. Sweeps own the only hit and release the same piece.
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
const Loose := preload("res://scripts/duel/pairs/loose_measure.gd")
const Hand := preload("res://scripts/duel/pairs/weight_hand.gd")
const Echo := preload("res://scripts/duel/pairs/cast_echo.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
var samples := []
var ghosts := []
var grips := {}
var marks := []
var images := []
var held_item := {}
var hidden_skin := false
var volley := false
var quiet := false
var stand := Vector3.INF
var stop_at := 0.0
var barrier: StaticBody3D
var load_id := 0
var done := false


func start() -> void:
	# Keep the visual tether until release. Seedstone still spends one contact.
	sustain_lash = true
	volley = spec.subject=="illusion"
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	var reach := Tuning.f("combo.illusion_tk.reach_m") if volley else Tuning.f("telekinesis.reach")
	for child: Node in get_tree().get_nodes_in_group(&"ammo"):
		if not Cargo.available(self,child) or not Loose.available(self,child) or not court.is_ancestor_of(child):
			continue
		var b := child as Breakable.Piece
		if b.linear_velocity.length()>1.49 or b.has_meta(&"ord_scavenged") or b.has_meta(&"ord_woken_prop"):
			continue
		var delta := b.global_position-ev.tip
		if delta.length()>reach or not Cargo.clear(self,ev.tip,b.global_position,b):
			continue
		var axis := delta.dot(ev.aim_dir)
		var gap := delta.slide(ev.aim_dir).length()
		var valid := delta.length()<=Tuning.f("telekinesis.reach") and axis>=-0.61 and gap<=float(cfg.track_m)
		samples.append({"b":b,"id":b.get_instance_id(),"kg":b.mass,"at":b.global_position,"valid":valid,"rank":delta.length()+gap*2.31})
	samples.sort_custom(func(a,b):return a.rank<b.rank)
	super()


func release_look() -> Dictionary:
	return Hand.look()


func eligible(f: Fighter) -> bool:
	return super(f) and not (f is Creature and int(f.memory.get("summoner",-1))==source.slot)


func _acquire() -> Dictionary:
	for row_: Dictionary in samples:
		if not row_.valid or not is_instance_valid(row_.b) or not Cargo.available(self,row_.b) or not Loose.available(self,row_.b):
			continue
		var b: Breakable.Piece = row_.b
		var item := Cargo.adopt(self,b)
		if item.is_empty():
			continue
		if not Cargo.move(self,item,ev.tip):
			Cargo.drop(self,item,item.v)
			continue
		item.visible = b.visible
		item.uid = row_.id
		item.heavy = b.mass>=float(cfg.arm_kg)
		item.disguise = null
		item.origin = row_.at
		b.hide()
		load_id = int(row_.id)
		for other: Dictionary in samples:
			if other.id!=row_.id and (float(other.kg)>=float(cfg.arm_kg))!=item.heavy:
				item.disguise = other.id
				break
		note("gripped",load_id)
		note("mass",b.mass)
		if not volley and item.disguise!=null:
			note("borrowed",item.disguise)
		return item
	return {}


func _drop(item: Dictionary) -> void:
	if item.is_empty() or not Cargo.live(self,item):
		return
	item.body.visible = bool(item.visible)
	Cargo.drop(self,item,Vector3.DOWN*0.38)
	note("released",item.uid)


func _heft(item: Dictionary) -> float:
	if item.is_empty():
		return 0.0
	return clampf(0.38+sqrt(float(item.mass))*0.29,0.4,1.0)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,item: Dictionary,k: float) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f,way,at,"telekinesis"):
		return false
	var weight := _heft(item)
	var impulse := maxf(Tuning.f("combo.min_body_impact"),budget*weight*k*float(cfg.hit_k))
	impulse = minf(impulse,left_for(f))
	var h := blow(f,p,at,way,impulse,"telekinesis")
	if h==null:
		return false
	if not item.is_empty():
		h.mass_kg = float(item.mass)
		h.velocity = way*impulse/h.mass_kg
	else:
		note("empty_hand",impulse)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bite_m)*sqrt(k)*(0.62+0.38*weight))
	var flat := way.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var speed := float(cfg.push_mps)*(0.58+0.42*weight)*clampf(spec.power,0.81,1.1)
	pay_off(f,flat,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),Hand.print_of(),"telekinesis")
	note("pressure",f.get_instance_id())
	note("hand",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	cue("hand_close",at)
	marks.append({"at":at,"d":way,"end":age+float(cfg.mark_s)})
	return true


func _ghosts(item: Dictionary,from: Vector3,goal: Vector3,life: float) -> void:
	if hidden_skin or not volley or not ghosts.is_empty():
		return
	var pool := samples.filter(func(q):return int(q.id)!=int(item.get("uid",0)))
	for i in 3:
		var side := flat_aim().cross(UP).rotated(UP,i*TAU/3.0)
		var at := from+side*float(cfg.split_m)
		var heavy := i%2==0
		if i<pool.size():
			at = pool[i].at
			heavy = float(pool[i].kg)>=float(cfg.arm_kg)
		ghosts.append({"a":at,"b":goal+side*0.42,"heavy":heavy,"end":age+life,"born":age})
	note("silent",3)


func _launch(at: Vector3,d: Vector3,item: Dictionary,k: float) -> void:
	var impulse := maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.hit_k)*_heft(item)*k)
	var p := throw_body("telekinesis",impulse,_stop,_flight.bind(item),at,d,float(cfg.speed_mps))
	if p==null:
		_drop(item)
		return
	p.hits = p.bounces+1
	p.can_sever = false
	p.kind = "blunt"
	p.g = 0.0
	p.g_after = 0.0
	if not item.is_empty():
		p.mass_kg = float(item.mass)
		var sound := "stone_whistle" if item.heavy else "blade_air"
		cue(sound,at)
		note("flight_cue",sound)
	p.radius = clampf(0.071+0.098*_heft(item),0.071,0.169)
	p.clash_r = p.radius+0.024
	p.half = Vector3.ZERO
	grips[p.id] = {"item":item,"k":k,"p":p,"start":at}
	cue("hand_out",at)
	var window := clampf(at.distance_to(ev.lock_point)/float(cfg.speed_mps),0.22,float(cfg.flight_s))
	_ghosts(item,at,at+d*window*float(cfg.speed_mps),window)


func _stop(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not grips.has(p.id) or not hit.get("first",false):
		return
	var q: Dictionary = grips[p.id]
	grips.erase(p.id)
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
	elif not hit.get("curtain",false) and p.caster==source and q.start.distance_to(hit.at)<=float(cfg.reach_flight_m) and is_instance_valid(hit.get("fighter")):
		_impact(hit.fighter,hit.part,hit.at,hit.dir,q.item,float(q.k))
	_drop(q.item)


func bolt() -> void:
	_launch(ev.tip,ev.aim_dir,_acquire(),1.0)


func _send(fan: bool) -> void:
	var at := source.torso.global_position
	var rows := near(at,float(cfg.burst_m if fan else cfg.ring_m))
	rows.sort_custom(func(a,b):return a[1]<b[1])
	var aims := []
	for row_: Array in rows:
		if not eligible(row_[0]):
			continue
		var part: VoxelPart = row_[2]
		var d := ev.tip.direction_to(part.global_position)
		if fan and flat_aim().dot(d.slide(UP).normalized())<cos(deg_to_rad(float(cfg.burst_deg))):
			continue
		aims.append(d)
	for i: int in (1 if volley else 3):
		var item := _acquire()
		if i>0 and item.is_empty():
			break
		var d: Vector3 = aims[i] if i<aims.size() else flat_aim().rotated(UP,(0.31 if fan else TAU/3.0)*(-1 if i==2 else i))
		_launch(ev.tip,d,item,0.87 if i==0 else 0.61)


func burst() -> void:
	_send(true)


func nova() -> void:
	_send(false)


func beam() -> void:
	held_item = _acquire()
	_ghosts(held_item,ev.tip,ev.lock_point,float(cfg.stream_s))
	super()


func _prepare(at: Vector3) -> void:
	if not at.is_finite() or not sees(ev.tip,at+UP*0.41):
		return
	stand = at
	held_item = _acquire()
	stop_at = age+spec.duration_s
	_ghosts(held_item,at,at+UP*0.78,spec.duration_s)
	if held_item.is_empty():
		return
	var point := at+UP*0.81
	if not Cargo.move(self,held_item,point):
		_drop(held_item)
		held_item = {}
		return
	if spec.form not in ["wall","raise"]:
		return
	var box := BoxShape3D.new()
	box.size = Vector3(0.61,0.57,0.36)
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = box
	check.transform = Transform3D(Basis.IDENTITY,point)
	check.collision_mask = MASK|VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():
		return
	barrier = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = box
	barrier.add_child(shape)
	barrier.collision_layer = VoxelPart.LAYER_WORLD
	barrier.collision_mask = 0
	court.add_child(barrier)
	barrier.global_position = point


func wall() -> void:
	_prepare(spot_ahead())


func raise() -> void:
	_prepare(feet_point()+flat_aim()*0.48+UP*1.51 if volley else spot_ahead())


func rune() -> void:
	super()
	if not trap.is_empty():
		_prepare(trap.at)


func imbue() -> void:
	held_item = _acquire()
	super()


func _release_block() -> void:
	if is_instance_valid(barrier):
		barrier.collision_layer = 0
		barrier.queue_free()
	barrier = null


func meet(hit: Dictionary,dir: Vector3,k: float) -> void:
	if done or not is_instance_valid(hit.get("fighter")) or not eligible(hit.fighter):
		return
	done = true
	_release_block()
	if not held_item.is_empty():
		var dst: Vector3 = hit.at-dir*0.44
		if not Cargo.move(self,held_item,dst):
			_drop(held_item)
			held_item = {}
	_impact(hit.fighter,hit.part,hit.at,dir,held_item,k)
	if spec.form!="beam":
		_drop(held_item)
		held_item = {}
	stand = Vector3.INF


func _watch_floor() -> void:
	if not stand.is_finite() or done:
		return
	if age>=stop_at or spec.form=="rune" and trap.is_empty():
		retire()
		return
	if age<float(cfg.windup_s):
		return
	var stepper := sprung(true) if spec.form=="rune" else null
	var from := stand+UP*0.81
	var except: Array[RID] = []
	if is_instance_valid(barrier):
		except.append(barrier.get_rid())
	for f: Fighter in others():
		if not eligible(f) or spec.form=="rune" and stepper!=f:
			continue
		var range_m := float(cfg.raise_m if spec.form=="raise" else cfg.gate_m)
		var axis := flat_aim().cross(UP)
		var next := from
		if spec.form=="wall":
			next += axis*clampf(axis.dot(f.torso.global_position-stand),-float(cfg.wall_half_m),float(cfg.wall_half_m))
		if spec.form=="raise" and volley:
			range_m = float(cfg.reach_flight_m)
		var p := brushes(f,next,range_m)
		if p==null:
			continue
		var b := p.to_global(p.to_local(from).clamp(-p.half_ext,p.half_ext))
		var path := PhysicsRayQueryParameters3D.create(from,b,MASK,except)
		if not get_world_3d().direct_space_state.intersect_ray(path).is_empty():
			continue
		var heading := from.direction_to(b)
		if heading.is_zero_approx():
			heading = flat_aim()
		_release_block()
		trap.clear()
		if spec.form=="raise" and volley:
			done = true
			_launch(from,heading,held_item,0.91)
			stand = Vector3.INF
			held_item = {}
		else:
			meet({"fighter":f,"part":p,"at":b},heading,0.89)
		return


func _clear_images() -> void:
	hidden_skin = true
	ghosts.clear()
	for image: Node3D in images:
		if is_instance_valid(image):
			image.hide()
			image.queue_free()
	images.clear()
	if not retired and not is_queued_for_deletion():
		note("revealed")


func _ghost_at(q: Dictionary) -> Vector3:
	var u := clampf((age-float(q.born))/maxf(0.01,float(q.end)-float(q.born)),0.0,1.0)
	if stand.is_finite():
		return q.a.lerp(q.b,0.56+0.16*sin((0.0 if quiet else age)*4.7))
	return q.a.lerp(q.b,u)+UP*0.46*sin(PI*u)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if hidden_skin:
		return
	var views := []
	if stand.is_finite():
		views.append(stand+UP*0.81)
	if coat>0.0 or held>=0.0:
		views.append(source.torso.global_position)
	if not lash.is_empty():
		views.append(lash.to)
	for q: Dictionary in ghosts:
		views.append(_ghost_at(q))
	for q: Dictionary in grips.values():
		views.append(q.p.pos)
	for image: Node3D in images:
		if is_instance_valid(image):
			views.append(image.global_position)
	for pt: Vector3 in views:
		var cut := Geometry3D.get_closest_point_to_segment(pt,a,b)
		if skin==source or cut.distance_to(pt)<width+0.68 and sees(cut,pt):
			_clear_images()
			break


func arcane(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in grips.values():
		if at.distance_to(q.p.pos)>r+q.p.radius or not sees(at,q.p.pos):
			continue
		q.p.state = SolidPieces.GONE
		grips.erase(q.p.id)
		_drop(q.item)
		note("disarmed")
	if stand.is_finite() and at.distance_to(stand+UP*0.81)<r+0.52 or coat>0.0 and at.distance_to(source.torso.global_position)<r+0.61 or held>=0.0 and not lash.is_empty() and at.distance_to(Geometry3D.get_closest_point_to_segment(at,lash.from,lash.to))<r:
		note("disarmed")
		retire()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light" and not retired:
		lit_segment(at,at+UP*0.63,r,null)


func gust(_at: Vector3,_r: float) -> void: pass
func flame(_at: Vector3,_r: float) -> void: pass
func pictures() -> void: pass
func detail(_out: Array,_t: float) -> void: pass


func work(dt: float) -> void:
	if retired:
		return
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_reply = coat_grab(source.grabbed_by,source.torso.global_position)
		coat = 0.0
		note("shed")
	super(dt)
	if retired:
		return
	if not hidden_skin and Reveal.marked(source):
		_clear_images()
	for q: Dictionary in grips.values():
		var p: SolidPieces.Piece = q.p
		var gone := not p.in_flight() or p.caster!=source or p.pos.distance_to(q.start)>float(cfg.reach_flight_m)
		if gone:
			grips.erase(p.id)
			_drop(q.item)
			continue
		if not q.item.is_empty():
			var back := minf(p.pos.distance_to(q.start),0.43)
			if not Cargo.move(self,q.item,p.pos-p.vel.normalized()*back):
				_drop(q.item)
				q.item = {}
				p.state = SolidPieces.GONE
				grips.erase(p.id)
	if not held_item.is_empty() and held<0.0 and coat<=0.0 and not stand.is_finite() and _reply.is_empty():
		_drop(held_item)
		held_item = {}
	ghosts = ghosts.filter(func(q):return age<float(q.end))
	marks = marks.filter(func(q):return age<float(q.end))
	pictures()


func busy() -> bool:
	return super() or not ghosts.is_empty() or not grips.is_empty() or not marks.is_empty() or stand.is_finite() or not held_item.is_empty()


func hazard(at: Vector3) -> Vector3:
	if stand.is_finite() and near_flat(at,stand,float(cfg.gate_m)):
		return stand
	return super(at)


func retire() -> void:
	if retired:
		return
	super()
	_release_block()
	_clear_images()
	_drop(held_item)
	held_item = {}
	for q: Dictionary in grips.values():
		_drop(q.item)
	grips.clear()
	marks.clear()
	stand = Vector3.INF


func _exit_tree() -> void:
	retire()
	super()


func _chunk(out: Array,a: Vector3,d: Vector3,heavy: bool,sham: bool) -> void:
	var axis := d.slide(UP).normalized().cross(UP)
	if axis.is_zero_approx():
		axis = Vector3.RIGHT
	var way := axis.cross(UP)
	var scale_ := 0.123 if heavy else 0.072
	for i in range(-1,2):
		for j in range(-1,2):
			var point := a+(axis*i+way*j)*scale_
			if heavy:
				out.append(VoxelShape.cube(point,scale_*1.16,Color("756778"),0.0))
				out.append(VoxelShape.cube(point+UP*scale_,scale_*1.09,Hand.WICK if j==1 else Color("aea3a6"),0.076))
			else:
				out.append(VoxelShape.cube(point,scale_*1.1,Color("ffe2aa") if j==0 else Color("a6514a"),0.19))
	if sham:
		out.append(VoxelShape.cube(a+UP*scale_*(1.59 if heavy else 0.57),0.055,Hand.LILAC,0.71))


func _mask(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	return bool(item.heavy) if hidden_skin or volley else not bool(item.heavy)


func _flight(t: float,v: float,item: Dictionary) -> Array:
	var out := Hand.jet(0.0 if quiet else t,v)
	if not item.is_empty():
		_chunk(out,Vector3.ZERO,Vector3.FORWARD,_mask(item),not hidden_skin and not volley)
	return out


func paint(out: Array) -> void:
	if retired:
		return
	var t := 0.0 if quiet else age
	for q: Dictionary in marks:
		Hand.palm(out,q.at,q.d,0.44,0.92)
	if stand.is_finite():
		var a := stand+UP*0.81
		Hand.palm(out,a-UP*0.11,flat_aim(),0.51,0.77)
		if not held_item.is_empty():
			_chunk(out,a,flat_aim(),_mask(held_item),not hidden_skin and not volley)
		if spec.form=="rune":
			Hand.palm(out,stand+UP*0.07,flat_aim(),0.69,0.92,true)
	for q: Dictionary in ghosts:
		var a := _ghost_at(q)
		_chunk(out,a,flat_aim(),bool(q.heavy),true)
		Hand.palm(out,a-UP*0.16,flat_aim(),0.35,0.81)
	if held>=0.0 and not lash.is_empty():
		const TetherInk := preload("res://scripts/duel/pairs/wing_etch.gd")
		for j in 9:
			var at: Vector3 = lash.from.lerp(lash.to,j/9.0)
			var to: Vector3 = lash.from.lerp(lash.to,(j+1)/9.0)
			TetherInk.line(out,at,to,0.086,Color("d4bcff") if volley else Color("9adfff"),1.07)
		var u := fposmod(t/float(cfg.read_s),1.0)
		var spot: Vector3 = lash.from.lerp(lash.to,u)
		Hand.palm(out,spot,lash.dir,0.35,0.69)
		if not held_item.is_empty():
			var heavy := _mask(held_item)
			if not volley and not hidden_skin and int(t/float(cfg.read_s))%2==1:
				heavy = not heavy
			_chunk(out,spot,lash.dir,heavy,not hidden_skin)
	if coat>0.0:
		var pos := source.torso.global_position+Vector3.RIGHT.rotated(UP,t*2.91)*0.48
		Hand.palm(out,pos,flat_aim(),0.31,0.82)
	detail(out,t)
