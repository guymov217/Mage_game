extends "res://scripts/duel/pairs/fourfold.gd"
## Painted jets have no wound, drip or particle emitter of their own.
## The actual cut stays in VoxelPart's normal healing and clotting path.
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
const PaintKey := &"ord_false_wound"
const VeinKey := &"ord_blood_paint"
const Wine := Color("7a1138")
const Rose := Color("ea2856")
const Coral := Color("ff845f")
var prior := {}
var portraits := {}


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or not _live(p) or _touched.has(f.get_instance_id()):
		return false
	var cuts := Stitch.wounds(f,at)
	prior[f.get_instance_id()] = cuts.front() if not cuts.is_empty() else null
	return super(f,p,at,d,k)


func deliver(f: Fighter,_p: VoxelPart) -> void:
	if not _allowed(f):
		return
	var id := f.get_instance_id()
	if portraits.has(id) or not last_real.has(id) or (f.has_meta(PaintKey) and is_instance_valid(f.get_meta(PaintKey))):
		return
	var v: VoxelPart = prior.get(id)
	if not Stitch._open(v) or v.fighter!=f or (v.has_meta(VeinKey) and is_instance_valid(v.get_meta(VeinKey))):
		v = null
	var span := Tuning.f("combo.illusion_blood.s")
	var q := {"f":f,"id":id,"until":age+span,"v":v,"marks":[],"spent":0.0,
		"k":clampf(float(last_real[id].k)*spec.power,0.0,1.0)*Tuning.f("combo.payload_share")}
	portraits[id] = q
	f.set_meta(PaintKey,self)
	if v!=null:
		v.set_meta(VeinKey,self)
		note("opened_vein",v.part_name)
	if opened or Reveal.marked(f):
		return
	var pools := []
	for p: VoxelPart in f.parts:
		if _live(p) and not Stitch._open(p) and p!=v:
			pools.append(p)
	if pools.is_empty():
		return
	for i: int in mini(3,offsets.size()):
		var p: VoxelPart = pools[(i*maxi(1,pools.size()/3))%pools.size()]
		var local := Vector3(p.half_ext.x*(i-1)*0.42,p.half_ext.y*(1-i)*0.36,-p.half_ext.z-0.022)
		q.marks.append({"p":p,"local":local,"index":i})
	note("painted",q.marks.size())


func _on(q: Dictionary) -> bool:
	return not retired and age<float(q.until) and is_instance_valid(q.f) and q.f.alive and q.f.has_meta(PaintKey) and q.f.get_meta(PaintKey)==self


func paint_flow(p: VoxelPart,bleed: float,artery: float) -> float:
	if not _live(p) or not is_instance_valid(p.fighter) or not p.has_meta(VeinKey) or p.get_meta(VeinKey)!=self:
		return 0.0
	var q: Dictionary = portraits.get(p.fighter.get_instance_id(),{})
	if q.is_empty() or not _on(q) or q.v!=p:
		return 0.0
	if bleed+artery<=0.0:
		_unhook(q)
		return 0.0
	if p.has_meta(&"razor_wet_until") and VoxelPart.clock()<float(p.get_meta(&"razor_wet_until")):
		return 0.0
	return minf(float(cfg.flow_cap),maxf(0.0,bleed+artery)*float(cfg.flow_k)*float(q.k))


func _unhook(q: Dictionary) -> void:
	if is_instance_valid(q.v) and q.v.has_meta(VeinKey) and q.v.get_meta(VeinKey)==self:
		q.v.remove_meta(VeinKey)
	q.v = null


func _release(q: Dictionary) -> void:
	_unhook(q)
	if is_instance_valid(q.f) and q.f.has_meta(PaintKey) and q.f.get_meta(PaintKey)==self:
		q.f.remove_meta(PaintKey)
	portraits.erase(q.id)


func take_stitch(f: Fighter,at: Vector3) -> bool:
	var q: Dictionary = portraits.get(f.get_instance_id(),{})
	if opened or q.is_empty() or not _on(q) or Reveal.marked(f):
		return false
	var nearest := float(cfg.stitch_m)
	# A heal aimed accurately at actual blood always wins a tie.
	for real: VoxelPart in Stitch.wounds(f):
		nearest = minf(nearest,real.global_position.distance_to(at))
	var chosen := {}
	for item: Dictionary in q.marks:
		var p: VoxelPart = item.p
		if not _live(p) or Stitch._open(p):
			continue
		var distance := p.to_global(item.local).distance_to(at)
		if distance<nearest:
			nearest = distance
			chosen = item
	if chosen.is_empty():
		return false
	q.marks.erase(chosen)
	note("wasted",chosen.p.part_name)
	cue("prism_split",chosen.p.to_global(chosen.local))
	return true


func _expose() -> void:
	super()
	for q: Dictionary in portraits.values():
		q.marks.clear()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if opened or retired:
		return
	for q: Dictionary in portraits.values():
		if not _on(q):
			continue
		if skin==q.f:
			_expose()
			return
		for mark: Dictionary in q.marks:
			if _live(mark.p) and _crosses(a,b,mark.p.to_global(mark.local),width+0.16):
				_expose()
				return


func advance(dt: float) -> void:
	super(dt)
	for q: Dictionary in portraits.values():
		if not _on(q):
			_release(q)
			continue
		if not Stitch._open(q.v):
			_unhook(q)
		if Reveal.marked(q.f):
			q.marks.clear()
		for item: Dictionary in q.marks.duplicate():
			if not _live(item.p) or Stitch._open(item.p):
				q.marks.erase(item)
		if q.marks.is_empty() and q.v==null:
			_release(q)


func active() -> bool:
	return super() or not portraits.is_empty()


func clear_objects() -> void:
	for q: Dictionary in portraits.values():
		_release(q)
	prior.clear()
	super()


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var x := d.cross(UP).normalized()
	if x.is_zero_approx():
		x = Vector3.RIGHT
	var t := 0.0 if quiet else age*5.1
	for i in 11:
		var r := scale_*sin(i*PI/11.0)
		var at := a+d*((2-i)*scale_*0.044)
		out.append(VoxelShape.cube(at,scale_*0.064+r*0.104,Wine,0.21))
		for side: int in [-1,1]:
			var off := x.rotated(d,t+i*0.14)*r*0.101*side
			out.append(VoxelShape.cube(at+off,0.072*scale_,Coral if i==3 else Rose,0.61))


func picture(out: Array,t: float) -> void:
	super(out,t)
	if opened:
		return
	for q: Dictionary in portraits.values():
		if not _on(q):
			continue
		for mark: Dictionary in q.marks:
			var p: VoxelPart = mark.p
			if not _live(p):
				continue
			var origin := p.to_global(mark.local)
			var axis := -p.global_basis.z.normalized()
			var side := p.global_basis.x.normalized()
			Etch.line(out,origin-side*0.061,origin+side*0.061,0.062,Wine,0.0)
			# A bright outward arc folds back into itself before the
			# floor. Only the genuine wound produces drips on stone.
			for i in 12:
				var u := i/11.0
				var pulse := 0.77+0.23*cos(t*8.9+float(mark.index))
				var a := origin+axis*u*0.186+UP*(0.158*sin(PI*u)*pulse-0.051*u)+side*(u-0.5)*0.039
				out.append(VoxelShape.cube(a,0.054-u*0.025,Coral if i==2 else Rose,0.32))
