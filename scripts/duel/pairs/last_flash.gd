extends "res://scripts/duel/pairs/false_lens.gd"
## One flash per true contact. The reveal reaches nearby decoys,
## while only the struck observer can lose sight. No camera kick.
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
var flares := []
var shade_at := []
var seen := {}


func start() -> void:
	ink = Color("ffcf79")
	spare = Color("c491ff")
	super()


func _obscured(point: Vector3) -> bool:
	for s: Dictionary in shade_at:
		if age<float(s.end) and point.distance_to(s.at)<float(s.r) and sees(s.at,point):
			return true
	return false


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or _touched.has(f.get_instance_id()):
		return false
	var spot := Sight.point(f)
	seen[f.get_instance_id()] = {"at":spot,"dark":_obscured(spot) or _obscured(at)}
	return super(f,p,at,d,k)


func deliver(f: Fighter,_p: VoxelPart) -> void:
	var id := f.get_instance_id()
	if retired or not seen.has(id):
		return
	var hit: Dictionary = seen[id]
	seen.erase(id)
	var a: Vector3 = hit.at
	if not a.is_finite() or hit.dark or _obscured(a):
		note("darkened",id)
		return
	var r := float(cfg.flash_m)
	_expose()
	# A short nonzero segment keeps optical probes well-defined even
	# when a rising mark places the flash exactly at an actor's eye.
	for c: Node in home._alive():
		if c==self or c.retired or not c.has_method("lit_segment"):
			continue
		if c.spec!=null and (c.spec.subject=="illusion" or c.spec.payload=="illusion"):
			c.lit_segment(a-UP*0.037,a+UP*0.037,r,f)
	var duration := float(cfg.flash_s)*Tuning.f("combo.payload_share")*clampf(spec.power,0.72,1.04)
	if Flash.flash(self,a,r,duration,1.0,false,f)==0:
		note("averted",id)
	flares.append({"at":a,"born":age})
	note("flared",id)
	cue("prism_ray",a)


func shade(at: Vector3,r: float) -> void:
	if retired:
		return
	shade_at.append({"at":at,"r":r+0.19,"end":age+float(cfg.shade_s)})
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(p.pos,at):
			p.state = SolidPieces.GONE
			note("swallowed",at)
	for q: Dictionary in flares.duplicate():
		if at.distance_to(q.at)<r+0.18 and sees(at,q.at):
			flares.erase(q)


func advance(dt: float) -> void:
	super(dt)
	shade_at = shade_at.filter(func(q):return age<float(q.end))
	flares = flares.filter(func(q):return age<float(q.born)+0.38)


func active() -> bool:
	return super() or not flares.is_empty()


func clear_objects() -> void:
	flares.clear()
	shade_at.clear()
	seen.clear()
	super()


func _panel(out: Array,a: Vector3,high: bool,t: float) -> void:
	if spec.form!="wall":
		super(out,a,high,t)
		return
	# Each real or reflected station carries the same suspended sun.
	var d := flat_aim()
	var side := d.cross(UP)
	var hub := a+UP*(1.27+0.036*sin(t*2.91))
	Etch.line(out,a,hub-UP*0.58,0.048,spare,0.65)
	for i in 8:
		var spoke := side.rotated(d,TAU*i/8.0)
		var reach := 0.67 if i==2 or i==6 else (0.39 if i%2==0 else 0.31)
		var tip := hub+spoke*reach
		Etch.line(out,hub+spoke*0.14,tip,0.066,Snowglass if i%2==0 else ink,1.12)
		out.append(VoxelShape.cube(tip,0.091,ink,1.21))
	_orb(out,hub,d,1.0)


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var length := 0.59*scale_
	Etch.line(out,a-d*length,a+d*0.26,0.074*scale_,Snowglass,1.35)
	for i in 5:
		var x := side.rotated(d,i*TAU/5.0)*0.16*scale_
		Etch.line(out,a+d*0.26,a+x,0.055*scale_,ink,1.06)
		Etch.line(out,a+x,a-d*length,0.043*scale_,spare,0.98)


func picture(out: Array,t: float) -> void:
	super(out,t)
	for item: Dictionary in flares:
		var u := clampf((age-float(item.born))/0.38,0.0,1.0)
		for j in 13:
			var axis := flat_aim().cross(UP).rotated(flat_aim(),j*TAU/13.0)
			var a: Vector3 = item.at+axis*(0.08+0.38*u)
			var b := a+axis*(0.63 if j%2 else 0.41)*(1.0-u)
			Etch.line(out,a,b,0.067,Snowglass if j%2 else ink,1.11)
			out.append(VoxelShape.cube(b,0.081*(1.0-u)+0.013,spare,0.77))
