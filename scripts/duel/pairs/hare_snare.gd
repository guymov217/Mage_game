extends "res://scripts/duel/pairs/cast_lens.gd"
## The thorn has to travel along continuous floor. A light captive is
## carried by physical impulses. Neither input nor camera is transformed.
const LiftGauge := preload("res://scripts/duel/pairs/press_lift.gd")
const Quill := preload("res://scripts/duel/pairs/wing_etch.gd")
const WOOD := [Color("633327"),Color("82d638"),Color("e0ffa1"),Color("ffaf37")]
var trail := []
var pinch := {}
var burst_at := []
var reach := 0.0
var root_tick := 0.0


func _walk(m: float) -> void:
	var a := feet_point()
	if not a.is_finite():
		return
	trail=[a]
	reach=m
	note("root",a)


func bolt() -> void:
	_walk(float(cfg.beam_m))


func burst() -> void:
	_walk(clampf(ev.tip.distance_to(ev.lock_point),1.06,float(cfg.burst_m)))


func _touches_soil(f: Fighter, at: Vector3) -> bool:
	if not f is Creature:
		return not f.in_air()
	var p := Growth.lowest(f)
	if not is_instance_valid(p):
		return false
	var sole := p.global_position-UP*p.half_ext.y
	var below := ground(sole+UP*0.06,0.77)
	return below.is_finite() and absf(below.y-at.y)<0.32 and sole.y-below.y<0.49


func _advance(dt: float) -> void:
	if trail.is_empty():
		return
	var distance := minf(reach,float(cfg.root_mps)*dt)
	var d := flat_aim()
	while distance>0.0001:
		var step_ := minf(distance,0.19)
		var a: Vector3=trail.back()
		var b := ground(a+d*step_,0.54)
		if not b.is_finite() or absf(a.y-b.y)>0.18 or not sees(a+UP*0.14,b+UP*0.14):
			trail.clear()
			note("stopped")
			return
		trail.append(b)
		reach-=step_
		distance-=step_
		for f: Fighter in others():
			if not eligible(f) or flat_gap(f,b)>0.62 or not _touches_soil(f,b) or not sees(b+UP*0.17,f.torso.global_position):
				continue
			if spec.form=="burst":
				_point(b,float(cfg.burst_m)*0.68,0.81)
			else:
				var p := brushes(f,b+UP*0.26,1.17) if f is Creature else leg(f)
				if is_instance_valid(p):
					_impact(f,p,p.global_position,d,1.0,false)
			trail.clear()
			return
		if reach<0.0001:
			if spec.form=="burst":
				_point(b,float(cfg.burst_m)*0.68,0.81)
			trail.clear()
			return


func _lane(dt: float) -> void:
	jet=stream(dt)
	if jet.is_empty() or age<root_tick:
		return
	root_tick=age+float(cfg.read_s)
	var floor_at := feet_point()
	var dest := ground(jet.to)
	if not floor_at.is_finite() or not dest.is_finite():
		return
	var span := (dest-floor_at).slide(UP).length()
	var axis := (dest-floor_at).slide(UP).normalized()
	var a := floor_at
	for i: int in ceili(span/0.29):
		var b := ground(a+axis*minf(0.29,span-i*0.29),0.6)
		if not b.is_finite() or absf(a.y-b.y)>0.19 or not sees(a+UP*0.12,b+UP*0.12):
			break
		a=b
		for f: Fighter in others():
			if not eligible(f) or struck.has(f.get_instance_id()) or flat_gap(f,a)>0.86 or not _touches_soil(f,a):
				continue
			var p := brushes(f,a+UP*0.32,1.36) if f is Creature else leg(f)
			if is_instance_valid(p) and sees(a+UP*0.12,p.global_position):
				_impact(f,p,p.global_position,axis,0.86,false)
	jet["root_end"]=a


func _sweep(q: Dictionary) -> void:
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		if spec.form!="imbue" and not _touches_soil(f,q.at):
			continue
		var p := brushes(f,q.at+UP*0.41,float(q.r)+1.2) if f is Creature else leg(f)
		if not is_instance_valid(p) or not sees(q.at+UP*0.18,p.global_position):
			continue
		var d: Vector3=(p.global_position-q.at).slide(UP).normalized() if spec.form=="nova" else flat_aim()
		_impact(f,p,p.global_position,d,q.k,false)


func imbue() -> void:
	super()
	mantle_k=measure(source,source.torso)
	var p := leg(source)
	if not reverse and is_instance_valid(p):
		_snap(p.global_position)


func _snap(at: Vector3) -> void:
	burst_at.append({"at":at,"born":age})
	splash(at,UP,12,2.37,0.065,WOOD,0.46)
	note("snapped",at)


# The crush depth belongs to the queued wound. Preview the heavy
# branch here, without grabbing a control slot or resizing a limb.
# Only a delivered contact may grant the size lease and lift a foot.
func _watch_section(h: HitEvent, f: Fighter, p: VoxelPart, cells: int, data: Dictionary) -> void:
	if step_k()>1.0 and not f.has_meta(BodyStep.BUSY) and not f.torso.freeze and mobile(f) and not used.has(f.get_instance_id()) \
			and Tuning.i("combo.zone_control_hits")>0 and float(home.room.dazes(f))>0.0 and not p.has_meta(BodyStep.PART_OWNER):
		eats(h,float(cfg.pit_m)*1.19)
	super(h,f,p,cells,data)


func rider(f: Fighter,p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	var k := measure(f,p)
	var id := f.get_instance_id()
	if k>=1.0:
		if k>1.0:
			f.slow(0.43,0.76)
		_snap(face)
		return
	if not changes.has(id) or f==source:
		return
	var floor_at := ground(f.torso.global_position)
	if not floor_at.is_finite():
		return
	var ankle := p if f is Creature else leg(f)
	if not is_instance_valid(ankle) or ankle.severed or float(LiftGauge.room_above(self,f,1.27).space)<1.01:
		_snap(face)
		return
	var anchor := floor_at+UP*Tuning.f("combo.nature_size.hang_m")
	if not sees(floor_at+UP*0.15,anchor):
		return
	var remaining := minf(float(changes[id].end)-age,Tuning.f("combo.nature_size.hang_s"))
	if remaining<0.53:
		return
	var origin := f.torso.global_position
	var rows := []
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.missing and not limb.severed and not limb.freeze:
			rows.append([limb,limb.global_position-origin])
	var q := {"f":f,"p":ankle,"anchor":anchor,"floor":floor_at,"base":origin,
		"axis":flat_aim(),"offset":ankle.global_position-origin,"end":age+remaining,"born":age,
		"rows":rows,"until":RuneTrap.clock()+remaining,"right":false}
	pinch[id]=q
	if not f is Creature:
		f.fall(remaining,true)
	var flags: Dictionary=RuneTrap._status.get(id,{})
	if float(flags.get("rooted",0.0))<float(q.until):
		flags.rooted=q.until
		RuneTrap._status[id]=flags
	note("snared",id)


func _swing(q: Dictionary, dt: float) -> bool:
	var f: Fighter=q.f
	if not f.alive or not is_instance_valid(f.torso) or not is_instance_valid(q.p) or q.p.missing or q.p.severed or not home.can_hit(f):
		return false
	var t := age-float(q.born)
	var target: Vector3=q.anchor
	if spec.form=="beam":
		target+=q.axis.cross(UP)*sin(t*6.17)*float(cfg.arc_m)
	var rise := smoothstep(0.0,0.48,t)
	var theta := PI*smoothstep(0.08,0.64,t)
	var rot := Basis(q.axis,theta)
	var centre: Vector3=q.base.lerp(target-rot*q.offset,rise)
	centre.y=maxf(centre.y,float(q.floor.y)+1.23)
	if not sees(f.torso.global_position,centre) or not sees(q.p.global_position,target):
		return false
	if not f is Creature and f.state!="down":
		return false
	# Real jointed parts follow a half turn around the captured leg.
	# No teleport, freezing, changed joint anchors or saved velocities.
	for row: Array in q.rows:
		if not is_instance_valid(row[0]):
			continue
		var p: VoxelPart=row[0]
		if p.freeze or p.severed or p.missing:
			continue
		var desired: Vector3=centre+rot*row[1]
		var speed := ((desired-p.global_position)*11.8).limit_length(5.87)
		var dv := (speed-p.linear_velocity).limit_length(39.0*dt)
		p.apply_central_impulse((dv+UP*9.8*dt)*p.mass)
	if not q.right and f.torso.global_position.y+0.17<q.p.global_position.y:
		q.right=true
		note("inverted",f.get_instance_id())
	return true


func _down(id: int) -> void:
	if not pinch.has(id):
		return
	var q: Dictionary=pinch[id]
	pinch.erase(id)
	var flags: Dictionary=RuneTrap._status.get(id,{})
	if flags.get("rooted",-1.0)==q.until:
		flags.erase("rooted")
	if is_instance_valid(q.f) and q.f.alive and not q.f is Creature:
		var f: Fighter=q.f
		if f.state=="down" and f.down_timer<maxf(0.0,float(q.end)-age)+0.13:
			f.down_timer=minf(f.down_timer,0.15)
	note("dropped",id)


func shrink_back(q: Dictionary) -> void:
	_down(q.id)
	super(q)


func upkeep(dt: float) -> void:
	_advance(dt)
	for id: int in pinch.keys():
		var q: Dictionary=pinch[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not _swing(q,dt):
			_down(id)
	while not burst_at.is_empty() and age-float(burst_at[0].born)>0.36:
		burst_at.pop_front()


func _cut(a: Vector3,b: Vector3,r: float) -> void:
	for point: Vector3 in trail:
		if Geometry3D.get_closest_point_to_segment(point+UP*0.12,a,b).distance_to(point+UP*0.12)<=r+0.14:
			trail.clear()
			note("cut")
			break
	for id: int in pinch.keys():
		var q: Dictionary=pinch[id]
		var points := Geometry3D.get_closest_points_between_segments(a,b,q.floor,q.anchor)
		if points[0].distance_to(points[1])<=r+0.24:
			_down(id)
			note("cut")
	disperse(b,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_cut(a,b,r)


func flame(at: Vector3,r: float) -> void:
	_cut(at-UP*0.16,at+UP*0.16,r)


func extra() -> bool:
	return not trail.is_empty() or not pinch.is_empty() or not burst_at.is_empty()


func release_look() -> Dictionary:
	return {"chunks":WOOD,"sparks":[WOOD[1],WOOD[3]],"light":WOOD[1],"n":15}


func _sprig(out: Array, pos: Vector3, d: Vector3, k: float) -> void:
	var v := d.cross(UP)
	for i in 4:
		var side := 1.0 if i%2==0 else -1.0
		var p := pos+UP*0.11*i*k
		Quill.line(out,p,p+(v*side*0.23+UP*0.14)*k,0.083*k,WOOD[1 if i%3 else 2],0.61)


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var origin: Vector3 = jet.from
		var stop: Vector3 = jet.to
		var side_ray := origin.direction_to(stop).cross(UP).normalized()
		var count_ray := clampi(ceili(origin.distance_to(stop)/0.076),1,192)
		var pulse_ray := 0.0 if quiet else age*5.2
		for i_ray in count_ray:
			var u_ray := (i_ray+0.5)/count_ray
			var point_ray := origin.lerp(stop,u_ray)
			var lit_ray := fposmod(u_ray*4.0-pulse_ray*0.43,1.0)<0.22
			out.append(VoxelShape.cube(point_ray,0.094 if lit_ray else 0.080,WOOD[2] if lit_ray else WOOD[1],1.32 if lit_ray else 0.86))
			if i_ray%6==2:
				var sprout := side_ray*(0.082 if i_ray%12==2 else -0.082)
				out.append(VoxelShape.cube(point_ray+sprout+UP*0.034,0.075,WOOD[3],0.45))
	var d := flat_aim()
	var t := 0.0 if quiet else age
	for i: int in trail.size():
		var a: Vector3=trail[i]+UP*(0.081+sin(i*1.62+t*4.2)*0.034)
		out.append(VoxelShape.cube(a,0.183,WOOD[0],0.22))
		if i%4==0:
			_sprig(out,a,d,0.56)
	if not trail.is_empty():
		_sprig(out,trail.back(),d,1.67)
	for q: Dictionary in pinch.values():
		if not is_instance_valid(q.p):
			continue
		var prev: Vector3=q.floor
		for i in range(1,11):
			var u := i/10.0
			var a: Vector3=q.floor.lerp(q.anchor,u)+d*(sin(u*PI)*0.67)
			Quill.line(out,prev,a,0.132,WOOD[0],0.23)
			if i%3==1:
				_sprig(out,a,d,0.73)
			prev=a
		Quill.line(out,prev,q.p.global_position,0.082,WOOD[3],0.91)
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		var height := 1.72 if spec.form in ["wall","raise"] else 0.32
		var at: Vector3=q.at+UP*height
		Quill.line(out,q.at,at,0.11,WOOD[0])
		for j in 9:
			var dir := d.rotated(UP,TAU*j/9)
			var p: Vector3=q.at+dir*float(q.r)
			_sprig(out,p,dir,0.83)
		_sprig(out,at,d,1.47)
	if not jet.is_empty() and jet.has("root_end"):
		Quill.line(out,feet_point()+UP*0.12,jet.root_end+UP*0.12,0.169,WOOD[1],0.62)
	for q: Dictionary in changes.values():
		if is_instance_valid(q.p):
			_sprig(out,q.p.global_position,d,0.86)
	for q: Dictionary in burst_at:
		for i in 8:
			var axis := d.rotated(UP,TAU*i/8.0)
			var point: Vector3=q.at+axis*(age-float(q.born))*1.42
			_sprig(out,point,axis,maxf(0.1,1.2-(age-float(q.born))*3.0))
