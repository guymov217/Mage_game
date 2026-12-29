extends "res://scripts/duel/pairs/land_cast.gd"
## A single paper animal changes its locomotion, never its owner. Test
## visibility twice, at selection and on the swept run to the contact.
const Fur := preload("res://scripts/duel/pairs/charged_hide.gd")
const Network := preload("res://scripts/duel/pairs/arc_path.gd")
var studs: Rock
var flashes := []
var used := {}


func start() -> void:
	studs = Rock.new(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Fur.INK,Fur.GOLD],"sparks":[Fur.LEMON],"light":Fur.GOLD,"n":11}


func glacier_cover() -> bool:
	return studs!=null and studs.active()


func wall() -> void:
	var at := spot_ahead()
	if not at.is_finite() or not sees(ev.tip,at+UP*0.23):
		return
	var body := send(at-across*2.12-flat_aim()*0.41,across,float(cfg.run_s))
	if body==null:
		body = send(at-flat_aim()*0.91,across,float(cfg.run_s))
	if body==null:
		return
	body.ready_at = age+float(cfg.arm_s)
	for i in range(-2,3):
		var a := ground(at+across*(i*0.83))
		if not a.is_finite() or absf(a.y-at.y)>0.29 or not sees(at+UP*0.24,a+UP*0.2):
			continue
		var rivet := studs.plant(a,Vector3(0.31,0.083,0.31))
		if rivet!=null:
			rivet.kind = "iron"
	note("studs",studs.blocks.size())


func rune() -> void:
	super()
	if not trap.is_empty():
		pour(trap.at,1.26,spec.duration_s)


func nova() -> void:
	send(start_at+flat_aim()*0.61,flat_aim(),float(cfg.run_s))


func created(body: Runner) -> void:
	body.mode = "perch" if spec.form=="raise" else "hunt"
	body.route = {"next":age,"leaving":false}


func _key(point: Dictionary) -> Variant:
	for k: String in ["f","prop","piece"]:
		if point.has(k):
			return point[k].get_instance_id()
	return point.at


func _node(body: Runner,a: Vector3,old: Dictionary,perch: bool) -> Dictionary:
	var options := []
	for point: Dictionary in Network.conductors(self,a):
		if used.has(_key(point)) or (point.has("f") and not can_bite(point.f,body.prey)):
			continue
		if perch and (point.kind!="metal" or not point.has("prop")):
			continue
		if spec.form=="nova" and (point.at as Vector3).distance_to(start_at)>float(cfg.ring_m):
			continue
		if spec.form=="imbue" and not point.has("f"):
			continue
		if point.has("prop") and point.prop.get_parent()==self:
			point.at += UP*0.029
		options.append(point)
	return Network.nearest(self,options,a,Tuning.f("combo.sparkbeast.jump_m"),Vector3.ZERO,old)


func _flash(body: Runner,perch: bool) -> bool:
	var a := body.global_position+UP*0.298
	var old := {"collider":body,"prop":body}
	var point := _node(body,a,old,perch)
	body.route.next = age+float(cfg.scan_s)
	if point.is_empty():
		return false
	var stop := Network.segment(self,a,point.at,old,point,true)
	if stop.kind=="grounded" or stop.kind=="ward":
		body.retire("discharged")
		return true
	if stop.kind not in ["wet","body","pool","metal"] or (point.has("prop") and stop.prop!=point.prop):
		return false
	var delta := ((stop.at as Vector3)-a).slide(UP)
	if delta.length()>0.035:
		body.face = delta.normalized()
	# Stand just short of a metal column. Never teleport through it.
	var stride := maxf(0.0,delta.length()-(0.32 if point.has("f") or point.has("prop") else 0.0))
	var next := body.floor_at(body.global_position+body.face*stride+UP*0.072,0.63)
	if not next.is_finite() or absf(next.y-body.global_position.y)>0.155:
		return false
	var motion := next-body.global_position
	if not motion.is_zero_approx():
		var blocked_run := body.move_and_collide(motion,true)
		if blocked_run!=null and blocked_run.get_remainder().length()>0.043:
			return false
		body.move_and_collide(motion)
	used[_key(point)] = true
	body.path += (body.global_position-a).slide(UP).length()
	body.count += 1
	body.ready_at = age+float(cfg.flash_s)
	body.route.next = body.ready_at
	flashes.append({"a":a,"b":stop.at,"end":age+0.184})
	note("flash",point.kind)
	note("links",body.count)
	cue("fuse_spit",stop.at)
	if perch:
		note("perched",point.prop)
	return true


func advance(pet: Fold,dt: float) -> void:
	var body := pet as Runner
	if not trap.is_empty() or body==null or body.dead:
		return
	var a := body.global_position
	if body.mode=="perch":
		body.mode = "hunt"
		if _flash(body,true):
			return
	var q := body.target(float(cfg.seek_m),false)
	if not q.is_empty() and spec.form=="nova" and start_at.distance_to(q.at)>float(cfg.ring_m):
		q.clear()
	if not q.is_empty() and q.gap<=float(cfg.bite_m):
		var way := ((q.at as Vector3)-a).slide(UP).normalized()
		if not way.is_zero_approx():
			body.face = way
		if Fur.bite(self,body,q,1.0,body.strikes==0,true):
			spent[q.f.get_instance_id()] = true
			body.ready_at = age+float(cfg.flash_s)
			body.route.next = body.ready_at
			body.route.leaving = true
		return
	if age>=body.route.next and _flash(body,false):
		body.route.leaving = false
		return
	if body.route.leaving and spec.form not in ["raise","nova"]:
		body.retire("spent")
		return
	if q.is_empty():
		return
	var d := ((q.at as Vector3)-a).slide(UP)
	if d.is_zero_approx():
		return
	body.face = d.normalized()
	var next := body.floor_at(a+d.limit_length(dt*float(cfg.crawl_mps)))
	if not next.is_finite() or absf(next.y-a.y)>0.16:
		return
	if Network.GroundArc.stop(court,a+UP*0.24,next+UP*0.24).is_finite():
		body.retire("grounded")
		return
	body.move_and_collide(next-a)
	body.path += (body.global_position-a).slide(UP).length()
	if not told.has("crawl") and body.path>0.0:
		note("crawl",body.global_position)


func before_step(_dt: float) -> void:
	studs.step()
	while not flashes.is_empty() and age>flashes[0].end:
		flashes.pop_front()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="earth":
		return
	for body: Runner in pets.duplicate():
		var a := body.global_position+UP*0.251
		if at.distance_to(a)<r and body.clear_line(a,at):
			body.retire("grounded")


func busy() -> bool:
	return super() or glacier_cover() or not flashes.is_empty()


func retire() -> void:
	if studs!=null:
		studs.close()
	super()


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		Fur.Line.line(out,jet.from,jet.to,0.092,Fur.LEMON,1.08)
	var t := 0.0 if quiet else age
	for q: Dictionary in studs.blocks:
		var at: Vector3 = q.at+UP*0.095
		out.append(VoxelShape.cube(at,0.16,Fur.INK,0.0))
		for s: int in [-1,1]:
			Fur.Line.line(out,at-across*0.157+UP*0.036*s,at+across*0.157+UP*0.036*s,0.061,Fur.GOLD,0.52)
		out.append(VoxelShape.cube(at+UP*0.083,0.118,Fur.LEMON,0.91))
	for body: Runner in pets:
		if body.exposed:
			Fur.animal(out,body,t,1.0,true)
	for q: Dictionary in flashes:
		Fur.arc_line(out,q.a,q.b,t,0.086)
	if not trap.is_empty():
		for i in range(5):
			var d := Vector3.RIGHT.rotated(UP,i*TAU/5.0)
			Fur.Line.line(out,trap.at+d*0.43+UP*0.133,trap.at+d*0.71+UP*0.047,0.05,Fur.GOLD,0.68)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var a := source.torso.global_position+UP*0.27+source.torso.global_basis.x*0.26
		Fur.arc_line(out,a,a+UP*0.197,t,0.047)
		out.append(VoxelShape.cube(a,0.162,Fur.INK,0.0))
