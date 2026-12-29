extends "res://scripts/duel/pairs/fire_front.gd"
## The same thin advancing window selects the shaft, the visible
## support and the shallow body cut. Never infer a wand from a torso hit.
const Pin := preload("res://scripts/duel/pairs/wand_fastener.gd")
const GOLD := Color("ffec9d")
const IRON := Color("7c839d")
var notches := {}
var cords := {}
var filings := []
var dulled := false


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[IRON,GOLD],"sparks":[MINT,SKY],"light":MINT,"n":12}


func _feed(_q: Dictionary,_old: float,_now: float) -> void: pass
func water(_at: Vector3,_r: float) -> void: pass
func arcane(_at: Vector3,_r: float) -> void: pass


func _window(q: Dictionary,old: float,now: float,at: Vector3) -> bool:
	var delta: Vector3 = at-q.from
	var span := delta.slide(UP).length() if q.ring else delta.dot(q.dir)
	if span<old-float(cfg.edge_m) or span>now+float(cfg.edge_m):
		return false
	var side := absf(delta.y) if q.ring else delta.slide(q.dir).length()
	return side<=float(cfg.front_m)


func _flash(at: Vector3,d: Vector3) -> void:
	if filings.size()<7:
		filings.append({"at":at,"d":d,"born":age})
	cue("brand_clang",at)
	splash(at,UP-d*0.46,8,2.67,0.037,[GOLD,SKY])


func _shaft(f: Fighter,from: Vector3,at: Vector3,w: Weapon) -> void:
	if not eligible(f) or dulled or muted or not is_instance_valid(w) or w.holder!=f or w.freeze or not sees(from,at):
		return
	var id := w.get_instance_id()
	if notches.has(id) or w.vs>Tuning.f("combo.saw_front.max_thickness"):
		return
	var wiz := Pin.wizard_of(self,f)
	if wiz==null or wiz._wand!=w or wiz.held_wand()!=w:
		return
	var toward := from.direction_to(at)
	if DuelWard.covers(f,toward):
		return
	var chest := f.torso
	var box := AABB(-chest.half_ext,2.0*chest.half_ext)
	if box.intersects_segment(chest.to_local(from),chest.to_local(at))!=null:
		return
	var before := Wizard.wand_run(w)
	var spare := before-Tuning.i("wand.min_voxels")
	if spare<=0:
		return
	# Backfire and a previous saw both leave an actual shortened rod.
	# Preserve the native grip minimum even when the damaged tip snaps.
	var n := mini(spare,1 if before==w.vox.size() else maxi(2,ceili(spare*0.48)))
	var cut := []
	for i: int in n:
		cut.append(before-1-i)
	w.remove_voxels(cut)
	var lost := before-Wizard.wand_run(w)
	if lost<=0:
		return
	notches[id] = lost
	note("notched" if before==w.vox.size() else "snapped",w)
	_flash(at,toward)


func _test_wand(f: Fighter,q: Dictionary,old: float,now: float) -> void:
	if f is Creature or not eligible(f):
		return
	var wiz := Pin.wizard_of(self,f)
	if wiz==null:
		return
	var w := wiz.held_wand()
	if not is_instance_valid(w) or w!=wiz._wand or notches.has(w.get_instance_id()):
		return
	var tip := w.tip_world()
	var grip := w.grip_world()
	for k in 6:
		var at := tip.lerp(grip,float(k)/6.0)
		if _window(q,old,now,at):
			_shaft(f,q.from,at,w)
			if notches.has(w.get_instance_id()):
				return


func _supports(q: Dictionary,old: float,now: float) -> void:
	if cords.size()>=int(cfg.max_cords):
		return
	var limit := Tuning.f("combo.saw_front.max_thickness")
	for b: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.broken or b.masonry or not court.is_ancestor_of(b) or cords.has(b.get_instance_id()):
			continue
		if b.kind not in ["wood","rope","cord","chain","iron","metal","cloth","steel"]:
			continue
		var box := Growth.box_of(b)
		# Rotation makes a world AABB wider than the real shaft.
		var size := box.size
		var cs := b.whole_shape
		if is_instance_valid(cs):
			var scale_ := cs.global_basis.get_scale().abs()
			if cs.shape is BoxShape3D:
				size = (cs.shape as BoxShape3D).size*scale_
			elif cs.shape is CylinderShape3D:
				var rod := cs.shape as CylinderShape3D
				size = Vector3(2.0*rod.radius,rod.height,2.0*rod.radius)*scale_
		var sides := [size.x,size.y,size.z]
		sides.sort()
		if float(sides[1])>limit or float(sides[2])<limit*2.0:
			continue
		var pt: Vector3 = q.at
		if q.ring:
			pt = q.from+(box.get_center()-q.from).slide(UP).normalized()*now
		pt = pt.clamp(box.position,box.end)
		if not _window(q,old,now,pt) or not _visible_prop(q.from,pt,b):
			continue
		cords[b.get_instance_id()] = true
		var way: Vector3 = q.from.direction_to(pt)
		b.collapse(pt,way,budget*float(cfg.cut_k))
		_flash(pt,way)
		note("parted",pt)
		if cords.size()>=int(cfg.max_cords):
			return


func _touch_arc(q: Dictionary,old: float,now: float) -> void:
	if not muted and not dulled and not q.seed:
		for f: Fighter in others():
			_test_wand(f,q,old,now)
		_supports(q,old,now)
	super(q,old,now)


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if dulled:
		return super(f,p,pt,d,k,false,side_blow)
	if retired or muted or not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	var way := flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f,way,pt,"sound"):
		return false
	if spec.form=="imbue":
		var a := source.torso.global_position
		_test_wand(f,{"from":a,"ring":true,"dir":way},0.0,float(cfg.coat_m))
	var h := blow(f,p,pt,way,budget*float(cfg.hit_k)*k*(0.54 if p==f.head else 1.0),"sound","cut")
	if h==null:
		return false
	h.can_sever = false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"depth_k",float(cfg.cut_k)*Tuning.f("combo.payload_share"))
	var axis := way.cross(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim().cross(UP)
	SpellHits.set_edge(h,axis*float(cfg.tooth_m)*3.0)
	var shove := way.slide(UP).normalized()
	var marks := {"kind":"plaster","colors":[GOLD,MINT,SKY],"fill":0.12,"emit":0.52,"climb_s":0.13,"burn_s":0.16,"linger_s":0.33}
	pay_off(f,shove if not shove.is_zero_approx() else flat_aim(),float(cfg.push_mps)*k/maxf(0.1,Tuning.f("knockback.gain_hit")),marks,"sound")
	_control(f,k)
	note("pressure",f.get_instance_id())
	note("scratch",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="earth" and not retired and not dulled and _inside(at,r):
		dulled = true
		note("dull",at)
		cue("brand_clang",at)


func _advance_waves(dt: float,read: bool) -> void:
	super(dt,read)
	filings = filings.filter(func(q):return age-float(q.born)<float(cfg.wear_s))


func active() -> bool:
	return super() or not filings.is_empty()


func retire() -> void:
	filings.clear()
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	var d := flat_aim()
	var side := d.cross(UP)
	var pivot := at+UP*k*0.51
	for i in 9:
		var tooth := side.rotated(d,i*TAU/9.0+t*(3.56 if seed%2 else -3.56))
		var a := pivot+tooth*k*0.21
		Ink.line(out,pivot,a,0.085*k,IRON)
		Ink.line(out,a,a+tooth.cross(d)*0.11*k,0.059*k,MINT if dulled else GOLD,1.06)


func _details(out: Array,t: float) -> void:
	super(out,t)
	if not dulled:
		for q: Dictionary in fronts:
			var n := 29 if q.ring else 13
			for i: int in n:
				var d: Vector3 = flat_aim().rotated(UP,i*TAU/n) if q.ring else q.dir
				var side := d.cross(UP).normalized()
				var a: Vector3 = q.from+d*q.radius if q.ring else q.at+side*(float(i)/n-0.5)*float(cfg.front_m)*2.0
				var tip := a+d*(0.094+0.045*sin(t*18.2+i))
				Ink.line(out,a,tip,0.053,GOLD,1.16)
				Ink.line(out,tip,a+side*0.081,0.031,Color.WHITE,1.16)
	for q: Dictionary in filings:
		var u := clampf((age-float(q.born))/float(cfg.wear_s),0.0,1.0)
		for j in 6:
			var way := UP.rotated(Vector3.FORWARD,j*TAU/6.0)
			var pt: Vector3 = q.at+way*0.39*u-UP*u*u*0.38
			Ink.line(out,pt,pt+way*0.059,0.04*(1.0-u),GOLD,0.93)
