extends "res://scripts/duel/pairs/amber_window.gd"
## One control, the pocket. The sound is a second moving hit with a
## vertical aperture. The front reads live height and cover on crossing.
const CYAN := Color("70f7f2")
const TIDE := Color("2372a8")
var waves := []
var broken := {}
var heard := {}
var rung := {}


func start() -> void:
	accent = CYAN
	paint_edge = TIDE
	super()


func _open(zone: Dictionary,at: Vector3,d: Vector3,k: float) -> void:
	rung[zone.id] = true
	if waves.size()>=int(cfg.wave_n):
		return
	var floor_ := ground(at)
	if floor_.is_finite():
		at.y = floor_.y+float(cfg.waist_m)
	for q: Dictionary in waves:
		if q.at.distance_to(at)<0.89:
			return
	waves.append({"zone":zone,"at":at,"dir":d,"r":0.0,"go":age+float(cfg.wait_s),"k":k,
		"end":maxf(float(cfg.roll_m),float(zone.r)+1.06),"scan":0.0,"rim":false})
	note("low_ring",at)
	cue("splinter_hum",at)


func prepare(_f: Fighter,_p: VoxelPart,_h: HitEvent,axis: Vector3,k: float,q: Dictionary) -> void:
	if spec.form=="nova":
		rung[q.id] = true
		return
	var from: Vector3 = q.a-axis*0.64
	_open(q,from if sees(q.a,from) else q.a,axis,k)


func _pass(q: Dictionary,old: float,now: float) -> void:
	var a: Vector3 = q.at
	for f: Fighter in others():
		if not _allowed(f) or heard.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var p := f.torso
		var d := (p.global_position-a).slide(UP)
		var gap := d.length()
		if gap<old-0.18 or gap>now+0.22:
			continue
		if f is Creature:
			p = brushes(f,a+d,float(cfg.rise_wave_m))
		if not _live(p) or absf(a.y-p.global_position.y)>float(cfg.rise_wave_m)+minf(0.12,p.half_ext.y):
			continue
		var pt := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		if not sees(a,pt):
			continue
		var way: Vector3 = d.normalized() if gap>0.08 else q.dir
		heard[f.get_instance_id()] = true
		if warded(f,way,pt,"sound"):
			continue
		var k := float(q.k)*Tuning.f("combo.payload_share")
		var h := blow(f,p,pt,way,budget*k*0.69,"sound")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.gouge_m)*sqrt(k))
		pay_off(f,way,float(cfg.thump_mps)*sqrt(k),Art.pay(false),"sound")
		note("concussion",f.get_instance_id())
		splash(pt,way+UP*0.52,10,2.36,0.069,[CYAN,TIDE,Art.HONEY],1.0)
	if now-float(q.scan)>0.275 or now>=float(q.end):
		_brittle(a,float(q.scan),now)
		q.scan = now


func _brittle(a: Vector3,inside: float,outside: float) -> void:
	if broken.size()>=int(cfg.shatter_n):
		return
	for wall: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(wall) or wall.is_queued_for_deletion() or wall.broken or wall.kind not in ["glass","ice","crystal"] or not court.is_ancestor_of(wall) or broken.has(wall.get_instance_id()):
			continue
		var box := Growth.box_of(wall)
		var pt := a.clamp(box.position,box.end)
		var r := a.distance_to(pt)
		if r<inside or r>outside or box.size[box.size.min_axis_index()]>0.35:
			continue
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,box.get_center(),MASK))
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=wall:
			continue
		broken[wall.get_instance_id()] = true
		var axis := a.direction_to(box.get_center())
		wall.burst_now(pt,flat_aim() if axis.is_zero_approx() else axis,budget*0.081)
		note("shattered",pt)
		if broken.size()>=int(cfg.shatter_n):
			return
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		for pt: Vector3 in c.ice_points():
			var gap := pt.distance_to(a)
			if broken.has(pt) or gap<inside or gap>outside or not sees(a,pt-a.direction_to(pt)*minf(0.16,gap)):
				continue
			broken[pt] = true
			c.shatter(pt,0.47)
			note("shattered",pt)
			if broken.size()>=int(cfg.shatter_n):
				return


func _boom(q: Dictionary) -> void:
	if q.rim:
		return
	q.rim = true
	cue("rock_knock",q.at)
	note("rim",q.at)
	splash(q.at,UP,13,2.68,0.057,[CYAN,Art.HONEY],0.83)


func advance(dt: float) -> void:
	super(dt)
	for zone: Dictionary in pockets:
		if not rung.has(zone.id):
			_open(zone,zone.a.lerp(zone.b,0.5),flat_aim(),0.89)
	for q: Dictionary in waves.duplicate():
		if age<float(q.go):
			continue
		var speed := float(cfg.rim_mps) if q.rim else float(cfg.wave_mps)*factor()
		var old := float(q.r)
		q.r = minf(float(q.end),old+dt*speed)
		_pass(q,old,q.r)
		if float(q.r)>=float(q.zone.r) or q.zone not in pockets:
			_boom(q)
		if float(q.r)>=float(q.end):
			waves.erase(q)


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in waves.duplicate():
		var axis: Vector3 = (at-q.at).slide(UP).normalized()
		var pt: Vector3 = q.at+axis*float(q.r)
		if pt.distance_to(at)<=r+0.32 and sees(pt,at):
			waves.erase(q)
			note("dispersed",pt)


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	if school!="chaos":
		return
	var before := pockets.duplicate()
	super(school,at,r,power,from)
	for q: Dictionary in waves.duplicate():
		if q.zone in before and q.zone not in pockets and not q.rim:
			_boom(q)
			_pass(q,float(q.r),float(q.end))
			waves.erase(q)
			note("early",q.at)


func active() -> bool:
	return super() or not waves.is_empty()


func clear_objects() -> void:
	waves.clear()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired and not sites.is_empty():
		var across := flat_aim().cross(UP)
		# Visible sound fronts radiate in two opposed banks.
		var origin: Vector3 = sites[sites.size() >> 1].at+UP*1.22
		for sign_: float in [-1.0,1.0]:
			for ring in 4:
				var radius := 0.66+ring*0.66+0.054*sin(t*5.9-ring)
				var span := 1.09-float(ring)*0.18
				for j in 17:
					var a := lerpf(-span,span,float(j)/17.0)
					var b := lerpf(-span,span,(j+1)/17.0)
					var first := origin+across*sign_*cos(a)*radius+UP*sin(a)*radius
					var last := origin+across*sign_*cos(b)*radius+UP*sin(b)*radius
					Ink.line(out,first,last,0.143,CYAN if ring%2 else TIDE,0.95)
	for q: Dictionary in waves:
		var r := maxf(float(q.r),0.18)
		var skip := 0.0 if t==0.0 else t*1.46
		for i in 26:
			var d := flat_aim().rotated(UP,TAU*i/26.0+skip)
			var side := d.cross(UP)
			var pt: Vector3 = q.at+d*r
			var y := sin(t*5.91+i*2.54)*0.094
			var extent := minf(0.29,r*0.103)
			Ink.line(out,pt-side*extent,pt+side*extent,0.082,CYAN,1.17)
			if i%2==0:
				Ink.line(out,pt-UP*(0.11-y),pt+UP*(0.11+y),0.061,Art.HONEY if q.rim else TIDE,1.03)
				out.append(VoxelShape.cube(pt-d*0.138+UP*y,0.066,CYAN,1.21))
