extends "res://scripts/duel/pairs/galvanism.gd"
## Only the physical spear and its form delivery come from the charged
## bone family. This branch drives continuous strings and carries no arc.
const Puppets := preload("res://scripts/duel/pairs/puppet_drive.gd")
var dolls := []
var taken := 0


func release_look() -> Dictionary:
	return {"chunks":[Rib.Hands.BONE,Rib.MINT],"sparks":[Puppets.PINK],"light":Rib.GREEN,"n":8}


func _lance(_t: float,_speed: float) -> Array:
	var out := []
	Rib.bone(out,Vector3.FORWARD*0.34,Vector3.BACK*0.74,0.103)
	Rib.bone(out,Vector3.LEFT*0.37,Vector3.RIGHT*0.37,0.081,Rib.MINT)
	for side: float in [-1.0,1.0]:
		var at := Vector3.RIGHT*0.36*side
		Night.LINE.line(out,at,Vector3.BACK*0.71,0.04,Puppets.PINK,0.41)
	Skull.draw(out,Vector3.FORWARD*0.18,Vector3.FORWARD,0.53,0.47,0.29,Puppets.PINK)
	return out


func busy() -> bool:
	return super() or Puppets.Mind.busy(self) or not dolls.is_empty()


func plume(q: Dictionary) -> void:
	if q.kind!="coat":
		super(q)


func _search(at: Vector3,reach: float,single := 0) -> bool:
	Puppets.tie(self,at,reach,single)
	return not dolls.is_empty()


func _living(f: Fighter,at: Vector3) -> void:
	Puppets.confuse(self,f)
	if spec.form=="imbue":
		_search(source.torso.global_position,float(cfg.coat_m),f.get_instance_id())
	elif taken==0:
		_search(at,float(cfg.flesh_m))


func touch_body(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float) -> void:
	if retired or not targetable(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.freeze or p.stone:
		return
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,"necromancy"):
		return
	var h := blow(f,p,at,d,budget*float(cfg.impact)*k,"necromancy")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"mind_cast",cast_id)
	eats(h,float(cfg.pit_m)*sqrt(k))
	_watch_wisp(h,f,p,{"at":h.point,"dir":d,"k":k})


func _deliver_wisp(f: Fighter,p: VoxelPart,_h: HitEvent,at: Vector3,d: Vector3,k: float) -> void:
	var flat := d.slide(UP).normalized()
	var speed := float(cfg.shove_mps)*clampf(sqrt(spec.power*k),0.66,1.0)
	note("pressure",f.get_instance_id())
	pay_off_at(f,flat if not flat.is_zero_approx() else flat_aim(),speed/maxf(0.1,Tuning.f("knockback.gain_hit")),Rib.print_of(),"necromancy",p,at)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	_living(f,at)


func _arrived(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if not retired and hit.get("first",false) and not p.ward_hit and not hit.get("ward",false) and not hit.get("curtain",false):
		var part := hit.get("collider") as VoxelPart
		if is_instance_valid(part) and Puppets.cold(part):
			p.state = SolidPieces.GONE
			_search(part.global_position,0.37)
			return
	super(p,hit,k)


func work(dt: float) -> void:
	super(dt)
	if not retired:
		Puppets.advance(self,dt)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	for q: Puppets in dolls.duplicate():
		if not q.alive() or not q.origin.is_finite():
			continue
		var cross := Geometry3D.get_closest_points_between_segments(a,b,q.origin,q.part.global_position)
		if cross[0].distance_to(cross[1])<width+0.081:
			Puppets.cut(self,cross[1],width+0.081,true)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired or school not in ["life","light"]:
		return
	Puppets.cut(self,at,r,school=="light")
	if school=="life":
		super(school,at,r,energy,from)


func retire() -> void:
	Puppets.cut(self)
	super()


func _exit_tree() -> void:
	Puppets.cut(self)
	super()


func _crosspiece(out: Array,base: Vector3,side: Vector3) -> void:
	var yoke := base+UP*1.38
	Rib.bone(out,yoke-side*0.55,yoke+side*0.55,0.092,Rib.GREEN)
	Rib.bone(out,yoke-UP*0.22,yoke+UP*0.23,0.081)
	for i: int in [-1,0,1]:
		var top := yoke+side*0.42*i
		var end := top-UP*(0.71+0.34*absf(i))
		Night.LINE.line(out,top,end,0.046,Rib.MINT,0.29)
		Skull.draw(out,end,flat_aim(),0.69,0.45,0.34,Puppets.PINK)


func paint(out: Array) -> void:
	for q: Puppets in dolls:
		if is_instance_valid(q):
			q.paint(out)
	for q: Dictionary in mounts:
		if q.alive and q.kind in ["wall","raise"]:
			_crosspiece(out,q.foot,flat_aim().cross(UP))
		elif q.alive:
			Skull.draw(out,q.at,flat_aim(),0.55,0.35,0.17,Puppets.PINK)
	if not ray.is_empty():
		Night.LINE.line(out,ray.from,ray.to,0.081,Rib.MINT)
	if not trap.is_empty():
		Skull.draw(out,trap.at+UP*0.13,flat_aim(),0.52,0.42,0.19,Puppets.PINK)
