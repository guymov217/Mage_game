extends "res://scripts/duel/pairs/flight_cast.gd"
## The bird listens to actual paid releases, not aim previews, costs in
## isolation or synthetic hit events. Its beak can answer only once.
const Song := preload("res://scripts/duel/pairs/bird_song.gd")
var notes_in_air := []
var refrains := []
var hat_spell := {}


func start() -> void:
	for pen: Caster in home.room.hands():
		if is_instance_valid(pen):
			pen.cast.connect(_listen)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Song.GOLD,Song.BROWN],"sparks":[Song.CREAM],"light":Song.GOLD,"n":10}


func _bird(at: Vector3,life: float,single := 0) -> Bird:
	if not at.is_finite() or not sees(ev.tip,at):
		return null
	var body := hatch(at,flat_aim(),life,single,spec.form=="imbue")
	if body!=null:
		body.mode = "seek"
		body.route = {"until":INF,"enemy":null,"event":null,"due":INF,"mark":Vector3.INF}
	return body


func bolt() -> void:
	_bird(ev.tip+flat_aim()*0.32,Tuning.f("combo.beasts.bite_time"))


func burst() -> void:
	_bird(ev.tip+flat_aim()*0.34,float(cfg.flight_s))


func open_beam() -> void:
	var f: Fighter = jet.hit.get("fighter") as Fighter
	var id := f.get_instance_id() if valid(f) else 0
	_bird(jet.from+jet.dir*0.31,float(cfg.flight_s),id)


func _shoulder() -> Vector3:
	return source.torso.global_position+source.torso.global_basis.x*0.392+UP*0.445


func raise() -> void:
	_bird(_shoulder(),INF)


func nova() -> void:
	_bird(launch_at+UP*1.51+flat_aim()*0.83,float(cfg.flight_s))


func wall() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(a+UP*0.28,a+UP*1.42):
		var body := _bird(a+UP*1.42,float(cfg.flight_s))
		if body!=null:
			body.ready_at = age+float(cfg.arm_s)


func rune() -> void:
	super()
	if trap.is_empty():
		return
	var body := _bird(trap.at+UP*1.83,spec.duration_s)
	if body==null:
		trap.clear()
	else:
		body.mode = "perch"


func intercept(f: Fighter,at: Vector3) -> void:
	if spec.form=="rune":
		if not birds.is_empty() and is_instance_valid(birds[0]):
			var watcher: Bird = birds[0]
			watcher.mode = "seek"
			watcher.prey = f.get_instance_id()
			watcher.until = age+float(cfg.flight_s)
		return
	var body := _bird(at+UP*0.34,float(cfg.flight_s),f.get_instance_id())
	if body==null:
		return
	if not hat_spell.is_empty() and hat_spell.id==body.prey and age-float(hat_spell.at)<0.83:
		Song.remember(self,body,hat_spell.event,f)
		if body.mode=="song":
			body.route.due = float(hat_spell.at)+1.0
	else:
		body.mode = "dive"
	hat_spell.clear()


func _aimed(e: CastEvent) -> bool:
	if not is_instance_valid(source) or not is_instance_valid(source.torso):
		return false
	var me := source.torso.global_position
	var path := Geometry3D.get_closest_point_to_segment(me,e.tip,e.tip+e.aim_dir*float(cfg.seek_m))
	var close := e.spec.form=="nova" and e.tip.distance_to(me)<=float(cfg.burst_m)
	return close or me.distance_to(path)<maxf(1.16,e.spec.radius_m) or me.distance_to(e.lock_point)<1.47


func _listen(e: CastEvent) -> void:
	if retired or e==null or e.spec==null or e.spec.backfire or not is_instance_valid(e.caster) or not home.room.spent(e):
		return
	var pen: Caster = home.room.hand(e.slot)
	if not is_instance_valid(pen) or pen.last_event!=e or pen.wizard!=e.caster or e.caster.slot!=e.slot or not is_instance_valid(source) or not source.alive:
		return
	var f: Fighter = e.caster.f
	if not valid(f):
		return
	var ear := Tuning.f("combo.mockingbird.reach_m")
	if coat>0.0 and _aimed(e) and source.torso.global_position.distance_to(f.torso.global_position)<=float(cfg.coat_m):
		hat_spell = {"id":f.get_instance_id(),"event":e,"at":age}
		return
	for body: Bird in birds.duplicate():
		if body.mode not in ["seek","listen","song"] or age<body.ready_at or not valid(f,body.prey):
			continue
		var a := body.global_position
		if a.distance_to(f.torso.global_position)>ear or not body.clear(a,f.torso.global_position):
			continue
		if "sound" in [e.spec.subject,e.spec.payload]:
			body.retire("silenced")
			return
		if body.mode=="song" or age>=body.route.until or body.until-age<1.01:
			continue
		if spec.form in ["nova","raise"] and not _aimed(e):
			continue
		if spec.form=="burst" and a.distance_to(f.torso.global_position)>float(cfg.burst_m):
			continue
		Song.remember(self,body,e,f)
		return


func _closest(body: Bird) -> Dictionary:
	var best := {}
	var radius := float(cfg.seek_m)
	var a := body.global_position
	for f: Fighter in others():
		if not valid(f,body.prey):
			continue
		var q := target_piece(body,f,false)
		if q.is_empty() or q.gap>radius or not body.clear(a,q.at):
			continue
		if spec.form=="burst" and (q.gap>float(cfg.burst_m) or body.axis.dot(body.origin.direction_to(q.at))<0.31):
			continue
		if spec.form=="nova" and launch_at.distance_to(q.at)>float(cfg.ring_m):
			continue
		if spec.form=="wall" and body.origin.distance_to(q.at)>float(cfg.wall_m):
			continue
		if spec.form=="raise" and a.distance_to(f.torso.global_position)>Tuning.f("combo.mockingbird.reach_m"):
			continue
		radius = q.gap
		best = q
	return best


func _dive(body: Bird,q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if body.prey==0:
		body.prey = f.get_instance_id()
	body.destination = q.at
	if q.gap>float(cfg.beak_m):
		body.fly(q.at,float(cfg.dive_mps),dt)
		return
	var d := body.global_position.direction_to(q.at)
	if d.is_zero_approx():
		d = body.face
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = body.axis
	var speed := float(cfg.dive_mps)
	var force := minf(float(cfg.bite_k)*budget,float(cfg.beast_kg)*speed*0.212)
	hit_body(f,q.p,q.at,d,force,push*float(cfg.push_mps),true)
	body.retire("pecked")


func advance(body: Bird,dt: float) -> void:
	if body.mode=="perch":
		return
	if body.mode=="song":
		if age>=body.route.due:
			Song.release(self,body)
			body.retire("finished")
		return
	if spec.form=="raise" and body.mode!="dive":
		body.fly(_shoulder(),float(cfg.cruise_mps),dt)
	elif spec.form=="nova" and body.mode!="dive":
		body.fly(launch_at+UP*1.47+flat_aim().rotated(UP,age*3.41)*0.83,5.7,dt)
	var q := _closest(body)
	if q.is_empty():
		if body.mode!="seek" and age>=body.route.until:
			body.retire("escaped")
		return
	if body.mode=="dive":
		_dive(body,q,dt)
		return
	var f: Fighter = q.f
	var d := body.global_position.direction_to(q.at)
	if spec.form=="bolt" and q.gap<1.52 and warded(f,d,q.at,"beasts"):
		body.retire("repelled")
		return
	if body.mode=="seek" and body.global_position.distance_to(f.torso.global_position)<=Tuning.f("combo.mockingbird.reach_m"):
		body.mode = "listen"
		body.route.until = minf(age+Tuning.f("combo.mockingbird.listen_s"),body.until-0.24)
		note("listening",body.global_position)
	if age>=body.route.until:
		body.mode = "dive"
		_dive(body,q,dt)
		return
	if spec.form in ["raise","nova","wall","rune"]:
		return
	var perch := f.torso.global_position-body.axis*0.91+UP*0.47+body.axis.cross(UP)*0.48
	if body.clear(body.global_position,perch):
		body.fly(perch,float(cfg.cruise_mps),dt)
	body.face = body.global_position.direction_to(f.torso.global_position).slide(UP).normalized()
	if body.face.is_zero_approx():
		body.face = body.axis


func flock(dt: float) -> void:
	if spec.form=="rune" and birds.is_empty():
		trap.clear()
	for q: Dictionary in notes_in_air.duplicate():
		if Song.advance(self,q,dt):
			notes_in_air.erase(q)
	while not refrains.is_empty() and age>=refrains[0].until:
		refrains.pop_front()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="psychic":
		super(school,at,r,energy,from)
	if retired or school not in ["chaos","sound"]:
		return
	for body: Bird in birds.duplicate():
		if body.global_position.distance_to(at)<=r and body.clear(body.global_position,at):
			if school=="sound" or body.mode=="song":
				body.retire("silenced" if school=="sound" else "scrambled")
	if coat>0.0 and is_instance_valid(source) and at.distance_to(_shoulder())<=r:
		hat_spell.clear()
		coat = 0.0
		note("silenced")


func busy() -> bool:
	return super() or not notes_in_air.is_empty() or not refrains.is_empty()


func retire() -> void:
	hat_spell.clear()
	notes_in_air.clear()
	refrains.clear()
	super()


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		# Pinfeathers travel along the live listening line.
		Line.line(out,jet.from,jet.to,0.091,Song.GOLD,1.18)
		var span: Vector3 = jet.to-jet.from
		var vane := span.cross(UP).normalized()
		for i: int in 11:
			var tip: Vector3 = jet.from+span*fposmod(float(i)+t*2.1,11.0)/11.0
			Line.line(out,tip,tip+vane*0.12-span.normalized()*0.095,0.045,Color("ffe8ba"),1.12)
	for body: Bird in birds:
		Song.draw(out,body,t)
		if body.mode=="perch" or spec.form=="wall":
			var side := body.axis.cross(UP)
			var a := body.origin-UP*0.19
			Line.line(out,a-side*0.49,a+side*0.49,0.12,Song.BROWN)
			for i in range(-2,3):
				Line.line(out,a+side*i*0.187,a+side*i*0.187-UP*(0.19+absf(i)*0.083),0.044,Song.GOLD)
	if not trap.is_empty():
		for i in 5:
			var d := flat_aim().rotated(UP,i*TAU/5.0)
			Line.quill(out,trap.at+d*0.41+UP*0.089,d.cross(UP),d,0.63)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var at := _shoulder()
		for i in 3:
			Line.quill(out,at,UP+flat_aim()*(i-1)*0.43,flat_aim().cross(UP),0.42)
	for q: Dictionary in notes_in_air:
		out.append(VoxelShape.cube(q.at,0.174,q.event.spec.color,1.12))
		Line.line(out,q.at,q.at-q.dir*0.28,0.069,Song.GOLD,0.82)
	for q: Dictionary in refrains:
		var width := 0.087 if q.form=="beam" else 0.053
		Line.line(out,q.from,q.to,width,q.color,1.06)
		for i in 5:
			var a: Vector3 = q.from.lerp(q.to,(i+1)*0.182)
			out.append(VoxelShape.cube(a+UP*0.083,0.069,Song.GOLD,0.77))
