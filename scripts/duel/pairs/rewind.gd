extends "res://scripts/duel/pairs/grave_minutes.gd"
## Time then Necromancy. Reverse the actual fall of one identified
## remain. The ghost shows the path before the payment. A different
## bone dropped in its place cannot pay for this one.
const Hour := preload("res://scripts/duel/pairs/hour_field.gd")
var slow := Hour.new()
var bubbles := []
var waiting := {}
var returning := {}
var sealed := false
var laid := false
var inspect_at := 0.0


func start() -> void:
	slow.bind(self)
	super()


# The wall has already slowed its entrant when the shin takes the blow.
# Split the local rate between the initial shove and the clock. Keep
# the hit budget, the field's time scale and the normal push cap.
func _mass_contact(f: Fighter,p: VoxelPart,face: Vector3,flat: Vector3,k: float,dv: float) -> void:
	if spec.form=="wall":
		dv = minf(Tuning.f("combo.max_push"),dv/sqrt(slow.speed(f)))
	super(f,p,face,flat,k,dv)


func _send(dir: Vector3,part: float) -> void:
	var p := throw_body("time",budget*part,_arrive,_glass,ev.tip,dir,float(cfg.speed_mps))
	if p==null:
		return
	p.kind = "blunt"
	p.hits = p.bounces+1
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.radius = float(cfg.radius_m)
	p.clash_r = p.radius+0.018
	note("launched",p.id)


func _glass(t: float,_speed: float) -> Array:
	var out := []
	_shell(out,Vector3.ZERO,0.253,0.0 if quiet else t*4.1,9)
	Anatomy.bone(out,UP*0.24,-UP*0.24,0.104,JADE)
	return out


func _zone(a: Vector3,b: Vector3,r: float,enemy: Fighter=null) -> void:
	if retired or sealed or bubbles.size()>=int(cfg.wall_n) or not a.is_finite() or not b.is_finite():
		return
	for q: Dictionary in bubbles:
		if a.distance_to(q.a)<0.56 and b.distance_to(q.b)<0.56:
			return
	bubbles.append({"a":a,"b":b,"r":r,"until":age+float(cfg.window_s),"enemy":enemy})
	cue("bubble_in",a)
	note("hour",a)


func setup_site(q: Dictionary) -> void:
	if spec.form=="imbue":
		return
	var a: Vector3 = q.at+UP*0.67
	var b := a
	if spec.form in ["raise","wall"]:
		b = q.at+UP*1.51
	_zone(a,b,float(q.r))


func _beam_pocket() -> void:
	if laid or jet.is_empty() or not blocked.is_empty():
		return
	laid = true
	_zone(jet.from,jet.to,float(cfg.line_m))


func on_surface(hit: Dictionary,_k: float) -> void:
	if spec.form=="beam":
		_beam_pocket()
		return
	var a: Vector3 = hit.at+hit.normal*0.082
	_zone(a,a,float(cfg.bone_m))


func rider(f: Fighter,_p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	if spec.form=="beam":
		_beam_pocket()
	elif spec.form=="imbue":
		_zone(source.torso.global_position,face,float(cfg.coat_m),f)
	elif spec.form in ["bolt","burst"]:
		_zone(face,face,float(cfg.bone_m),f)


func _own_part(q: Dictionary) -> Dictionary:
	if not is_instance_valid(q.enemy):
		return {}
	var best := {}
	var reach := float(q.r)
	for limb: VoxelPart in source.parts:
		if not is_instance_valid(limb) or not limb.severed or not Fingers.has_bone(limb) or not court.is_ancestor_of(limb):
			continue
		var stock := {"part":limb,"piece":null}
		var a := Fingers.position(stock)
		if not a.is_finite() or Fingers.buried(self,a) or a.distance_to(q.a)>reach or not sees(a,q.a):
			continue
		reach = a.distance_to(q.a)
		best = stock
		best.at = a
	return best


func _find(q: Dictionary) -> Dictionary:
	if spec.form=="imbue":
		return _own_part(q)
	var a: Vector3 = q.a
	var b: Vector3 = q.b
	var n := clampi(ceili(a.distance_to(b)/maxf(0.55,float(q.r)*0.72)),1,21)
	for i: int in n+1:
		var anchor := a.lerp(b,float(i)/n)
		var stock := Fingers.nearest(self,anchor,float(q.r),true)
		if not stock.is_empty():
			return stock
		if a==b:
			break
	return {}


func _mark(q: Dictionary) -> void:
	if sealed or not waiting.is_empty() or spent>0:
		return
	var stock := _find(q)
	if stock.is_empty():
		if not told.has("bare"):
			note("bare")
		return
	var item: Object = stock.piece if stock.piece!=null else stock.part
	var id := item.get_instance_id()
	var path := echoes.reversal(id,stock.at)
	# A changed wall or doorway clips old positions, never the reverse.
	for i in range(1,path.size()):
		if not sees(path[i-1]+UP*0.04,path[i]+UP*0.04):
			path.resize(i)
			break
	waiting = {"q":q,"stock":stock,"id":id,"from":age,"path":path,"due":age+float(cfg.reverse_s),
		"echo":stock.at,"index":0}
	q.until = maxf(float(q.until),float(waiting.due))
	note("identified",id)
	note("samples",path.size())


func _reverse() -> bool:
	# Physical destination and interrupt position use the same timeline as
	# the rising silhouette. The unspent ragdoll can still be towed away.
	var route: Array = waiting.path
	var u := clampf((age-float(waiting.from))/float(cfg.reverse_s),0.0,1.0)
	var pos := minf(u/0.79,1.0)*(route.size()-1)
	var i := floori(pos)
	var a: Vector3 = route[i]
	var point := a.lerp(route[mini(i+1,route.size()-1)],pos-i)+UP*1.08*smoothstep(0.79,1.0,u)
	if not sees(waiting.echo+UP*0.04,point+UP*0.04):
		return false
	waiting.echo = point
	waiting.index = i
	return true


func _valid_stock() -> bool:
	var stock: Dictionary = waiting.stock
	var at := Fingers.position(stock)
	if not at.is_finite() or Fingers.buried(self,at) or at.distance_to(stock.at)>float(cfg.slip_m):
		return false
	if stock.piece==null:
		if not is_instance_valid(stock.part) or not court.is_ancestor_of(stock.part) or not Fingers.has_bone(stock.part):
			return false
		if spec.form=="imbue" and (stock.part.fighter!=source or not stock.part.severed):
			return false
	elif stock.piece not in court.solid.pieces:
		return false
	var q: Dictionary = waiting.q
	var mid: Vector3 = q.a if q.a==q.b else Geometry3D.get_closest_point_to_segment(at,q.a,q.b)
	return at.distance_to(mid)<=float(q.r) and sees(at+UP*0.07,mid)


func _pop(reason: String) -> void:
	if not waiting.is_empty():
		cue("bubble_pop",waiting.q.a)
	waiting.clear()
	bubbles.clear()
	slow.clear()
	sealed = true
	note(reason)


func _throw_limb(q: Dictionary,stock: Dictionary) -> void:
	if not _live_foe(q.enemy) or not is_instance_valid(stock.part):
		return
	var p: VoxelPart = stock.part
	var target: Fighter = q.enemy
	var a := p.global_position
	var b := target.torso.global_position
	if a.distance_to(b)>float(cfg.arm_m) or not sees(a,b) or not Fingers.spend(stock):
		return
	# The severed body itself flies. Do not re-parent, heal or rejoin
	# it. A miss remains a spent ragdoll and cannot be borrowed again.
	p.freeze = false
	p.sleeping = false
	var dir := a.direction_to(b+UP*0.09)
	p.linear_velocity = dir*float(cfg.return_mps)
	returning = {"limb":p,"enemy":target,"last":a,"until":age+float(cfg.flight_s),"d":dir}
	spent += 1
	note("flung",p)


func _flight() -> void:
	if returning.is_empty():
		return
	var q := returning
	var p: VoxelPart = q.limb if is_instance_valid(q.limb) else null
	if p==null or p.missing or not p.severed or not p.is_inside_tree() or not _live_foe(q.enemy) or age>=float(q.until):
		returning = {}
		return
	var at := p.global_position
	if not sees(q.last,at):
		returning = {}
		return
	var target: Fighter = q.enemy
	var tip := Geometry3D.get_closest_point_to_segment(target.torso.global_position,q.last,at) if q.last!=at else at
	q.last = at
	var part := brushes(target,tip,p.half_ext.length()+0.082)
	if not is_instance_valid(part) or not sees(tip,part.global_position):
		return
	returning = {}
	if warded(target,q.d,tip,"necromancy"):
		return
	var h := blow(target,part,tip,q.d,budget*float(cfg.claw_k),"necromancy")
	if h!=null:
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.pit_m)*0.72)
		pay_off(target,q.d,float(cfg.swat_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Anatomy.print_of(),"necromancy")
		note("limb_hit",target.get_instance_id())


func _rise(q: Dictionary,stock: Dictionary) -> void:
	if spec.form=="imbue":
		_throw_limb(q,stock)
		return
	if spent>0 or not _space_for_bone():
		note("full")
		return
	var body := Guard.new()
	var way := flat_aim()
	var side := way.cross(UP)
	var origin: Vector3 = q.a if spec.form in ["nova","raise"] else waiting.echo
	var foot := Vector3.INF
	for offset: Vector3 in [Vector3.ZERO,side*0.95,-side*0.95,-way*0.96,way*0.96,side*1.38,-side*1.38]:
		if spec.form=="nova" and offset.is_zero_approx():
			continue
		var spot := ground(origin+offset+UP*0.18,5.0)
		if body.can_stand(self,spot) and not Fingers.buried(self,spot) and sees(stock.at+UP*0.08,spot+UP*0.78):
			foot = spot
			break
	if not foot.is_finite() or not Fingers.spend(stock):
		body.free()
		note("no_room")
		return
	var hp := Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share")
	if _live_foe(q.enemy):
		body.quarry = q.enemy
	body.wake(self,foot,way,stock.at,hp)
	guards.append(body)
	spent += 1
	if duel==null:
		home.room.d.projectiles.register_summon(body)
	note("rebuilt",waiting.id)
	note("risen",body.get_instance_id())
	cue("bubble_out",foot)


func _after_guard(dt: float) -> void:
	if retired:
		return
	_flight()
	var scan := age>=inspect_at
	if scan:
		inspect_at = age+float(cfg.read_s)
	slow.clear()
	for q: Dictionary in bubbles.duplicate():
		if age>=float(q.until) and (waiting.is_empty() or q!=waiting.q):
			bubbles.erase(q)
			continue
		if scan:
			_mark(q)
		slow.add(q.a,q.b,float(q.r),float(cfg.rate),float(q.until)-age)
	slow.step(dt)
	if waiting.is_empty():
		return
	if not _valid_stock() or not _reverse():
		_pop("stolen")
	elif age>=float(waiting.due):
		_rise(waiting.q,waiting.stock)
		_pop("ended")


func _beat_guard(body: Guard,dt: float) -> void:
	super(body,dt)
	if body.dead or body.used_hand:
		return
	var f := choose(body)
	if f==null:
		return
	var pt := collar(body,f)
	if pt.is_finite() and body.pursue(pt,dt,float(cfg.step_mps),float(cfg.claw_m)):
		timed_hit(body,f,pt)


func extra() -> bool:
	return not bubbles.is_empty() or not waiting.is_empty() or not returning.is_empty() or super()


func _leave() -> void:
	waiting.clear()
	bubbles.clear()
	returning.clear()
	slow.clear()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school not in ["chaos","life"]:
		return
	if school=="chaos":
		disperse(at,r)
	if school=="life" and not returning.is_empty() and is_instance_valid(returning.limb) and returning.limb.global_position.distance_to(at)<=r+0.2:
		returning.clear()
		note("dust")
	if not waiting.is_empty() and at.distance_to(waiting.echo)<=r+0.3:
		_pop("popped" if school=="chaos" else "dust")
		return
	for q: Dictionary in bubbles:
		var mid: Vector3 = q.a if q.a==q.b else Geometry3D.get_closest_point_to_segment(at,q.a,q.b)
		if at.distance_to(mid)<=r+float(q.r):
			_pop("popped" if school=="chaos" else "dust")
			return


func _shell(out: Array,at: Vector3,r: float,t: float,n: int) -> void:
	for plane in 3:
		var axis := Vector3.RIGHT.rotated(UP,plane*PI/3.0+t)
		for i: int in n:
			var d := UP.rotated(axis,i*TAU/n)
			out.append(VoxelShape.cube(at+d*r,clampf(r*0.128,0.042,0.114),PEARL if i%4==0 else GOLD,0.49))


func _extras(out: Array) -> void:
	var t := 0.0 if quiet else -age*1.38
	for q: Dictionary in bubbles:
		var center: Vector3 = q.a.lerp(q.b,0.5)
		if spec.form=="beam":
			for i in 5:
				_shell(out,q.a.lerp(q.b,(i+1)/5.0),0.48,t+0.41*i,10)
		else:
			_shell(out,center,minf(1.84,float(q.r)),t,15)
	if not waiting.is_empty():
		var route: Array = waiting.path
		var at: Vector3 = waiting.echo
		for j in 5:
			var axis := Vector3.RIGHT.rotated(UP,j*1.23+t)
			var p := at+axis*0.26+UP*(j-2)*0.146
			Anatomy.bone(out,p-axis*0.19,p+axis*0.19,0.098,JADE)
		for j in range(0,int(waiting.index),3):
			out.append(VoxelShape.cube(route[j],0.064,PEARL,0.23))
	if not returning.is_empty() and is_instance_valid(returning.limb):
		_shell(out,returning.limb.global_position,0.26,t,7)


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	var at := body.global_position+UP*body.growth*1.03
	for i: int in hands.size():
		var turn := flat_aim().cross(UP)*(i*2-1)*0.16
		Anatomy.bone(out,at+turn,hands[i],0.06*body.growth,JADE)
	_shell(out,at,0.36*body.growth,0.0 if quiet else -age*3.1,9)


func _site_art(out: Array,at: Vector3,r: float,t: float,primed: bool) -> void:
	var span := minf(0.43,r*0.31)
	var height := 0.37 if primed else (1.83 if spec.form in ["wall","raise"] else 0.94)
	var side := flat_aim().cross(UP)
	for s: float in [-1.0,1.0]:
		var a := at+side*s*span+UP*0.057
		var b := at-side*s*span+UP*height
		Anatomy.bone(out,a,b,0.097,JADE)
		Anatomy.bone(out,a,a-side*s*span,0.083,GOLD)
		Anatomy.bone(out,b,b+side*s*span,0.093,GOLD)
	for j in 6:
		var u := fposmod(j/6.0+0.71*t,1.0)
		out.append(VoxelShape.cube(at+UP*(0.09+height*u),0.09,PEARL,0.57))
