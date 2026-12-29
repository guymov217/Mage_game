extends "res://scripts/duel/pairs/transmute_cast.gd"
## Real brass catches a boot or one incoming arc. Reflections borrow
## the facet drawing, never a damage site or a grounding electrode.
const Brass := preload("res://scripts/duel/pairs/pyrite_patch.gd")
const Ground := preload("res://scripts/duel/pairs/ground_arc.gd")
var patina := Brass.new()
var exposed := false
var steps := {}
var last_clink := -1.0


func start() -> void:
	patina.bind(self)
	Ground.new().bind(self)
	super()


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster!=source:
		return
	super(p,hit)


func dress(q: Dictionary) -> void:
	var at: Vector3 = q.p.to_global(q.lp)
	patina.attach(q.f,q.p,at,true,q.cell)
	if spec.form in ["bolt","burst"]:
		var a := ground(at)
		if a.is_finite() and sees(at,a+UP*0.1):
			_point(a,Tuning.f("alchemy.disc_m"),q.k)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	var was := coat
	super(h,p)
	if was>0.0 and coat<=0.0 and is_instance_valid(p):
		patina.flash(p.global_position)


func present(q: Dictionary) -> void:
	q["images"] = []
	if exposed or spec.form=="imbue":
		return
	# One fan of neighbouring tiles per connected surface. A long
	# row is one wall, not a separate cloud at every masonry seam.
	if fields.size()>1 and spec.form in ["wall","beam"]:
		return
	var a: Vector3 = q.at
	var count := Tuning.i("combo.fools_gold.decoys")
	for i: int in count*3:
		var offset := flat_aim().rotated(UP,0.48+i*2.4)
		var b := ground(a+offset*minf(3.74,float(q.r)*1.92),1.14)
		if b.is_finite() and absf(a.y-b.y)<0.4 and sees(a+UP*0.19,b+UP*0.19):
			q.images.append(b)
			if q.images.size()>=count:
				break
	note("mirages",q.images.size())


func refresh(q: Dictionary,dt: float,read: bool) -> void:
	super(q,dt,read)
	if not read or spec.form=="imbue":
		return
	var a: Vector3 = q.at
	for f: Fighter in others():
		if not eligible(f,q.single) or f.in_air() or flat_gap(f,a)>float(q.r)+0.39:
			continue
		var id := f.get_instance_id()
		var last: Dictionary = steps.get(id,{})
		if not last.is_empty() and age-float(last.t)<float(cfg.step_s):
			continue
		for foot: Vector3 in Growth.feet(f):
			if absf(foot.y-a.y)>0.54 or (foot-a).slide(UP).length()>float(q.r) or not sees(a+UP*0.12,foot+UP*0.1):
				continue
			if not last.is_empty() and (f.torso.global_position-last.center).slide(UP).length()<float(cfg.step_m):
				continue
			var p := leg(f)
			if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
				continue
			if not struck.has(id) and not _impact(f,p,p.global_position,p.global_position-a,q.k,false):
				break
			steps[id] = {"t":age,"center":f.torso.global_position}
			patina.flash(foot+UP*0.06)
			note("sparks",id)
			if Brass.Arc.wet(self,f) or home.soaked(foot):
				note("damp",p)
				break
			# A first hot shoe snaps up. No freeze, camera or input change.
			if last.is_empty() and mobile(f) and not p.freeze and p!=f.torso and p!=f.head:
				var dv := clampf(float(cfg.skip_mps)-p.linear_velocity.y,0.0,float(cfg.skip_mps))
				p.apply_central_impulse(UP*(p.mass*dv))
				note("hop",p)
			patina.ignite(f,p,p.global_position,float(cfg.spark_chance))
			break


func pyrite_blow(at: Vector3,r: float,energy: float) -> void:
	if energy<=0.0 or age-last_clink<0.083 or spec.form=="imbue":
		return
	for q: Dictionary in fields:
		var a: Vector3 = q.at
		if absf(at.y-a.y)<=r+0.22 and (at-a).slide(UP).length()<=float(q.r) and sees(a+UP*0.11,at+UP*0.11):
			last_clink = age
			patina.flash(at+UP*0.08)
			note("scrape",at)
			return


func pyrite_sinks() -> Array:
	var out := []
	if retired or spec.form=="imbue":
		return out
	for q: Dictionary in fields:
		var a: Vector3 = q.at+UP*0.092
		out.append({"at":a,"f":null,"kind":"pyrite","r":0.128})
		if spec.form in ["wall","raise"] and sees(a,a+UP*1.28):
			out.append({"at":a+UP*1.28,"f":null,"kind":"pyrite","r":0.374})
		elif spec.form=="nova":
			for i in 8:
				var b := a+flat_aim().rotated(UP,i*PI/4.0)*float(q.r)*0.76
				if sees(a,b):
					out.append({"at":b,"f":null,"kind":"pyrite","r":0.158})
	return out


func electrodes() -> Array:
	return pyrite_sinks()


func strikes_stone(_p: SolidPieces.Piece) -> bool:
	return false


func ground_link(e: Dictionary,_a: Vector3,_at: Vector3) -> void:
	patina.flash(e.at)
	note("sank",e.at)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if exposed or retired:
		return
	for q: Dictionary in fields:
		for pt: Vector3 in [q.at]+q.images:
			var tip := pt+UP*0.14
			var near := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(tip,a,b)
			if near.distance_to(tip)<=width+float(q.r) and sees(near,tip):
				exposed = true
				for tile: Dictionary in fields:
					tile.images.clear()
				note("revealed",pt)
				return


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func travel(_dt: float) -> void:
	patina.tick()


func extra() -> bool:
	return not patina.claims.is_empty()


func counter(at: Vector3,r: float) -> void:
	patina.revert(at,r)


func clear_all() -> void:
	patina.clear()
	steps.clear()


func _facet(out: Array,at: Vector3,r: float,t: float) -> void:
	var axis := flat_aim()
	var lift := 1.0-exp(-t*15.0) if not quiet else 1.0
	var rise := 1.49*lift if spec.form in ["wall","raise"] else 0.0
	for i: int in (12 if spec.form=="nova" else 6):
		var d := axis.rotated(UP,PI*i/(6.0 if spec.form=="nova" else 3.0))
		var x := d.cross(UP)
		var h := rise*(1.0 if i%2 else 0.61)
		var root := at+UP*0.054+d*r*(0.53 if spec.form=="nova" else 0.05)
		var mid := at+d*r*0.59+UP*(0.071+h*0.58)
		var cap := at+d*r*0.83+UP*(0.121+h)
		Etch.line(out,root,mid+x*0.15,0.077,Brass.ORE,0.39)
		Etch.line(out,mid+x*0.15,cap,0.088,Brass.BRASS,0.65)
		Etch.line(out,cap,mid-x*0.138,0.048,Brass.EDGE,0.98)
		out.append(VoxelShape.cube(mid,0.201*lift,Brass.BRASS,0.4))
		out.append(VoxelShape.cube(cap+UP*(0.056+0.022*sin(t*4.7+i)),0.102,Brass.GLASS if i%3 else Brass.EDGE,1.17))
	if rise>0.0:
		Etch.line(out,at,at+UP*rise,0.173,Brass.ORE,0.47)
		out.append(VoxelShape.cube(at+UP*rise,0.236,Brass.EDGE,1.15))


func paint(out: Array) -> void:
	const Filament := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not jet.is_empty():
		var tip_: Vector3 = jet.from+UP*0.0
		var end_: Vector3 = jet.to+UP*0.0
		for link: int in 9:
			Filament.line(out,tip_.lerp(end_,link/9.0),tip_.lerp(end_,(link+1)/9.0),0.083,Color("ffd782"),1.18)
	# Unopened marks and held beams retain their flight cues.
	if fields.is_empty() or not jet.is_empty() or not trap.is_empty() or coat>0.0:
		Etch.paint(self,out)
	for q: Dictionary in fields:
		if spec.form!="imbue":
			for center: Vector3 in [q.at]+q.images:
				_facet(out,center,float(q.r),0.28 if quiet else age-float(q.t))
	if coat>0.0 and is_instance_valid(source.torso):
		for j in 7:
			var n := flat_aim().rotated(UP,TAU*j/7.0)
			out.append(VoxelShape.cube(source.torso.global_position+n*0.37,0.117,Brass.EDGE,0.75))
	patina.paint(out)
