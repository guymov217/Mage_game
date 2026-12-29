extends "res://scripts/duel/pairs/living_scale.gd"
## The wound itself never leaves the VoxelPart. A moving layer covers
## the missing surface while an exact copy retains the wound and limp.
const Echo := preload("res://scripts/duel/pairs/cast_echo.gd")
const Vein := preload("res://scripts/duel/pairs/wing_etch.gd")
const Herb := [Color("225e50"),Color("96ed98"),Color("e1bbff"),Color("fee7b3")]
var echoes := {}


func palette() -> Array:
	return Herb


func _veil(f: Fighter,prone := Vector3.INF) -> void:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or echoes.has(f.get_instance_id()):
		return
	var a := f.torso.global_position
	var side := flat_aim().cross(UP)*float(cfg.step_m)
	var at := Vector3.INF
	if prone.is_finite():
		at = prone+UP*0.27
	else:
		for j: int in [0,3,1,4,2,5]:
			var goal := a+side.rotated(UP,j*PI/3.0)
			if sees(a,goal) and ground(goal).is_finite():
				at = goal
				break
	if not at.is_finite() or not sees(a,at):
		return
	var span := float(cfg.veil_s)*Tuning.f("combo.payload_share")
	var image := Echo.new()
	if not Echo.offer(self,f,at,span,image,prone.is_finite()):
		image.free()
		return
	var q: Dictionary = echoes[f.get_instance_id()]
	q["prone"] = prone.is_finite()
	q["offset"] = at-a
	q["covered"] = {}
	q["mask"] = []
	q["sample"] = age
	if q.prone:
		image.global_basis = Basis(flat_aim(),PI*0.49)
	_sample(q)
	note("swapped",q.id)


func _sample(q: Dictionary) -> void:
	q.sample = age+0.16
	q.mask.clear()
	for p: VoxelPart in q.f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.colors.is_empty():
			continue
		# Pause visibility alone. Particle emission, clotting, bleeding
		# and all of the original damage data continue untouched.
		for mark: Dictionary in p.drips+p.spurts:
			var emitter: Node3D = mark.get("node")
			if is_instance_valid(emitter) and emitter.visible:
				q.covered[emitter.get_instance_id()] = weakref(emitter)
				emitter.hide()
		if q.mask.size()>=int(cfg.limit):
			continue
		if p.alive_count==p.colors.size() and p.heat.is_empty() and p.runs.is_empty():
			continue
		var cells := {}
		for i: int in p.dead_voxels():
			cells[i] = true
			if cells.size()>=96:
				break
		for key: Variant in p.heat:
			if key is int:
				cells[key] = true
			if cells.size()>=144:
				break
		for trail: Dictionary in p.runs:
			for i: int in p.voxels_within(trail.lp,p.vf*p.part_scale*2.4,22):
				cells[i] = true
		for i: int in cells:
			if i<0 or i>=p.colors.size() or q.mask.size()>=int(cfg.limit):
				break
			var ink := p.colors[i]
			# Sample clean adjacent pigment for a charred or stained cell.
			for seed_: int in [1,-1,5,-5,13,-13]:
				var j := i+seed_
				if j>=0 and j<p.colors.size() and p.alive[j]!=0 and not cells.has(j) and not p.heat.has(j):
					ink = p.colors[j]
					break
			q.mask.append({"p":p,"i":i,"c":ink.lerp(Herb[1],0.18)})


func _strip(q: Dictionary) -> void:
	for ref: WeakRef in q.covered.values():
		var emitter: Node3D = ref.get_ref()
		if is_instance_valid(emitter):
			emitter.show()
	q.covered.clear()
	Echo.strip(self,q)


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return Echo.draw_aim(self,f,origin)


func received(f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void:
	if spec.form not in ["raise","imbue"]:
		_veil(f)


func aid(f: Fighter,_p: VoxelPart,_flat: Vector3) -> void:
	_veil(f)


func setup_site(q: Dictionary) -> void:
	if spec.form=="raise":
		_veil(source,q.at)


func imbue() -> void:
	super()
	_veil(source)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if is_instance_valid(jet.hit.get("fighter")):
		_impact(jet.hit.fighter,jet.hit.part,jet.to,jet.dir,0.84,false)
	if age<beam_due:
		return
	beam_due = age+float(cfg.read_s)
	for f: Fighter in Growth.bodies():
		if f==source or not Suture.friendly(self,f) or not is_instance_valid(f.torso):
			continue
		var at := f.torso.global_position
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to))<float(cfg.beam_width) and sees(jet.from,at):
			_impact(f,f.torso,at,jet.dir,0.0,false)


func _sweep(q: Dictionary) -> void:
	super(q)
	if spec.form not in ["wall","nova","rune"]:
		return
	var a: Vector3 = q.at+UP*0.91
	for f: Fighter in Growth.bodies():
		if f==source or not Suture.friendly(self,f) or not is_instance_valid(f.torso):
			continue
		var b := f.torso.global_position
		if flat_gap(f,q.at)<=float(q.r) and absf(b.y-a.y)<1.4 and sees(a,b):
			_impact(f,f.torso,b,b-a,0.0,false)


func _stepper() -> void:
	super()
	if trap.is_empty() or age<float(trap.arm):
		return
	for f: Fighter in Growth.bodies():
		if f!=source and Suture.friendly(self,f) and not f.in_air() and is_instance_valid(f.torso) and flat_gap(f,trap.at)<=float(trap.r) and sees(trap.at+UP*0.17,f.torso.global_position):
			_veil(f)
			note("sprung",f)
			trap.clear()
			return


func upkeep(_dt: float) -> void:
	for q: Dictionary in echoes.values():
		if not Echo.live(self,q) or spec.form=="imbue" and coat<=0.0 or spec.form=="beam" and held<0.0:
			_strip(q)
			continue
		if not q.prone:
			var a: Vector3 = q.f.torso.global_position
			var bob := 0.0 if quiet else sin(age*6.1)
			var pos: Vector3 = a+q.offset+flat_aim()*bob*0.17-UP*absf(bob)*0.12
			if not sees(a,pos) or not sees(q.at,pos) or not ground(pos).is_finite():
				_strip(q)
				continue
			q.at = pos
			q.image.global_position = pos
			q.image.global_basis = Basis(flat_aim(),bob*0.09)
		if age>=float(q.sample):
			_sample(q)
		if spec.form=="beam" and held>=0.0:
			q.end = maxf(q.end,age+0.17)
		q.image.track(float(q.end)-age)


func flame(at: Vector3,r: float) -> void:
	disperse(at,r)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	for q: Dictionary in echoes.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			_strip(q)
			continue
		for pt: Vector3 in [q.at,q.f.torso.global_position]:
			var close := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
			if skin==q.f or close.distance_to(pt)<r+0.63 and sees(close,pt):
				_strip(q)
				note("revealed",q.id)
				break


func extra() -> bool:
	return not echoes.is_empty()


func stop_all() -> void:
	for q: Dictionary in echoes.values():
		_strip(q)


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var stem_a: Vector3 = jet.from
		var stem_b: Vector3 = jet.to
		for link: int in 9:
			Vein.line(out,stem_a.lerp(stem_b,link/9.0),stem_a.lerp(stem_b,(link+1)/9.0),0.083,Herb[1],1.13)
	var t := 0.0 if quiet else age
	for q: Dictionary in echoes.values():
		if not Echo.live(self,q):
			continue
		for cell: Dictionary in q.mask:
			var part: VoxelPart = cell.p
			if is_instance_valid(part) and not part.missing and not part.severed and cell.i<part.colors.size():
				out.append(VoxelShape.cube(part.to_global(part.local_of(cell.i)),part.vf*part.part_scale*1.18,cell.c,0.11))
		for p: VoxelPart in Suture.wounds(q.f):
			var a: Vector3 = q.at+q.image.global_basis*(p.global_position-q.f.torso.global_position)
			var drip := a+flat_aim().cross(UP)*p.half_ext.x
			for j in 4:
				var u := fposmod(t*1.74+j*0.25,1.0)
				out.append(VoxelShape.cube(drip-UP*minf(0.39,a.y)*u,0.049-0.022*u,Color("b34b65"),0.13))
		var v: Vector3 = q.at
		for i in 8:
			var j := flat_aim().rotated(UP,i*TAU/8.0)
			var x := v+j*0.39
			var u := fposmod(t*0.56+i/8.0,1.0)
			Stencil.Line.line(out,x+UP*(0.51*u-0.19),x+UP*(0.69*u+0.01),0.038,Herb[2],0.66)
