extends "res://scripts/duel/pairs/living_scale.gd"
## A second spring is tied to the original patch of ground. A cut
## releases the ankles immediately. Only the remaining paid grip can
## return and the same root never follows the target around the arena.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LEAF := Color("a7f577")
const GOLD := Color("ffc558")
const JADE := Color("237955")
var stumps := []


func palette() -> Array:
	return [JADE,LEAF,Color("e9ffe4"),GOLD]


func _mend(f: Fighter,at: Vector3,again: bool) -> void:
	var list := Suture.wounds(f,at)
	if list.is_empty() or not Suture.close(list[0]):
		return
	splash(list[0].global_position,UP,9,1.68,0.056,palette(),0.88)
	note("second_stitch" if again else "stitch",list[0].get_instance_id())


func _plant(f: Fighter,d: Vector3,kind: bool) -> void:
	var a := ground(f.torso.global_position)
	if not a.is_finite() or not sees(a+UP*0.17,f.torso.global_position):
		return
	var q := {"f":f,"a":a,"d":d,"kind":kind,"born":age,"replay":age+Tuning.f("combo.time.replay_s"),
		"until":age,"knot":null,"cut":false,"spent":false,"blocked":false}
	stumps.append(q)
	note("planted",a)
	if kind:
		_mend(f,a,false)
	elif mobile(f) and not f.in_air() and Tuning.i("combo.zone_control_hits")>0:
		var span := Tuning.f("life.grip_s")*clampf(float(home.room.dazes(f)),0.0,1.0)
		if span>0.05:
			var knot := hold(f,a,span,{"colors":[JADE,LEAF,GOLD],"emit":0.4})
			if knot!=null:
				q.knot = knot
				q.until = age+knot.span
				used[f.get_instance_id()] = true
				note("gripped",f.get_instance_id())
				cue("root_creep",a)


func received(f: Fighter,_p: VoxelPart,_at: Vector3,d: Vector3,_k: float) -> void:
	_plant(f,d,false)


func aid(f: Fighter,_p: VoxelPart,d: Vector3) -> void:
	_plant(f,d,true)


func _self_seed() -> void:
	if is_instance_valid(source) and source.alive:
		assisted[source.get_instance_id()] = true
		_plant(source,flat_aim(),true)


func imbue() -> void:
	super()
	_self_seed()


func nova() -> void:
	super()
	_self_seed()


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty():
		return
	for f: Fighter in Growth.bodies():
		if f==source or not Suture.friendly(self,f) or assisted.has(f.get_instance_id()):
			continue
		var a := f.torso.global_position
		if a.distance_to(Geometry3D.get_closest_point_to_segment(a,jet.from,jet.to))<float(cfg.beam_width) and sees(jet.from,a):
			_impact(f,f.torso,a,jet.dir,0.0,false)


func _sweep(q: Dictionary) -> void:
	if q.get("snipped",false):
		return
	super(q)
	if q.single!=0:
		return
	for f: Fighter in Growth.bodies():
		if f==source or not Suture.friendly(self,f) or assisted.has(f.get_instance_id()):
			continue
		var a := f.torso.global_position
		if flat_gap(f,q.at)<=float(q.r) and absf(a.y-q.at.y)<2.12 and sees(q.at+UP*0.41,a):
			_impact(f,f.torso,a,flat_aim(),0.0,false)


func update_site(q: Dictionary,_dt: float) -> void:
	if q.get("snipped",false) and not q.get("bloomed",false) and age>=float(q.sprout):
		q.snipped = false
		q.bloomed = true
		cue("root_creep",q.at)
		splash(q.at,UP,13,2.41,0.069,palette(),0.92)
		note("gap_closed",q.at)


func _free(q: Dictionary,reason: String) -> void:
	if is_instance_valid(q.knot) and not q.knot.done:
		q.knot.release(reason)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in stumps:
		var foot: Vector3 = q.a+UP*0.29
		var near_ := a if a==b else Geometry3D.get_closest_point_to_segment(foot,a,b)
		if near_.distance_to(foot)<=r+0.38 and sees(near_,foot):
			_free(q,"cut")
			q.cut = true
			note("severed",q.a)
	if spec.form not in ["wall","raise"]:
		return
	for site: Dictionary in fields:
		var p: Vector3 = site.at+UP*0.49
		var at := b if a==b else Geometry3D.get_closest_point_to_segment(p,a,b)
		if at.distance_to(p)<=r+0.31 and sees(at,p) and not site.get("snipped",false):
			site["snipped"] = true
			site["sprout"] = age+Tuning.f("combo.time.replay_s")
			note("gap",p)


func _owns_seed(p: SolidPieces.Piece) -> bool:
	# A Catcher holds the original body before its caster field changes.
	return p.caster==source and not p.has_meta(&"catcher_hold") and not p.has_meta(&"catcher_return")


func retire() -> void:
	for p: SolidPieces.Piece in thrown.duplicate():
		if not _owns_seed(p):
			thrown.erase(p)
	super()


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_seed(p) and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("charred",p.pos)
	for q: Dictionary in stumps.duplicate():
		var a: Vector3 = q.a+UP*0.13
		if at.distance_to(a)<=r+0.18 and sees(at,a):
			_free(q,"burned")
			stumps.erase(q)
			splash(a,UP,8,1.8,0.069,[GOLD,JADE],0.67)
			note("charred",a)
		elif at.distance_to(a+UP*0.49)<=r+0.23 and sees(at,a+UP*0.49):
			_free(q,"cut")
			q.cut = true
	for site: Dictionary in fields.duplicate():
		if site.at.distance_to(at)<=r+0.24 and sees(at,site.at+UP*0.09):
			finish(site)
	if not trap.is_empty() and at.distance_to(trap.at)<=r+0.21 and sees(at,trap.at+UP*0.08):
		trap.clear()


func felt(school: String,at: Vector3,r: float,_power: float,_from: Vector3) -> void:
	if school!="chaos" or retired:
		return
	for q: Dictionary in stumps:
		if not q.spent and at.distance_to(q.a+UP*0.39)<=r+0.36 and sees(at,q.a+UP*0.17):
			q.blocked = true
			note("scrambled",q.a)
	for site: Dictionary in fields:
		if at.distance_to(site.at+UP*0.41)<=r+0.27 and sees(at,site.at+UP*0.31):
			site["bloomed"] = true


func _again(q: Dictionary) -> void:
	q.spent = true
	if q.blocked:
		return
	var f: Fighter = q.f
	var a: Vector3 = q.a
	note("sprouted",a)
	splash(a,UP,14,2.55,0.066,[LEAF,GOLD,JADE],1.02)
	cue("root_creep",a)
	if not home.can_hit(f) or flat_gap(f,a)>float(cfg.patch_m) or absf(f.torso.global_position.y-a.y)>2.15 or not sees(a+UP*0.22,f.torso.global_position):
		return
	if q.kind:
		if Suture.friendly(self,f):
			_mend(f,a,true)
		return
	if not eligible(f) or f.in_air():
		return
	var p := leg(f) if not f is Creature else brushes(f,a+UP*0.35,float(cfg.patch_m))
	if not is_instance_valid(p) or p.missing or p.severed or not sees(a+UP*0.21,p.global_position) or warded(f,q.d,p.global_position,"life"):
		return
	var j := budget*float(cfg.impact)*Tuning.f("combo.payload_share")*(0.62 if spec.form=="burst" else 1.0)
	var h := blow(f,p,p.global_position,(q.d+UP*0.41).normalized(),j,"life")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*Tuning.f("combo.payload_share"))
	note("replayed",f.get_instance_id())
	var left := float(q.until)-age
	if q.cut and left>0.014 and mobile(f) and f.state=="stand" and not f.has_meta(&"ord_scale_coat"):
		# The original claim is still on the clock. Never call hold()
		# again or renew the target's control deadline.
		var knot := Grip.new()
		knot.setup(self,f,a,left,{"colors":[LEAF,JADE,GOLD],"wrap_s":0.043})
		add_child(knot)
		q.knot = knot
		note("regrown",left)


func upkeep(_dt: float) -> void:
	for q: Dictionary in stumps.duplicate():
		if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso):
			_free(q,"gone")
			stumps.erase(q)
			continue
		if not q.spent and age>=float(q.replay):
			_again(q)
		if age>=maxf(float(q.until),float(q.replay)+0.49):
			_free(q,"time")
			stumps.erase(q)


func extra() -> bool:
	return not stumps.is_empty()


func stop_all() -> void:
	for q: Dictionary in stumps:
		_free(q,"spent")
	stumps.clear()


func paint(out: Array) -> void:
	var saved := fields
	fields = fields.filter(func(q):return not q.get("snipped",false))
	super(out)
	fields = saved


func details(out: Array) -> void:
	const ThreadInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var head: Vector3 = jet.from
		var point: Vector3 = jet.to
		for strip in 9:
			ThreadInk.line(out,head.lerp(point,strip/9.0),head.lerp(point,(strip+1)/9.0),0.071,Color("a6e79e"),1.04)
	var t := 0.0 if quiet else age
	for q: Dictionary in stumps:
		var a: Vector3 = q.a+UP*0.086
		var u := clampf((age-float(q.replay))*5.4,0.0,1.0) if q.spent else 0.0
		var high := 0.21+(0.0 if q.cut else 0.24)+u*0.73
		var x := flat_aim().cross(UP)
		var tip := a+UP*high+x*(sin(t*4.1)*0.066)
		Ink.line(out,a,tip,0.136,JADE,0.44)
		for n in 5:
			var v := x.rotated(UP,n*2.4+t*0.51)
			var root := a.lerp(tip,0.31+0.116*n)
			var edge := root+v*(0.17+u*0.21)+UP*(0.074+u*0.125)
			Ink.line(out,root,edge,0.074,LEAF if n%2 else JADE,0.92)
			Ink.line(out,edge,tip,0.043,LEAF,0.42)
		if not q.blocked:
			var hand := UP.rotated(flat_aim(),TAU*(age-float(q.born)) if not quiet else 0.0)
			Ink.line(out,tip,tip+hand*0.36,0.075,GOLD,1.38)
			out.append(VoxelShape.cube(tip,0.117,GOLD,1.13))
