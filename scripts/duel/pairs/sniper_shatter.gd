extends "res://scripts/duel/pairs/relay_light.gd"
## Finish the optical trace before removing its first brittle surface.
## A second pane along the same shot never inherits the tone.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbe0")
const CYAN := Color("69efec")
var reply := {}
var spent := {}
var echoes := []
var smear := []
var wait_for := {}
var voices := {}
var chosen := {}
var cast_state := {}
var checking := false
var snapped := false
var quiet := false
var read_at := 0.0


func pay_off(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String) -> Payoff:
	# Keep the incident light below knockdown. Existing guards still block the stagger.
	var speed := minf(dv, 1.42) if school == "light" and not f is Creature else dv
	return super(f, way, speed, look, school)


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[CYAN,WHITE],"light":WHITE,"sparks":[CYAN],"n":12}


func _light_target(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func gust(at: Vector3,r: float) -> void:
	if not retired:
		smear.append({"at":at,"r":r,"end":age+float(cfg.smear_s)})


func _smeared(a: Vector3,b: Vector3) -> bool:
	for q: Dictionary in smear:
		var point := a if a==b else Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if age<q.end and q.at.distance_to(point)<=q.r and sees(point,q.at):
			note("smeared",point)
			return true
	return false


func _brittle(b: Breakable) -> bool:
	return is_instance_valid(b) and not b.broken and b.is_inside_tree() and not b.is_queued_for_deletion() and b.kind in ["ice","glass","crystal"] and not spent.has(b.get_instance_id()) and b.get_world_3d()==get_world_3d()


func _ping(at: Vector3,d: Vector3) -> void:
	echoes.append({"at":at,"way":d,"born":age})
	splash(at,-d,11,2.18,0.057,[WHITE,CYAN],1.1)
	cue("splinter_hum",at)


func _pop(q: Dictionary) -> void:
	if q.is_empty() or q.has("spent") or retired:
		return
	if q.has("body"):
		if not is_instance_valid(q.body) or not _brittle(q.body):
			return
		var id: int = q.body.get_instance_id()
		spent[id] = true
		q.body.burst_now(q.at,q.d,budget*0.137)
		note("pane",id)
	elif q.has("sheet"):
		if not is_instance_valid(q.sheet) or q.sheet.retired or spent.has(q.sheet.get_instance_id()):
			return
		spent[q.sheet.get_instance_id()] = true
		q.sheet.shatter(q.at,float(cfg.probe_m))
		if "ice" in q.sheet and q.sheet.ice!=null and q.sheet.ice.has_method("melt"):
			q.sheet.ice.melt(q.at,float(cfg.probe_m))
		note("ice",q.at)
	_ping(q.at,q.d)


func shine(origin: Vector3,dir: Vector3,k := 1.0,reach := -1.0,panes := 0) -> Dictionary:
	if panes==0:
		checking = true
		chosen.clear()
	var path := super(origin,dir,k,reach,panes)
	if panes==0:
		checking = false
		_pop(chosen)
		chosen.clear()
	return path


func strand(a: Vector3,b: Vector3,skin: Fighter = null) -> bool:
	if not super(a,b,skin):
		return false
	if not checking or not chosen.is_empty() or skin!=null or a==b:
		return true
	if _smeared(a,b):
		chosen = {"spent":true}
		return true
	var d := a.direction_to(b)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b+d*0.022,MASK))
	if hit.is_empty() or b.distance_to(hit.position)>float(cfg.slack_m):
		return true
	var prop := SolidPieces.breakable_of(hit.collider)
	if _brittle(prop):
		chosen = {"body":prop,"at":b,"d":d}
	elif hit.collider.has_meta(&"pair_ice"):
		for other: Node in home._alive():
			if other==self or other.retired or spent.has(other.get_instance_id()):
				continue
			for point: Vector3 in other.ice_points():
				if point.distance_to(b)<=float(cfg.probe_m):
					chosen = {"sheet":other,"at":b,"d":d}
					return true
	return true


func _cold(f: Fighter,p: VoxelPart) -> bool:
	return not snapped and not has_meta(&"rolled_receipt") and not f is Creature and is_instance_valid(p) and p.fighter==f and f.alive and not f.untouchable and not p.missing and not p.severed and not p.stone and p.parent_part!=null and p!=f.torso and p.frozen_until>VoxelPart.clock()


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not wait_for.has(h.get_instance_id()):
		return
	var q: Dictionary = wait_for[h.get_instance_id()]
	wait_for.erase(h.get_instance_id())
	if not is_instance_valid(f) or not is_instance_valid(p) or p!=q.p or not _light_target(f) or not _cold(f,p) or SpellHits.severed_once(h):
		return
	if result.is_empty() or result.get("blocked",false) or result.get("cocoon",false) or result.get("clot",false) or result.get("armor",false):
		return
	if _smeared(h.point,h.point):
		return
	snapped = true
	h.set_meta(&"severed_part",String(p.part_name))
	cast_state["severed_part"] = String(p.part_name)
	var d := h.velocity.normalized()
	f.detach_limb(p,{"severed":[],"removed":[]},true)
	SpellHits.send_off(p,{"axis":d.cross(UP).normalized(),"dir":d})
	_ping(h.point,d)
	note("snapped",p.part_name)


func _voice(f: Fighter) -> void:
	if Knockback.guarded(f) or f.state!="stand" or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var mute := spec.form=="nova" and not f is Creature
	if mute and RuneTrap.has_status(f,"silenced"):
		return
	var span := Tuning.f("sound.nova_silence_s")*Tuning.f("combo.payload_share") if mute else float(cfg.stagger_s)
	span *= clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<=0.04 or not RuneTrap.claim_control(f,span):
		return
	var id := f.get_instance_id()
	if mute:
		var end := RuneTrap.clock()+span
		if not RuneTrap._status.has(id):
			RuneTrap._status[id] = {}
		RuneTrap._status[id]["silenced"] = end
		voices[id] = end
		note("silenced",id)
	else:
		f.stagger = maxf(f.stagger,span)
		note("staggered",id)


func _unmute(id: int) -> void:
	var flags: Dictionary = RuneTrap._status.get(id,{})
	if flags.get("silenced",-1.0)==voices[id]:
		flags.erase("silenced")
	voices.erase(id)


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not _light_target(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if struck.has(id):
		return
	var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,CYAN)
	if h==null:
		return
	h.heat = 0.2
	SpellHits.set_cast(h,cast_state)
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	var a: Vector3 = streaks[-1].a if not streaks.is_empty() else at
	if not chosen.is_empty() or _smeared(a,at):
		return
	if _cold(f,p):
		wait_for[h.get_instance_id()] = {"p":p,"until":age+0.19}
	else:
		_voice(f)
	_ping(at,dir)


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


func _nearby(a: Vector3,r: float,one: bool) -> void:
	var closest := INF
	var pick := {}
	for b: Breakable in Breakable.all.duplicate():
		if not _brittle(b):
			continue
		var box := Growth.box_of(b)
		var edge := a.clamp(box.position,box.end)
		var dist := a.distance_to(edge)
		if dist>r or (one and dist>=closest) or _smeared(a,edge):
			continue
		var ray := PhysicsRayQueryParameters3D.create(a,box.get_center(),MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=b:
			continue
		if not a.is_equal_approx(edge) and Optic._shadow(self,a,edge).at.is_finite():
			continue
		var d := a.direction_to(edge) if dist>0.001 else flat_aim()
		pick = {"body":b,"at":edge,"d":d}
		closest = dist
		if not one:
			_pop(pick)
	if one and not pick.is_empty():
		_pop(pick)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	_answer()
	echoes = echoes.filter(func(q):return age<q.born+float(cfg.ring_life))
	smear = smear.filter(func(q):return age<q.end)
	for id: int in wait_for.keys():
		if age>float(wait_for[id].until):
			wait_for.erase(id)
	for id: int in voices.keys():
		if RuneTrap.clock()>=float(voices[id]):
			_unmute(id)
	if age<read_at:
		return
	read_at = age+float(cfg.read_s)
	if lamp.is_finite() and age>=float(cfg.hunt_s):
		_nearby(lamp,float(cfg.hunt_m),true)
	if halo.is_finite():
		_nearby(halo,spec.radius_m,false)
	for p: Vector3 in posts:
		_nearby(p+UP*0.89,float(cfg.wall_half_m),false)
	if coat>0.0 and is_instance_valid(ev.caster):
		_nearby(ev.caster.tip(),float(cfg.probe_m),true)


func busy() -> bool:
	return super() or not reply.is_empty() or not echoes.is_empty() or not wait_for.is_empty() or not voices.is_empty()


func retire() -> void:
	for id: int in voices.keys():
		_unmute(id)
	wait_for.clear()
	reply.clear()
	echoes.clear()
	smear.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func _fork(out: Array,a: Vector3,axis: Vector3,k: float) -> void:
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	for j: int in [-1,1]:
		var start := a+side*j*(0.121+0.067*k)
		var last := start
		for i in 9:
			var p := start+UP*i*0.062+side*j*(0.11*k*sin(0.71*i))
			Ink.line(out,last,p,0.069,CYAN if i<7 else WHITE,0.98)
			last = p
		Ink.line(out,a-UP*0.19,start,0.079,WHITE,1.23)


func paint(out: Array) -> void:
	if spec.form=="wall" and not retired:
		var tine_axis := flat_aim().cross(UP)
		var tine_t := 0.0 if quiet else age
		for tune_at: Vector3 in posts:
			for tine_sign: int in [-1,1]:
				var tine_foot := tune_at+UP*0.66
				var tine_tip := tune_at+UP*0.99+tine_axis*tine_sign*(0.31+0.028*sin(tine_t*4.3))
				Ink.line(out,tine_foot,tine_tip,0.091,CYAN,0.87)
				out.append(VoxelShape.cube(tine_tip,0.113,WHITE,1.02))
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
				out.append(VoxelShape.cube(ray_pt,0.107,CYAN,0.95))
				if ray_i%13==5:
					var tune_axis := ray_side.rotated(ray_axis,pulse_t*1.78+ray_i*0.31)
					for shard_sign: int in [-1,1]:
						var shard_pt := ray_pt+tune_axis*shard_sign*0.15
						out.append(VoxelShape.cube(shard_pt,0.09,WHITE,1.11))
	paint_light(out,CYAN)
	var t := 0.0 if quiet else age
	var k := 0.57+sin(t*6.17)*0.22
	for q: Dictionary in echoes:
		var u := clampf((age-float(q.born))/float(cfg.ring_life),0,1)
		var at: Vector3 = q.at
		for i in 12:
			var a := i*2.39
			var d := UP.rotated(flat_aim(),a)
			var pt: Vector3 = at+d*(0.17+u*0.48)-q.way*u*0.27
			Ink.line(out,pt,pt+d*0.161,0.087-0.061*u,WHITE if i%3 else CYAN,1.15)
	for p: Vector3 in posts:
		Ink.line(out,p,p+UP*1.43,0.069,CYAN,0.77)
		_fork(out,p+UP*1.39,flat_aim(),k)
	if lamp.is_finite():
		_fork(out,lamp,flat_aim(),k)
	if not trap.is_empty():
		for i in 6:
			var d := flat_aim().rotated(UP,TAU*i/6.0)
			var pt: Vector3 = trap.at+d*trap.r*0.71+UP*0.19
			Ink.line(out,trap.at+UP*0.083,pt,0.083,CYAN,0.84)
			_fork(out,pt,d,k)
	if halo.is_finite():
		for i in 8:
			var d := flat_aim().rotated(UP,TAU*i/8.0)
			_fork(out,halo+d*spec.radius_m*clampf(age/float(cfg.ring_s),0,1),d,k)
