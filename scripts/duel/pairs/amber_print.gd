extends "res://scripts/duel/pairs/amber_contact.gd"
## A clock flash leaves a historical silhouette. Ordinary light exposes
## shadow and false bodies. Never blind, follow, freeze or copy a target.
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const DAWN := Color("fffbe0")
const WAX := Color("d9883d")
var faces := []
var lit := {}
var scan_at := 0.0


func release_look() -> Dictionary:
	return {"chunks":[WAX,HONEY],"light":DAWN,"sparks":[PEARL,DAWN],"n":14}


func _pocket(a: Vector3,b: Vector3) -> Dictionary:
	var q := super(a,b)
	if not q.is_empty():
		q["shade"] = false
		q["subjects"] = {}
		q["shone"] = false
	return q


func _flash(q: Dictionary) -> void:
	q.shone = true
	var hub: Vector3 = q.a.lerp(q.b,0.5)
	if q.a!=q.b:
		Contacts.light(self,q.a,q.b)
	for i in 9:
		var d := flat_aim().rotated(UP,TAU*i/9.0)
		var end: Vector3 = hub+d*float(q.r)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hub,end,MASK))
		if not hit.is_empty():
			end = hit.position-d*0.036
		Contacts.light(self,hub,end)
	note("flash",hub)


func _expose(q: Dictionary,f: Fighter) -> void:
	var id := f.get_instance_id()
	if q.subjects.has(id) or faces.size()>=int(cfg.frames):
		return
	var spot := f.torso.global_position
	var mid := closest(q,spot)
	if spot.distance_to(mid)>float(q.r) or not sees(mid,spot):
		return
	q.subjects[id] = true
	if not mid.is_equal_approx(spot):
		Contacts.light(self,mid,spot,f)
	var parts := []
	for p: VoxelPart in f.parts:
		if _live(p) and not p.freeze and sees(mid,p.global_position):
			parts.append({"at":p.global_position,"extent":p.half_ext,"axis":p.global_basis.y.normalized()})
			if parts.size()>=int(cfg.bones):
				break
	if parts.is_empty():
		return
	var target := _allowed(f) and (spec.form!="imbue" or sender==id)
	if target:
		Reveal.mark(self,f)
		lit[id] = f
		note("revealed",id)
	faces.append({"at":spot,"zone":q.id,"f":id,"target":target,"parts":parts,"end":q.end,"born":age})
	note("printed",spot)


func _prune() -> void:
	var keep := {}
	for q: Dictionary in pockets:
		if not q.shade and age<float(q.end):
			keep[q.id] = true
	faces = faces.filter(func(item):return keep.has(item.zone))
	for id: int in lit.keys():
		if not faces.any(func(item):return item.f==id and item.target):
			if is_instance_valid(lit[id]):
				Reveal.clear(self,lit[id])
			lit.erase(id)


func advance(dt: float) -> void:
	super(dt)
	_prune()
	if age<scan_at:
		return
	scan_at = age+float(cfg.scan_s)
	for q: Dictionary in pockets:
		if q.shade:
			continue
		if not q.shone:
			_flash(q)
		for f: Fighter in Growth.bodies():
			if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not court.is_ancestor_of(f.torso) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
				continue
			_expose(q,f)


func shade(at: Vector3,r: float) -> void:
	for q: Dictionary in pockets:
		var mid := closest(q,at)
		if not q.shade and mid.distance_to(at)<=float(q.r)+r and sees(mid,at):
			q.shade = true
			note("dimmed",mid)
	_prune()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="shadow":
		shade(at,r)
	super(school,at,r,energy,from)
	if school=="chaos":
		_prune()


func clear_objects() -> void:
	for f: Fighter in lit.values():
		if is_instance_valid(f):
			Reveal.clear(self,f)
	lit.clear()
	faces.clear()
	super()


func picture(out: Array,t: float) -> void:
	# Corner marks frame the area in which a silhouette can be imprinted.
	if spec.form=="wall" and not retired:
		var across := flat_aim().cross(UP)
		for site: Dictionary in sites:
			var focus: Vector3 = site.at+UP*1.17
			var reach := 0.485+0.026*sin(t*3.7)
			for side: float in [-1.0,1.0]:
				for lift: float in [-1.0,1.0]:
					var edge := focus+across*side*reach+UP*lift*0.94
					Ink.line(out,edge,edge-across*side*0.39,0.153,DAWN,0.95)
					Ink.line(out,edge,edge-UP*lift*0.48,0.129,WAX,0.63)
				var glint := focus+UP*0.62
				Ink.line(out,glint,glint+(across+UP)*side*0.245,0.083,DAWN,0.83)
				Ink.line(out,glint,glint+(across-UP)*side*0.245,0.083,DAWN,0.83)
	for item: Dictionary in faces:
		var k := clampf((float(item.end)-age)/0.37,0.08,1.0)
		for p: Dictionary in item.parts:
			var half: Vector3 = p.extent
			var axis: Vector3 = p.axis
			var at: Vector3 = p.at
			var d := axis*clampf(half.y,0.049,0.39)
			Ink.line(out,at-d,at+d,clampf(half.x*0.86,0.044,0.16),HONEY,0.77*k)
			out.append(VoxelShape.cube(at+d,0.073,DAWN,1.19*k))
		var edge := flat_aim().cross(UP)
		for i in 4:
			var a: Vector3 = item.at+edge*(0.48 if i%2 else -0.48)+UP*(0.56 if i<2 else -0.56)
			Ink.line(out,a,a+edge*(0.14 if i%2==0 else -0.14),0.053,DAWN,1.08*k)
			Ink.line(out,a,a+UP*(-0.13 if i<2 else 0.13),0.056,WAX,0.8*k)
	for q: Dictionary in pockets:
		if q.shade:
			continue
		var mid: Vector3 = q.a.lerp(q.b,0.5)
		for j in 6:
			var ray_ := flat_aim().rotated(UP,t*0.54+j*TAU/6.0)
			var point: Vector3 = mid+ray_*float(q.r)*0.78
			Ink.line(out,point,point+UP*0.17,0.064,DAWN,1.09)
