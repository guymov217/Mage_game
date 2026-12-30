extends "res://scripts/duel/pairs/relay_light.gd"
## The white point pulls a tendril out of living wood. A real
## branch can hit somebody beside the ray on its way to the light.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Wood := preload("res://scripts/duel/pairs/grove_wood.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbe0")
const LIME := Color("b5e346")
const LEAF := Color("479340")
var reply := {}
var knots := {}
var tested := {}
var whips := []
var quiet := false


func pay_off(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String) -> Payoff:
	# Keep the incident light below knockdown. Existing guards still block the grip.
	var speed := minf(dv, 1.42) if school == "light" and not f is Creature else dv
	return super(f, way, speed, look, school)


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[LIME,WHITE],"sparks":[WHITE],"light":LIME,"n":14}


func _light_target(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _offer(out: Array,tip: Vector3,end: Vector3,ref: Dictionary) -> void:
	if not tip.is_finite() or not end.is_finite() or tip.distance_to(end)>Tuning.f("combo.phototropism.range_m") or not sees(tip,end):
		return
	for q: Dictionary in out:
		if tip.distance_to(q.a)<float(cfg.cluster_m):
			return
	ref.a = tip
	ref.b = end
	ref.born = age
	out.append(ref)


func _rooted(root: Growth,out: Array,at: Vector3) -> void:
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		return
	for i: int in root.pos.size():
		if root.state[i]==Growth.GREEN:
			_offer(out,root.pos[i]+UP*0.126,at,{"root":root,"i":i})


func _woodward(plant: Variant,out: Array,at: Vector3) -> void:
	if not plant is Dictionary:
		return
	var item: Dictionary = plant
	var wood: Variant = item.get("wood",item.get("body"))
	if not wood is Breakable or not is_instance_valid(wood) or wood.is_queued_for_deletion() or wood.broken or wood.kind!="wood":
		return
	var base: Vector3 = item.get("at",wood.global_position)
	var side := (at-base).slide(UP).normalized()
	var rise := float(item.get("rise",1.0))
	var top := float(item.get("tall",item.get("h",0.47)))*rise
	var from := base+side*(0.084+0.59*float(item.get("width",0.51)))+UP*minf(top*0.84,1.46)
	_offer(out,from,at,{"wood":wood})


func _growth(at: Vector3) -> Array:
	var out := []
	for n: Node in home.get_children():
		if n is Growth:
			_rooted(n,out,at)
	for c: Node in home._alive():
		if c==self or c.retired or not (c.spec.subject=="nature" or c.spec.payload=="nature"):
			continue
		for n: Node in c.get_children():
			if n is Growth:
				_rooted(n,out,at)
		for name_: String in ["stand","garden"]:
			if name_ in c and c.get(name_) is Wood:
				for plant: Dictionary in c.get(name_).trees:
					_woodward(plant,out,at)
		for key: String in ["stems","shoots","trees","hedge","roots","flowers","beds","patch","vines","stalks","lanes"]:
			if not key in c:
				continue
			var cells: Variant = c.get(key)
			if cells is Dictionary:
				cells = cells.values()
			if not cells is Array:
				continue
			for q: Variant in cells:
				if not q is Dictionary:
					continue
				if q.has("wood") or q.has("body"):
					_woodward(q,out,at)
					continue
				if not _live_plant(c,q):
					continue
				if q.get("at") is Vector3:
					_offer(out,q.at+UP*0.16,at,{"host":c,"list":key,"cell":q})
				elif q.has("trail") and q.trail is Array and not q.trail.is_empty() and q.trail[-1] is Vector3:
					_offer(out,q.trail[-1]+UP*0.14,at,{"host":c,"list":key,"cell":q})
	out.sort_custom(func(a: Dictionary,b: Dictionary):return a.a.distance_squared_to(at)<b.a.distance_squared_to(at))
	if out.size()>int(cfg.max_lashes):
		out.resize(int(cfg.max_lashes))
	return out


func _live_plant(host: Node,plant: Dictionary) -> bool:
	if host.retired or host.is_queued_for_deletion() or plant.get("gone",false) or plant.get("burnt",false):
		return false
	for key: String in ["end","until"]:
		var limit: Variant = plant.get(key)
		if (limit is float or limit is int) and host.age>=float(limit):
			return false
	return true


func _green(q: Dictionary) -> bool:
	if q.has("wood"):
		return is_instance_valid(q.wood) and not q.wood.is_queued_for_deletion() and not q.wood.broken
	if q.has("root"):
		return is_instance_valid(q.root) and not q.root.is_queued_for_deletion() and q.i<q.root.state.size() and q.root.state[q.i]==Growth.GREEN
	if q.has("host"):
		if not is_instance_valid(q.host) or q.host.retired:
			return false
		var active: Variant = q.host.get(q.list)
		if active is Dictionary:
			active = active.values()
		return active is Array and active.any(func(plant):return is_same(plant,q.cell)) and _live_plant(q.host,q.cell)
	return true


func _tie(f: Fighter,p: VoxelPart,q: Dictionary,sprout: bool) -> void:
	var id := f.get_instance_id()
	if tested.has(id) or not _light_target(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return
	var a: Vector3 = q.a
	if not sees(a,p.global_position) or f.state!="stand" or is_instance_valid(f.grabbed_by):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var d := a.direction_to(p.global_position)
	if warded(f,d,p.global_position,"nature"):
		return
	tested[id] = true
	if not sprout:
		var cut := blow(f,p,p.global_position,d,budget*float(cfg.nick_k),"nature","cut")
		if cut!=null:
			cut.set_meta(&"bone_safe",true)
			eats(cut,float(cfg.nick_m))
			note("scratched",p)
	var span := float(cfg.seed_s if sprout else cfg.tie_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<=0.05 or Tuning.i("combo.zone_control_hits")<1:
		return
	var anchor := p.global_position.move_toward(a,0.47)
	var g := hold(f,anchor,span,{"limbs":[p],"colors":[LEAF,LIME,WHITE],"emit":0.68,"width_m":0.076,"turns":2.43})
	if g!=null:
		knots[id] = {"f":f,"g":g,"q":q,"p":p}
		note("sprout" if sprout else "lash",p)
		cue("root_snap",a)


func _nearest(f: Fighter,q: Dictionary) -> VoxelPart:
	var best := INF
	var part: VoxelPart
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or (not f is Creature and (p==f.torso or p==f.head)):
			continue
		var near_pt := Geometry3D.get_closest_point_to_segment(p.global_position,q.a,q.b)
		var gap := near_pt.distance_to(p.global_position)-p.half_ext.length()
		if gap>float(cfg.lane_m) or not sees(q.a,p.global_position):
			continue
		var dist := p.global_position.distance_squared_to(q.a)
		if dist<best:
			part = p
			best = dist
	return part

func _bend(at: Vector3,skin: Fighter) -> void:
	var stems := _growth(at)
	if stems.is_empty():
		if not is_instance_valid(skin) or tested.has(skin.get_instance_id()) or skin.in_air():
			return
		var ankle := leg(skin)
		if not is_instance_valid(ankle):
			return
		var foot := ground(ankle.global_position,1.28)
		if not foot.is_finite():
			return
		var q := {"a":foot+UP*0.074,"b":ankle.global_position,"born":age,"seed":true}
		whips.append(q)
		_tie(skin,ankle,q,true)
		return
	note("bent",stems.size())
	for q: Dictionary in stems:
		whips.append(q)
		for f: Fighter in others():
			if tested.has(f.get_instance_id()) or not _light_target(f) or (spec.form=="imbue" and f!=skin):
				continue
			if f.torso.global_position.distance_to(at)>Tuning.f("combo.phototropism.range_m")+1.42:
				continue
			var p := _nearest(f,q)
			if p!=null:
				_tie(f,p,q,false)


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not is_instance_valid(f):
		if not hit.is_empty():
			_bend(at-dir*0.071,null)
		return
	if not _light_target(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if not struck.has(id):
		var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,LIME)
		if h==null:
			return
		h.heat = 0.2
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)
	elif spec.form!="beam":
		return
	_bend(at,f)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==source or not f.alive or not is_instance_valid(f.torso) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.14,f.torso.global_position):
			continue
		if not _light_target(f):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	return null


func lamp_light(f: Fighter,_dt: float) -> void:
	if age>=_optic_next and _light_target(f) and not struck.has(f.get_instance_id()):
		_optic_next = age+float(cfg.beat_s)
		relay(f,lamp,false)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var owner_f: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(owner_f,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for item: Array in near(reply.at,float(cfg.coat_m)):
		var f: Fighter = item[0]
		if coat_from(f,reply) and _light_target(f):
			relay(f,reply.at,false)
			break
	reply.clear()


func _break(id: int,why: String) -> void:
	var v: Dictionary = knots[id]
	if is_instance_valid(v.g) and not v.g.done:
		if why=="burnt":
			v.g.burn()
		else:
			v.g.release(why)
	knots.erase(id)
	note(why,id)


func flame(at: Vector3,r: float) -> void:
	for id: int in knots.keys():
		var v: Dictionary = knots[id]
		if not is_instance_valid(v.p):
			continue
		var near_pt := Geometry3D.get_closest_point_to_segment(at,v.q.a,v.p.global_position)
		if at.distance_to(near_pt)<=r+0.16 and sees(at,near_pt):
			_break(id,"burnt")
	for q: Dictionary in whips.duplicate():
		if Geometry3D.get_closest_point_to_segment(at,q.a,q.b).distance_to(at)<=r:
			whips.erase(q)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	_answer()
	for q: Dictionary in whips.duplicate():
		if age>float(q.born)+float(cfg.lash_s) or not _green(q):
			whips.erase(q)
	for id: int in knots.keys():
		var v: Dictionary = knots[id]
		if not is_instance_valid(v.g) or v.g.done or not _green(v.q) or not is_instance_valid(v.p) or v.p.severed or v.p.missing or not _light_target(v.f) or not sees(v.q.a,v.p.global_position):
			_break(id,"freed")


func busy() -> bool:
	return super() or not reply.is_empty() or not knots.is_empty() or not whips.is_empty()


func retire() -> void:
	for id: int in knots.keys():
		_break(id,"spent")
	whips.clear()
	reply.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func _curl(out: Array,a: Vector3,b: Vector3,k: float,t: float) -> void:
	var last := a
	var side := (b-a).cross(UP).normalized()
	for j in 14:
		var u := (j+1)/14.0
		var d := side*cos(u*TAU+t*4.7)*0.18+UP*0.29
		var tip := a.lerp(b,u*k)+d*sin(u*PI)
		Ink.line(out,last,tip,0.119-u*0.047,LEAF,0.27)
		if j%3==1:
			var leaf := tip+side*0.183*(1.0 if j%2 else -1.0)+UP*0.126
			Ink.line(out,tip,leaf,0.087,LIME,0.63)
			out.append(VoxelShape.cube(leaf,0.093,WHITE,1.21))
		last = tip


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not streaks.is_empty():
		var pulse_stamp: float = streaks.back().born
		var pulse_t := 0.0 if quiet else age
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
				out.append(VoxelShape.cube(ray_pt,0.107,LIME,0.95))
				if ray_i%9==5:
					var leaf_sign := 1.0 if ray_i%18<9 else -1.0
					var leaf_tip := ray_pt+ray_side*leaf_sign*(0.152+0.032*sin(pulse_t*3.1))+UP*0.062
					Ink.line(out,ray_pt,leaf_tip,0.079,LEAF,0.78)
					out.append(VoxelShape.cube(leaf_tip,0.078,WHITE,1.06))
	paint_light(out,LIME)
	var t := 0.0 if quiet else age
	for q: Dictionary in whips:
		var k := clampf(2.3*(age-float(q.born))/float(cfg.lash_s),0.17,1.0)
		_curl(out,q.a,q.b,k,t)
	for v: Dictionary in knots.values():
		if is_instance_valid(v.p):
			_curl(out,v.q.a,v.p.global_position,1.0,t)
	var seeds := posts.duplicate()
	if not trap.is_empty():
		seeds.append(trap.at+UP*0.094)
	if lamp.is_finite():
		seeds.append(lamp)
	if halo.is_finite():
		seeds.append(halo)
	for a: Vector3 in seeds:
		var top := a+UP*(1.67 if not posts.is_empty() else 0.0)
		if a!=top:
			Ink.line(out,a,top,0.077,WHITE,1.06)
		for j in 7:
			var d := flat_aim().rotated(UP,j*TAU/7.0+t*0.83)
			var radius := float(trap.r) if not trap.is_empty() else (spec.radius_m*clampf(age/float(cfg.ring_s),0,1) if halo.is_finite() else 0.41)
			var bud := top+d*radius
			Ink.line(out,top,bud+UP*0.08,0.076,LIME,0.66)
			Ink.line(out,bud+UP*0.08,bud+d.cross(UP)*0.132+UP*0.18,0.084,WHITE,1.13)
