extends "res://scripts/duel/pairs/relay_light.gd"
## A radiant lure stays on the launch line. No alternate Fighter or
## barrier is spawned, a real bolt passes through the shattered image.
const Double := preload("res://scripts/duel/pairs/private_apparition.gd")
const Hook := preload("res://scripts/duel/pairs/shadow_twin.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Ivory := Color("fffbe0")
const Amber := Color("ffb43e")
const Iris := Color("eda8ff")
var copies := []
var faded := {}
var reply := {}
var path := []
var placed := 0
var deadline := 0.0
var shield: SolidPieces
var quiet := false
var origin := Vector3.INF


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	origin = source.torso.global_position
	deadline = Tuning.f("combo.afterglow_decoy.duration_s")*Tuning.f("combo.payload_share")
	if spec.form=="imbue":
		deadline = minf(1.0,deadline)
	super()
	if retired:
		return
	match spec.form:
		"rune":
			if not trap.is_empty():
				_stage(trap.at+UP*0.94)
		"wall":
			if not posts.is_empty():
				_stage(posts[posts.size()>>1]+UP*0.94-flat_aim()*0.46)
		"nova":
			for j in 4:
				_stage(origin+flat_aim().rotated(UP,PI*0.5*j)*float(cfg.circle_m))
		_:
			_stage(origin)
	if not copies.is_empty():
		lasting = true


func release_look() -> Dictionary:
	return {"chunks":[Ivory,Amber],"light":Ivory,"sparks":[Iris,Ivory],"n":11}


func _stage(a: Vector3) -> void:
	if age>=deadline or not is_instance_valid(source.torso) or not a.is_finite() or not sees(source.torso.global_position,a) or not ground(a).is_finite():
		return
	if source.has_meta(Hook.KEY) and is_instance_valid(source.get_meta(Hook.KEY)) and source.get_meta(Hook.KEY)!=self:
		return
	var image := Double.new()
	image.mask = 1
	add_child(image)
	image.place(source,a,deadline-age)
	placed += 1
	copies.append({"at":a,"image":image,"id":placed})
	if not is_instance_valid(shield):
		shield = court.solid
		shield.blade_walls.append(self)
	source.set_meta(Hook.KEY,self)
	note("decoy",a)


func reflection(f: Fighter,from: Vector3) -> Vector3:
	if f==source and not retired and is_instance_valid(source) and source.alive:
		for q: Dictionary in copies:
			if is_instance_valid(q.image) and q.image.visible and sees(from,q.at):
				return q.at
	return Vector3.INF


func _dim(image: Node) -> void:
	for id: int in image._pieces:
		if faded.has(id) or not is_instance_id_valid(id):
			continue
		var mesh := instance_from_id(id) as GeometryInstance3D
		if not is_instance_valid(mesh) or not mesh.is_visible_in_tree() or mesh.transparency>=float(cfg.fade):
			continue
		faded[id] = {"part":weakref(mesh),"before":mesh.transparency}
		mesh.transparency = float(cfg.fade)


func _restore() -> void:
	if is_instance_valid(shield):
		shield.blade_walls.erase(self)
	shield = null
	if is_instance_valid(source) and source.has_meta(Hook.KEY) and source.get_meta(Hook.KEY)==self:
		source.remove_meta(Hook.KEY)
	for row: Dictionary in faded.values():
		var mesh: GeometryInstance3D = row.part.get_ref()
		if is_instance_valid(mesh) and is_equal_approx(mesh.transparency,float(cfg.fade)):
			mesh.transparency = row.before
	faded.clear()


func _clear(q: Dictionary,why: String) -> void:
	copies.erase(q)
	if is_instance_valid(q.image):
		q.image.hide()
		q.image.queue_free()
	if copies.is_empty():
		_restore()
	if not why.is_empty():
		note(why,q.at)
		splash(q.at,UP,12,2.85,0.064,[Ivory,Amber,Iris],1.25)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or p.state!=SolidPieces.FLY or p.ward_hit or p.caster==source or p.school=="light" or motion.is_zero_approx():
		return {}
	var result := {}
	for q: Dictionary in copies:
		var half := Vector3(0.32,0.73,0.32)+Vector3.ONE*p.radius
		var at: Variant = AABB(q.at-half,2.0*half).intersects_segment(p.pos,p.pos+motion)
		if at==null or not sees(at,q.at):
			continue
		var u := p.pos.distance_to(at)/maxf(motion.length(),0.0001)
		if u<float(result.get("fraction",INF)):
			result = {"curtain":self,"fraction":u,"q":q}
	return result


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if not retired and p.state==SolidPieces.FLY and copies.has(cut.q):
		_clear(cut.q,"hit_copy")
	return false


func focus(hit: Dictionary,_at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not _light_target(f) or not is_instance_valid(p) or p.fighter!=f or struck.has(f.get_instance_id()):
		return
	if f is Creature and int(f.memory.get("summoner",-1))==source.slot:
		return
	var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,Amber)
	if h!=null:
		h.heat = 0.2
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var owner_f: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(owner_f,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for item: Array in near(reply.at,float(cfg.coat_m)):
		var f: Fighter = item[0]
		if coat_from(f,reply) and _light_target(f):
			relay(f,reply.at,false)
			break
	reply.clear()


func _warded_copy(q: Dictionary) -> bool:
	for f: Fighter in others():
		if f is Creature or friend(f) or not is_instance_valid(f.torso) or f.torso.global_position.distance_to(q.at)>1.98:
			continue
		var d: Vector3 = q.at.direction_to(f.torso.global_position)
		if DuelWard.covers(f,d) and sees(q.at,f.torso.global_position) and q.at.distance_to(SpellPhysics.pane(f,q.at).at)<0.74:
			return true
	return false


func work(dt: float) -> void:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso):
		retire()
		return
	super(dt)
	if retired:
		return
	_answer()
	if copies.is_empty():
		return
	var a := source.torso.global_position
	if spec.form=="burst" and placed<3 and age>=placed*float(cfg.step_s):
		if a.distance_to(copies.back().at)<0.42:
			a = origin+flat_aim().cross(UP)*(0.91 if placed==1 else -0.91)
		_stage(a)
	var follow := spec.form in ["raise","imbue"]
	if follow:
		path.append({"at":a,"t":age})
		while path.size()>1 and float(path[1].t)<age-float(cfg.lag_s):
			path.pop_front()
	for q: Dictionary in copies.duplicate():
		if age>=deadline or not is_instance_valid(q.image):
			_clear(q,"")
			continue
		if follow:
			var goal: Vector3 = path.front().at
			if not sees(q.at,goal):
				_clear(q,"lost")
				continue
			q.at = goal
			q.image.global_position = goal
		if _warded_copy(q):
			_clear(q,"ward_clear")
			continue
		q.image.track(deadline-age)
		q.image.draw_sign(source,ev.caster,age,quiet)
		if faded.is_empty():
			_dim(q.image)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school=="light":
		return
	for q: Dictionary in copies.duplicate():
		if at.distance_to(q.at)<r+0.32 and sees(at,q.at):
			_clear(q,"shadowed" if school=="shadow" else "hit_copy")


func busy() -> bool:
	return super() or not copies.is_empty() or not reply.is_empty()


func _clean() -> void:
	for q: Dictionary in copies.duplicate():
		_clear(q,"")
	_restore()
	path.clear()
	reply.clear()


func retire() -> void:
	_clean()
	super()
	held = -1.0
	lamp = Vector3.INF
	halo = Vector3.INF
	coat = 0.0
	posts.clear()
	trap.clear()


func _exit_tree() -> void:
	_clean()
	super()


func glows() -> Array:
	var result := []
	for q: Dictionary in copies:
		result.append({"at":q.at+UP*0.25,"c":Amber,"e":1.83,"r":2.33})
	return result


func paint(out: Array) -> void:
	paint_light(out,Amber)
	var t := 0.0 if quiet else age
	var side := flat_aim().cross(UP)
	for q: Dictionary in copies:
		var a: Vector3 = q.at
		for j in 7:
			var axis := side.rotated(UP,TAU*j/7.0)
			var low := a+axis*0.337-UP*0.65
			var crown := a+axis*0.44+UP*0.31
			var tip := a+axis*0.14+UP*0.84
			Ink.line(out,low,crown,0.034,Amber,1.16)
			Ink.line(out,crown,tip,0.047,Ivory,1.43)
			out.append(VoxelShape.cube(low.lerp(crown,fposmod(t*0.69+j/7.0,1.0)),0.079,Iris,1.35))
		if held>=0.0:
			var start: Vector3 = a+ev.caster.tip()-source.torso.global_position
			Ink.line(out,start,start+ev.aim_dir.rotated(UP,0.16)*3.12,0.068,Ivory,1.12)
	for foot: Vector3 in posts:
		var tip := foot+UP*1.83
		Ink.line(out,foot,tip,0.055,Amber,1.21)
		Ink.line(out,tip,tip+side*0.35-UP*0.54,0.051,Ivory,1.16)
	for spot: Vector3 in [lamp,halo,trap.get("at",Vector3.INF)]:
		if not spot.is_finite():
			continue
		for i in 6:
			var d := flat_aim().rotated(UP,TAU*i/6.0+t*0.38)
			var root := spot+UP*0.16
			Ink.line(out,root,root+d*0.41+UP*0.19,0.081,Ivory,1.13)
			Ink.line(out,root+d*0.41+UP*0.19,root+d*0.93,0.055,Iris,1.24)
