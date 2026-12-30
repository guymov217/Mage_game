extends "res://scripts/duel/pairs/live_filament.gd"
## Continue on the same optical axis, including reflected segments.
## Wetness and a metal helm cannot pull the channel around a corner.
const Surge := preload("res://scripts/duel/pairs/plate_arc.gd")
const Grounding := preload("res://scripts/duel/pairs/ground_arc.gd")
var links := 0
var filaments := []
var spent_m := 0.0


func shine(origin: Vector3,dir: Vector3,k := 1.0,reach := -1.0,panes := 0) -> Dictionary:
	var previous := spent_m
	spent_m = origin.distance_to(ev.tip) if reach<0.0 else maxf(0.0,float(cfg.beam_m)-reach)
	var route := super(origin,dir,k,reach,panes)
	spent_m = previous
	return route


func gained(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	var origin: Vector3 = streaks.back().a if not streaks.is_empty() else ev.tip
	var earth := Grounding.stop(court,origin,at)
	if earth.is_finite():
		note("grounded",earth)
		return
	_charge(f,p,k)
	if spec.form=="imbue" or d.is_zero_approx():
		return
	var left := float(cfg.beam_m)-spent_m-origin.distance_to(at)
	if spec.form not in ["bolt","beam","burst"]:
		left = minf(left,float(cfg.spill_m))
	_extend(at+d*0.014,d.normalized(),left,k,0)


func _charge(f: Fighter,p: VoxelPart,k: float) -> void:
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p,"charge",float(cfg.current)*k*Tuning.f("combo.payload_share"))
	if Tuning.i("combo.zone_control_hits")>0:
		Surge.limp(self,f,k)
	note("charged",f)


func _next(a: Vector3,b: Vector3) -> Array:
	var rows := []
	var r := Tuning.f("combo.ion_channel.radius_m")
	var axis := a.direction_to(b)
	for f: Fighter in others():
		if struck.has(f.get_instance_id()):
			continue
		var pick := {}
		var best := INF
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
				continue
			var centre := Geometry3D.get_closest_point_to_segment(p.global_position,a,b)
			var pt := p.to_global(p.to_local(centre).clamp(-p.half_ext,p.half_ext))
			var along := (pt-a).dot(axis)
			if along<=0.0 or along>=best or along>a.distance_to(b) or centre.distance_to(pt)>r or not sees(centre,pt):
				continue
			best = along
			pick = {"p":p,"f":f,"axis":centre,"at":pt,"d":along}
		if not pick.is_empty():
			rows.append(pick)
	rows.sort_custom(func(x,y):return x.d<y.d)
	return rows


func _extend(a: Vector3,d: Vector3,left: float,k: float,bends: int) -> void:
	if left<0.04 or bends>=5 or links>=Tuning.i("lightning.chain_links"):
		return
	var b := a+d*left
	var query := PhysicsRayQueryParameters3D.create(a,b,MASK)
	var stop := get_world_3d().direct_space_state.intersect_ray(query)
	if not stop.is_empty():
		b = stop.position
	var earth := Grounding.stop(court,a,b)
	if earth.is_finite():
		b = earth
	var prev := a
	for row: Dictionary in _next(a,b):
		var f: Fighter = row.f
		var p: VoxelPart = row.p
		if not targetable(f) or struck.has(f.get_instance_id()) or not strand(prev,row.axis):
			return
		if warded(f,d,row.at,"lightning"):
			return
		k *= Tuning.f("combo.chain_link_share")
		var h := blow(f,p,row.at,d,budget*float(cfg.hit_k)*k,"light","burn",0.16*k)
		if h==null:
			return
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"current_link",true)
		eats(h,float(cfg.pit_m)*maxf(0.35,sqrt(k)))
		var look := {"kind":"plaster","colors":[enamel,PEARL],"fill":0.09,"emit":1.16,"climb_s":0.12,"burn_s":0.21,"linger_s":0.35}
		var kick := maxf(Tuning.f("combo.min_body_impact"),float(cfg.recoil_mps)*sqrt(k))
		pay_off(f,d,kick,look,"light")
		_charge(f,p,k)
		filaments.append({"a":prev,"b":row.at,"born":age})
		prev = row.axis
		links += 1
		note("linked",f.get_instance_id())
		if links>=Tuning.i("lightning.chain_links"):
			return
	if not strand(prev,b):
		return
	if earth.is_finite():
		note("grounded",earth)
		return
	if stop.is_empty():
		return
	left -= a.distance_to(b)+0.012
	var wall := stop.collider as CollisionObject3D
	var prop := SolidPieces.breakable_of(wall) if wall!=null else null
	if wall!=null and Optic._clear(self,wall,prop):
		_extend(b+d*0.012,d,left,k,bends+1)
		return
	var normal := Optic._mirror(prop,b)
	if not normal.is_zero_approx():
		var ray := d.bounce(normal).normalized()
		note("reflected",b)
		_extend(b+ray*0.012,ray,left,k*0.87,bends+1)
	elif bends<2 and wall!=null and (wall.has_meta(&"pair_ice") or (prop!=null and prop.kind in ["ice","crystal"])):
		note("split",b)
		for i in range(-1,2):
			var ray := d.rotated(UP,i*deg_to_rad(8.0))
			_extend(b+ray*0.012,ray,left,k/3.0,bends+1)


func work(dt: float) -> void:
	super(dt)
	filaments = filaments.filter(func(q):return age-float(q.born)<0.2)


func paint(out: Array) -> void:
	if spec.form=="wall" and not retired:
		var fork_side := flat_aim().cross(UP)
		var fork_t := 0.0 if still_frame else age
		for pole_at: Vector3 in posts:
			var elbow := pole_at+UP*1.43+fork_side*0.23
			var prong := pole_at+UP*1.66-fork_side*0.17
			var crown := pole_at+UP*(2.10+0.05*sin(5.0*fork_t+pole_at.dot(fork_side)))+fork_side*0.13
			Ink.line(out,pole_at+UP*1.10,elbow,0.104,enamel,0.85)
			Ink.line(out,elbow,prong,0.102,PEARL,1.05)
			Ink.line(out,prong,crown,0.101,enamel,1.16)
			out.append(VoxelShape.cube(crown,0.132,PEARL,1.24))
	if spec.form=="beam" and held>=0.0 and not retired and not streaks.is_empty():
		var pulse_stamp: float = streaks.back().born
		var pulse_t := 0.0 if still_frame else age
		for trace_leg: Dictionary in streaks:
			if float(trace_leg.born)!=pulse_stamp:
				continue
			var ray_in: Vector3 = trace_leg.a
			var ray_out: Vector3 = trace_leg.b
			var ray_len := ray_in.distance_to(ray_out)
			if ray_len<0.01:
				continue
			var ray_axis := ray_in.direction_to(ray_out)
			var ray_side := ray_axis.cross(UP).normalized() if absf(ray_axis.y)<0.93 else Vector3.RIGHT
			var ray_steps := clampi(ceili(ray_len/0.104),1,172)
			for ray_i: int in ray_steps:
				var ray_pt := ray_in.lerp(ray_out,(ray_i+0.5)/ray_steps)
				out.append(VoxelShape.cube(ray_pt,0.107,enamel,0.95))
				if ray_i%10==4:
					var barb := ray_side*0.128*sin(ray_i*1.4+pulse_t*6.0)
					Ink.line(out,ray_pt,ray_pt+barb+UP*0.068,0.068,PEARL,1.18)
	super(out)
	for q: Dictionary in filaments:
		var lateral: Vector3 = q.a.direction_to(q.b).cross(UP).normalized()
		var prev: Vector3 = q.a
		for i in range(1,10):
			var pt: Vector3 = q.a.lerp(q.b,i/9.0)
			if i<9:
				pt += lateral*0.089*(1.0 if i%2 else -1.0)+UP*0.044*sin(i*1.83)
			Ink.line(out,prev,pt,0.051,enamel,1.44)
			prev = pt
