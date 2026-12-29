extends "res://scripts/duel/pairs/door_cast.gd"
## Space before Size. Only the component along a real, fixed exit
## changes. The cross-step, gravity, camera and pen are independent.
const KEY := &"ord_warp_weft"
const Stitch := preload("res://scripts/duel/pairs/wing_etch.gd")
const Gauge := preload("res://scripts/duel/pairs/measure_body.gd")
var exits := Gauge.Contacts.new()
var claims := {}
var reverse := false
var quiet := false


func start() -> void:
	court.hits.landed.connect(_read_exit)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	if ev.result!=null and ev.result.glyphs.size()>1:
		reverse = ev.result.glyphs[1].polarity==RecognitionResult.Polarity.REVERSED
	super()


func exit_vector(at: Vector3) -> Vector3:
	var side := flat_aim().cross(UP).normalized()
	if side.dot(at)>0:
		side = -side
	if spec.form=="burst":
		side = side.rotated(UP,[0.0,0.88,-0.88][_count%3])
	var delta := side*float(cfg.offset_m)+UP*0.97
	if not Mouth.clear(self,at,at+delta,0.31):
		delta = -side*float(cfg.offset_m)+UP*0.97
	return delta


func unfold(q: Dictionary) -> void:
	q.end = age+float(cfg.stretch_s)*Tuning.f("combo.payload_share")
	q["back"] = reverse
	q["radius"] = Tuning.f("combo.stretch.radius_m")
	_sample_exit(q)
	note("opened",q.exit)


## A tall creature may stand in the field while its centre is above it.
## Keep the contact on the struck body as it moves away from the fixed exit.
func _inside(q: Dictionary, f: Fighter, contact: Dictionary = {}) -> bool:
	if not is_instance_valid(f.torso) or age>=float(q.end):
		return false
	var mid := f.torso.global_position
	if f is Creature and not contact.is_empty():
		var limb: VoxelPart = contact.part
		if not is_instance_valid(limb) or limb.fighter != f or limb.severed or limb.missing or limb.freeze:
			return false
		mid = limb.to_global(contact.local_point)
	return _in_field(q, mid)


func _in_field(q: Dictionary, mid: Vector3) -> bool:
	var dist := (mid - (q.exit as Vector3)).slide(UP).length()
	return dist<float(q.radius) and absf(mid.y-float(q.exit.y))<1.83 and sees(q.exit,mid)


func _sample_exit(q: Dictionary) -> void:
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or age>=float(q.end) or flat_gap(f,q.at)>float(q.r):
			continue
		var p: VoxelPart
		var point: Vector3
		if f is Creature:
			# A bounding box can cover empty air between roots or wings.
			# Measure the same cylinder against a live, posed cell.
			var beast := f as Creature
			var cell := beast._nearest(q.exit)
			if cell.x < 0:
				continue
			point = beast.cell_world(cell)
			if not _in_field(q, point):
				continue
			p = beast.body_for(beast._section(cell))
		else:
			if not _inside(q,f):
				continue
			p = brushes(f,q.exit,float(q.radius)+0.53)
			if is_instance_valid(p):
				point = p.to_global(p.to_local(q.exit).clamp(-p.half_ext,p.half_ext))
		if not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.freeze:
			continue
		if not sees(q.exit,point) or Mouth.guarded(self,f,q.gate,point,"space"):
			continue
		var v := (point-(q.exit as Vector3)).normalized()
		if v.is_zero_approx():
			v = q.dir
		var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
		var h := blow(f,p,point,v,budget*float(cfg.hit_k)*float(q.k),"space")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(float(q.k)))
		h.set_meta(&"gauge_body",true)
		exits.watch(h, f, p, cells, self, {"at":h.point, "v":v, "field":q})


func _read_exit(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if not retired and is_instance_valid(source) and exits.read(h, f, p, result) and not f is Creature:
		_finish_exits()


func _finish_exits() -> void:
	for hit: Dictionary in exits.take(self):
		var f: Fighter = hit.f
		var q: Dictionary = hit.field
		if not eligible(f,q.single) or f.untouchable or not Gauge.hostile(self, f):
			continue
		var part: VoxelPart = hit.p
		if hit.has("arrival"):
			var stamp: Dictionary = hit.h.get_meta(&"forge_arrival", {})
			part = stamp.get("receiver")
		if not is_instance_valid(part) or part.fighter != f or part.missing or part.severed or part.freeze or part.stone:
			continue
		var id := f.get_instance_id()
		var anchor := {"part":part, "local_point":part.to_local(hit.at)} if f is Creature else {}
		if not f.has_meta(KEY) and not f.torso.freeze and q in fields and _inside(q,f,anchor):
			var span := control(f,float(q.end)-age)
			if span>0.0:
				claims[id] = {"id":id,"f":f,"q":q,"end":age+span,"anchor":anchor}
				f.set_meta(KEY,self)
				note("scaled_lane",id)
		var flat := (hit.v as Vector3).slide(UP).normalized()
		var push := float(cfg.push_mps)/maxf(0.1,Tuning.f("knockback.gain_hit"))
		pay_off_at(f,flat if not flat.is_zero_approx() else q.dir,push,Lip.mark(false),"space",part,hit.at)
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read:
		_sample_exit(q)


func stride(f: Fighter,v: Vector3) -> Vector3:
	if retired or not claims.has(f.get_instance_id()):
		return v
	var c: Dictionary = claims[f.get_instance_id()]
	var q: Dictionary = c.q
	if age>=float(c.end) or not _inside(q,f,c.anchor) or DuelDodge.passing(f) or Knockback.guarded(f):
		return v
	var axis := (f.torso.global_position-(q.exit as Vector3)).slide(UP).normalized()
	var along := v.dot(axis)
	var toward := along<0.0
	var k := Tuning.f("size.payload_step_up" if toward!=bool(q.back) else "size.payload_step_down")
	return v+axis*along*(k-1.0)


func _leave(c: Dictionary) -> void:
	if is_instance_valid(c.f) and c.f.has_meta(KEY) and c.f.get_meta(KEY)==self:
		c.f.remove_meta(KEY)
	claims.erase(c.id)
	note("loose",c.id)


func after(_dt: float) -> void:
	_finish_exits()
	for c: Dictionary in claims.values():
		if not is_instance_valid(c.f) or not eligible(c.f) or age>=float(c.end) or not _inside(c.q,c.f,c.anchor):
			_leave(c)


func closed(q: Dictionary) -> void:
	for c: Dictionary in claims.values():
		if c.q==q:
			_leave(c)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="size":
		return
	for q: Dictionary in fields:
		if near_door(q,at,r) and not q.get("countered",false):
			q.back = not q.back
			q["countered"] = true
			note("switched",q.exit)


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_read_exit):
		court.hits.landed.disconnect(_read_exit)
	exits.waiting.clear()
	for c: Dictionary in claims.values():
		_leave(c)
	super()


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	if not jet.is_empty():
		# Light the stitch through the moving exit marks, with evenly spaced knots.
		var count := clampi(ceili(jet.from.distance_to(jet.to)/0.091),12,164)
		for i in count:
			var u := (i+0.5)/float(count)
			var knot := fposmod(u*6.0-t*1.27,1.0)<0.18
			var p: Vector3 = jet.from.lerp(jet.to,u)
			out.append(VoxelShape.cube(p,0.124 if knot else 0.096,Color("ffe7ae") if knot else Lip.JADE,1.14))
	for q: Dictionary in fields+marks:
		var back := bool(q.get("back",reverse))
		var ink := Color("ff8c61") if not back else Color("f281b4")
		var d: Vector3 = q.dir
		var side := d.cross(UP)
		var a: Vector3 = q.exit
		var n := 5 if q.gate.passes==0 else 7
		# Four adjacent entrances each show one moving pair of chevrons while the beam is held.
		# The complete ground pattern returns on release. Gate size and timing never change.
		var live := not jet.is_empty()
		if live:
			n = 2
		var low := float(q.at.y)+0.082
		if q.has("back"):
			Lip.lip(out,a,d,0.58,t,1.0)
		for j in n:
			var phase := (j+fposmod(t*0.83,1.0))/float(n)
			var u := phase if back else 1.0-phase
			var p := a+d*lerpf(0.37,3.33,u*u)
			p.y = low
			for k: int in [-1,1]:
				var b := p+side*k*(0.21+0.085*u if live else 0.34+0.48*u)
				Stitch.line(out,b,p+d*(0.18 if back else -0.18),0.064,ink,0.73)
				out.append(VoxelShape.cube(b+UP*0.041,0.076,Lip.JADE,0.81))
		if out.size()>920:
			break
