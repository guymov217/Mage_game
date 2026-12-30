extends "res://scripts/duel/pairs/gravity_cast.gd"
## The same surviving shoots control sight, touch, the climb and the
## drawing. They never register a solid wall or stop a shot.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LEAF := Color("83d956")
const SKIN := Color("175f48")
const LIME := Color("ddff7d")
const DROP := Color("81e4d4")
var proof := Proof.new()
var stand: Garden
var current := {}
var folds := {}
var climbed := false
var still := false


func start() -> void:
	stand = Garden.new(self)
	still = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(proof.confirm)
	super()


func release_look() -> Dictionary:
	return {"chunks":[SKIN,LEAF,LIME],"sparks":[DROP,LIME],"light":LEAF,"n":12}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	var prior := marks.size()
	super(at,r,k,wait,single)
	if marks.size()==prior:
		return
	var axis := flat_aim()
	if spec.form=="nova":
		var radial := (at-feet_point()).slide(UP).normalized()
		if not radial.is_zero_approx():
			axis = radial
	var q: Dictionary = marks.back()
	q["axis"] = axis
	q["side"] = axis.cross(UP)
	q["buds"] = []
	q["half"] = float(cfg.small_m) if spec.form in ["wall","beam","burst"] else (float(cfg.ring_half_m) if spec.form=="nova" else float(cfg.wide_m))


func _open(q: Dictionary) -> void:
	current = q
	super(q)
	current = {}


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	proof.record(self,h,f,p,before,current)
	return h


func _screen() -> bool:
	return not retired and stand!=null and is_instance_valid(stand.cover) and not stand.cover.done and not stand.cover.is_queued_for_deletion() and age<stand.expires


func opened(q: Dictionary) -> void:
	var n := maxi(3,int(ceil(2.0*float(q.half)/float(cfg.stride_m))))
	var spacing := 2.0*float(q.half)/float(n)
	q.end = age+float(cfg.span_s)*Tuning.f("combo.payload_share")
	for i: int in n:
		var stem: Vector3 = q.at+q.side*((float(i)+0.5)*spacing-float(q.half))
		var foot := ground(stem)
		if not foot.is_finite() or absf(foot.y-stem.y)>0.14 or not sees(q.at+UP*0.24,foot+UP*0.24) or not sees(foot+UP*0.12,foot+UP*float(cfg.drop_m)):
			continue
		q.buds.append({"at":foot,"i":i,"r":spacing*0.51,"burn":INF,"live":true,"arc":-1.0})
	if q.buds.is_empty() or (stand.cover!=null and not _screen()) or not stand.reserve():
		finish(q)
		return
	splash(q.at+UP*0.24,UP,14,2.45,0.06,[SKIN,LEAF,DROP],0.52)
	note("screen",q.at)


func _present(q: Dictionary,s: Dictionary) -> bool:
	return _screen() and age<float(q.end) and bool(s.live) and age<float(s.burn)


func _near(q: Dictionary,p: Vector3,reach: float) -> Dictionary:
	var best := INF
	var found := {}
	for s: Dictionary in q.buds:
		if not _present(q,s) or p.y<s.at.y-0.09 or p.y>s.at.y+float(cfg.drop_m):
			continue
		var d := (p-(s.at as Vector3)).slide(UP).length()
		if d<best and d<=reach+float(s.r) and sees(p,Vector3(s.at.x,p.y,s.at.z)):
			best = d
			found = s
	return found


func _waist(f: Fighter,_p: VoxelPart,q: Dictionary) -> void:
	if fields.has(q) and _screen():
		_wrap(q,f,false)


func _wrap(q: Dictionary,f: Fighter,late: bool) -> void:
	if not eligible(f,q.single) or not mobile(f) or f.state!="stand" or not is_instance_valid(f.torso) or f.torso.freeze or RuneTrap.has_status(f,"rooted"):
		return
	var id := f.get_instance_id()
	if used.has(id) or (late and struck.has(id)):
		return
	var at := f.torso.global_position
	var stem := _near(q,at,float(cfg.touch_m) if late else float(q.r)+0.17)
	if stem.is_empty():
		return
	var span := control(f,minf(float(cfg.cross_s if late else cfg.wrap_s),float(q.end)-age))
	if span<=0.0:
		return
	var grip := Grip.new()
	grip.setup(self,f,at,span,{"limbs":RuneTrap.shins_of(f) if late else [f.torso],
		"colors":[SKIN,LEAF,LIME],"width_m":0.083,"turns":2.2,"slow":0.58 if late else 0.4,"emit":0.37})
	add_child(grip)
	folds[id] = {"f":f,"grip":grip,"q":q,"stem":stem}
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(f.torso,0.31)
	note("crossed" if late else "wrapped",id)


func _cut_stem(q: Dictionary,s: Dictionary,why: String) -> void:
	if not s.live:
		return
	s.live = false
	for fold: Dictionary in folds.values():
		if fold.q==q and fold.stem==s and is_instance_valid(fold.grip):
			fold.grip.release(why)
	splash(s.at+UP*1.23,UP,5,1.33,0.052,[SKIN,LEAF,LIME],0.31)
	note(why,s.at)


func _climb(q: Dictionary) -> void:
	if climbed or spec.form!="raise" or not is_instance_valid(source) or not mobile(source) or not is_instance_valid(source.torso) or source.torso.freeze:
		return
	var p := source.torso
	if source.jump_t<=0.0 or p.linear_velocity.y<=0.0 or _near(q,p.global_position,0.47).is_empty():
		return
	if not sees(p.global_position,p.global_position+UP*1.13):
		return
	climbed = true
	var gain := clampf(4.92-p.linear_velocity.y,0.0,float(cfg.climb_mps))
	if gain>0.0:
		p.apply_central_impulse(UP*p.mass*gain)
		note("climbed")


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not _screen() or not stand.reserve():
		finish(q)
		return
	if not read:
		return
	var active := false
	for s: Dictionary in q.buds:
		if not s.live:
			continue
		var floor_at: Vector3 = ground(s.at)
		if age>=float(s.burn):
			_cut_stem(q,s,"burnt")
		elif not floor_at.is_finite() or absf(floor_at.y-s.at.y)>0.18:
			_cut_stem(q,s,"uprooted")
		else:
			active = true
	if not active:
		finish(q)
		return
	_climb(q)
	if age-float(q.t)<0.18:
		return
	for f: Fighter in others():
		if not struck.has(f.get_instance_id()):
			_wrap(q,f,true)


func after(_dt: float) -> void:
	proof.step(self,_waist)
	for id: int in folds.keys():
		var fold: Dictionary = folds[id]
		var grip: Grip = fold.grip
		if not is_instance_valid(grip) or grip.done:
			folds.erase(id)
		elif not _present(fold.q,fold.stem) or not eligible(fold.f) or not mobile(fold.f):
			grip.release("released")
			folds.erase(id)
	if fields.is_empty() and marks.is_empty() and _screen():
		stand.clear()


func _shear(a: Vector3,b: Vector3,r: float,mode: String) -> void:
	if not _screen():
		return
	for q: Dictionary in fields:
		for s: Dictionary in q.buds:
			if not _present(q,s):
				continue
			var bottom: Vector3 = s.at+UP*0.041
			var top: Vector3 = s.at+UP*float(cfg.drop_m)
			var point := a
			var hit := Geometry3D.get_closest_point_to_segment(a,bottom,top)
			if a!=b:
				var pts := Geometry3D.get_closest_points_between_segments(a,b,bottom,top)
				point = pts[0]
				hit = pts[1]
			if hit.distance_to(point)>r+float(s.r) or not sees(hit,point):
				continue
			match mode:
				"blade":
					_cut_stem(q,s,"sliced")
				"fire":
					s.burn = minf(float(s.burn),age+float(cfg.burn_s))
					for fold: Dictionary in folds.values():
						if fold.stem==s and is_instance_valid(fold.grip):
							fold.grip.burn()
					note("smoulder")
				"lightning":
					# Only the wet braid touched carries a spark. The
					# spark leaves moisture, never a second free blow.
					s.arc = age+0.27
					for fold: Dictionary in folds.values():
						if fold.stem==s and eligible(fold.f) and is_instance_valid(Matter.current):
							Matter.current.wet_part(fold.f.torso,0.72)
					note("conduct")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_shear(a,b,r,"blade")


func flame(at: Vector3,r: float) -> void:
	_shear(at,at,r,"fire")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="lightning" and energy>0.0:
		_shear(at,at,r,school)


func obscures(a: Vector3,b: Vector3) -> bool:
	if not _screen():
		return false
	for q: Dictionary in fields:
		var run: float = (b-a).dot(q.axis)
		if absf(run)<0.0001:
			continue
		var t: float = (q.at-a).dot(q.axis)/run
		if t<=0.0 or t>=1.0:
			continue
		var hit := a.lerp(b,t)
		for s: Dictionary in q.buds:
			if _present(q,s) and hit.y>s.at.y and hit.y<s.at.y+float(cfg.drop_m) and absf((hit-s.at).dot(q.side))<float(s.r):
				return true
	return false


func hazard(at: Vector3) -> Vector3:
	var mark := super(at)
	if mark.is_finite():
		return mark
	for q: Dictionary in fields:
		var stem := _near(q,at+UP*0.63,float(cfg.touch_m))
		if not stem.is_empty():
			return stem.at
	return Vector3.INF


func retire() -> void:
	if retired:
		return
	proof.pending.clear()
	for fold: Dictionary in folds.values():
		if is_instance_valid(fold.grip):
			fold.grip.release("finished")
	folds.clear()
	if _screen():
		stand.clear()
	if stand!=null:
		stand.dispose()
	super()


func paint(out: Array) -> void:
	if marks.is_empty():
		Chart.paint(self,out)
	for q: Dictionary in marks:
		var u := clampf((age-float(q.born))/maxf(0.001,float(q.due)-float(q.born)),0.0,1.0)
		var high := float(cfg.drop_m)
		for i in 18:
			var arm := Vector3.RIGHT.rotated(UP,TAU*i/18.0)
			var foot: Vector3 = q.at+UP*0.038+arm*float(q.r)
			Ink.line(out,foot,foot-arm*(0.13+0.28*u)+UP*0.09,0.078,LEAF if i%2 else SKIN,0.93)
		if spec.form=="bolt":
			# Predict the actual row from opened(). Only show supported,
			# unobstructed drops. A lifted seed has no landing shadow.
			var shoots := maxi(3,ceili(2.0*float(q.half)/float(cfg.stride_m)))
			var span := 2.0*float(q.half)/float(shoots)
			for index in shoots:
				var stem: Vector3 = q.at+q.side*((float(index)+0.5)*span-float(q.half))
				var bed := ground(stem)
				if not bed.is_finite() or absf(bed.y-stem.y)>0.14 or not sees(q.at+UP*0.24,bed+UP*0.24) or not sees(bed+UP*0.12,bed+UP*high):
					continue
				var seed_at := bed+UP*(high*0.61 if q.lifted else maxf(0.08,high*(1.0-u*u)))
				var flank: Vector3 = q.side*minf(span*0.36,0.115)
				Ink.line(out,bed+UP*high,seed_at,0.088,SKIN,0.41)
				if not q.lifted:
					var shadow := bed+UP*0.043
					Ink.line(out,shadow-flank,shadow+flank,0.084,SKIN,0.16)
					out.append(VoxelShape.cube(shadow,0.065+0.045*u,LIME,0.88))
				for signum: float in [-1.0,1.0]:
					Ink.line(out,seed_at,seed_at+flank*signum+UP*(0.08+0.08*u),0.074,LEAF,0.79)
				out.append(VoxelShape.cube(seed_at,0.15,DROP if q.lifted else LIME,1.02))
		else:
			for i in 7:
				var x: Vector3 = q.at+q.side*float(q.half)*(i/3.0-1.0)
				var y: float = high*(1.0-u*u) if not q.lifted else high*0.61
				Ink.line(out,x+UP*high,x+UP*maxf(0.05,y),0.088,SKIN,0.41)
				out.append(VoxelShape.cube(x+UP*y,0.15,LIME if not q.lifted else DROP,1.02))
	for q: Dictionary in fields:
		for s: Dictionary in q.buds:
			if not _present(q,s):
				continue
			var singed := is_finite(float(s.burn))
			var flash := age<float(s.arc)
			var pulse := 0.0 if still else sin(age*3.1+int(s.i)*1.6)
			var foot: Vector3 = s.at+UP*0.032
			for n in 6:
				var point: Vector3 = s.at+UP*((n+1)*float(cfg.drop_m)/6.0)+q.axis*(0.037*pulse*(1 if n%2 else -1))
				var c := Color("a85125") if singed else (DROP if flash else (SKIN if (int(s.i)+n)%2 else Color("277944")))
				Ink.line(out,foot,point,float(s.r)*1.86,c,0.88 if flash else 0.18)
				var tip: Vector3 = point.lerp(foot,0.43)+q.side*float(s.r)*(1.15 if n%2 else -1.15)+q.axis*0.084
				Ink.line(out,foot.lerp(point,0.32),tip,0.102,LIME if flash else (Color("f78d35") if singed else LEAF),0.68)
				if n%2==int(s.i)%2:
					out.append(VoxelShape.cube(tip-UP*0.082,0.075,DROP if not singed else Color("f56330"),0.96))
				foot = point
