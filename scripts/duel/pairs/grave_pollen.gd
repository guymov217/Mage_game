extends "res://scripts/duel/pairs/corpse_garden.gd"
## Necromancy then Nature. Every eligible body in a paid patch can
## bloom. Their clouds share one budget and one tick clock per victim.
var flowers := []
var spent_sites := []


func _burst_at(at: Vector3,r: float) -> bool:
	var found := false
	for seen: Vector3 in spent_sites:
		if seen.distance_to(at)<=float(cfg.haze_m):
			found = true
			break
	for token: Dictionary in stock_along(at,at,r):
		var origin: Vector3 = token.at
		if Fingers.buried(self,origin) or not Fingers.spend(token):
			continue
		var palm := ground(origin+UP*0.12)
		if not palm.is_finite():
			palm = origin
		var fog := _puff(palm+UP*0.91,float(cfg.haze_m),float(cfg.bloom_s))
		flowers.append({"at":palm,"part":token.part,"fog":fog,"born":age,"end":fog.end})
		spent_sites.append(palm)
		note("blossom",token.part)
		note("count",flowers.size())
		cue("root_burst",palm)
		found = true
	return found


func _picture(t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	Anatomy.bone(out,Vector3.FORWARD*0.58,Vector3.BACK*0.51,0.118)
	for i in 15:
		var d := UP.rotated(Vector3.FORWARD,i*0.94+(0.0 if quiet else t*3.9))
		var p := Vector3.BACK*(i*0.051-0.25)+d*(0.09+i*0.009)
		out.append(VoxelShape.cube(p,0.093,VIOLET if i%3 else LIME,0.44))
	return out


func rider(f: Fighter,p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	var id := f.get_instance_id()
	note("seed",id)
	if spec.form=="imbue" and id==grabbed:
		_puff(face,float(cfg.haze_m)*0.71,float(cfg.bloom_s)*0.61,id)
		note("puffed",id)
		return
	var r := float(cfg.nova_m) if spec.form=="nova" else float(cfg.bone_m)
	var center := feet_point() if spec.form=="nova" else face
	if _burst_at(center,r):
		return
	var limb := leg(f) if spec.form in ["wall","nova","rune","raise"] else p
	if not is_instance_valid(limb) or f.in_air():
		return
	var spot := ground(limb.global_position)
	if spot.is_finite() and sees(spot+UP*0.09,limb.global_position) and _snare(f,limb,spot,float(cfg.root_s)):
		note("rooted",id)


func setup_site(q: Dictionary) -> void:
	if spec.form!="imbue":
		_burst_at(q.at,float(q.r) if spec.form in ["wall","nova"] else float(cfg.bone_m))


func on_surface(hit: Dictionary,_k: float) -> void:
	_burst_at(hit.at+hit.normal*0.094,float(cfg.bone_m))


func _end_flower(q: Dictionary,why: String) -> void:
	flowers.erase(q)
	spent_sites.erase(q.at)
	if q.fog in clouds:
		_clear_cloud(q.fog,why)
	note(why,q.at)


func grow(_dt: float) -> void:
	for q: Dictionary in flowers.duplicate():
		if age>=float(q.end) or Fingers.buried(self,q.at):
			_end_flower(q,"wilted")


func extra() -> bool:
	return not flowers.is_empty() or super()


func uproot() -> void:
	flowers.clear()
	spent_sites.clear()


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	if retired:
		return
	for q: Dictionary in flowers.duplicate():
		if q.at.distance_to(at)<=r+0.84:
			_end_flower(q,"burnt")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if retired:
		return
	for row: Dictionary in snares.duplicate():
		var tip: Vector3 = row.at+UP*0.24
		var p := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(tip,a,b)
		if p.distance_to(tip)<r+0.36:
			_release(row,"cut")
			note("pruned",tip)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school!="life":
		return
	for q: Dictionary in flowers.duplicate():
		if q.at.distance_to(at)<=r+0.74:
			_end_flower(q,"dust")
	for q: Dictionary in clouds.duplicate():
		if Bank.overlap(self,q,at,r):
			_clear_cloud(q,"dust")


func obscures(a: Vector3,b: Vector3) -> bool:
	for q: Dictionary in clouds:
		var p := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if Bank.overlap(self,q,p,0.0):
			return true
	return false


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in clouds:
		if Bank.overlap(self,q,at,0.27):
			return q.at
	return super(at)


func _site_art(out: Array,at: Vector3,r: float,t: float,primed: bool) -> void:
	var width := 0.42 if spec.form=="wall" else minf(r*0.66,1.68)
	var side := flat_aim().cross(UP)
	for i in 3:
		var d := side.rotated(UP,(i-1)*0.67)
		var root := at+d*width*(i-1)+UP*0.051
		var k := 0.24 if primed else (1.32 if spec.form=="wall" else 0.49)
		var knot := root+UP*k*(0.77+0.14*i)+d*0.19
		Anatomy.bone(out,root,knot,0.084,MOSS)
		head(out,knot,0.28 if primed else 0.67,0.63+0.18*sin(t*2.46+i),PETAL,false)


func _extras(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in flowers:
		var k := smoothstep(0.0,0.28,age-float(q.born))
		for i in 3:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/3.0)
			var root: Vector3 = q.at+UP*0.09
			var knee := root+(d*0.29+UP*0.49)*k
			var tip := knee+(UP*(0.41+0.13*i)+d*0.18)*k
			Anatomy.bone(out,root,knee,0.108)
			Anatomy.bone(out,knee,tip,0.087,MOSS)
			head(out,tip,0.82*k,0.21+0.19*sin(t*2.39+i),VIOLET,false)
