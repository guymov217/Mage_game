extends "res://scripts/duel/pairs/pair_forms.gd"
## The loose item stays at the source until a real rise. A horizontal
## line on the floor does not collide with walls or passing missiles.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Slot := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const Shape := preload("res://scripts/duel/pairs/furniture_shadow.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const CLAIM := &"ord_woken_prop"
var prop := {}
var tracks := []
var outline := []
var posts := []
var altar := Vector3.INF
var reply := {}
var consumed := false
var next_pass := 0.0
var turns := 0
var post: Node
var quiet := false
var blooms := []


class Pedestal extends Node:
	var caster: Node
	func retire() -> void:
		if has_meta(&"raised_by"):
			remove_meta(&"raised_by")
		queue_free()
		if is_instance_valid(caster) and not caster.retired:
			caster.retire()


func start() -> void:
	if ev!=null and ev.has_meta(&"ord_prop_pick") and get_meta(&"rolled_receipt","")=="animation+chaos":
		prop = ev.get_meta(&"ord_prop_pick")
	else:
		prop = Stock.nearest(court,source.torso.global_position,false)
	if prop.is_empty() or prop.body.has_meta(CLAIM):
		note("no_prop")
		cue("rock_knock",ev.tip)
		return
	prop.body.set_meta(CLAIM,self)
	outline = Shape.sample(prop.body)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	lasting = spec.form in ["wall","rune","raise","imbue"]
	note("lifted",prop.at)
	note("weight",prop.kg)
	super()


func release_look() -> Dictionary:
	return {"chunks":Shape.INK,"sparks":[Shape.OAK],"light":Color.BLACK,"n":10}


func _ready_prop() -> bool:
	if prop.is_empty() or not is_instance_valid(prop.get("body")):
		return false
	var b: Node3D = prop.body
	return not b.is_queued_for_deletion() and b.has_meta(CLAIM) and b.get_meta(CLAIM)==self and (not b is Breakable or not b.broken)


func _return_prop() -> void:
	if not prop.is_empty() and is_instance_valid(prop.get("body")) and prop.body.has_meta(CLAIM) and prop.body.get_meta(CLAIM)==self:
		prop.body.remove_meta(CLAIM)


func _spend() -> bool:
	if consumed:
		return true
	if not _ready_prop():
		return false
	var at: Vector3 = prop.body.global_position
	_return_prop()
	if not Stock.take(prop):
		return false
	consumed = true
	splash(at,UP,15,1.94,0.077,[Shape.OAK,Shape.INK[2]],0.17)
	cue("rock_knock",at)
	note("crumbled",at)
	return true


func _send(at: Vector3,d: Vector3,distance: float,k: float,who := 0) -> void:
	if not at.is_finite() or tracks.size()>=12:
		return
	var way := d.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	tracks.append({"at":at,"d":way,"left":distance,"k":k,"id":who,"go":age+float(cfg.wind_s),"seen":0.0})
	note("sliding",at)


func bolt() -> void:
	_send(feet_point(),flat_aim(),float(cfg.beam_m),1.0)


func burst() -> void:
	var at := feet_point()
	var closest := float(cfg.fan_m)
	var way := flat_aim()
	for f: Fighter in others():
		if not _valid(f):
			continue
		var d := (skin_at(f,at)-at).slide(UP)
		if d.length()<closest and d.normalized().dot(flat_aim())>=cos(deg_to_rad(float(cfg.fan_deg))):
			way = d.normalized()
			closest = d.length()
	_send(at,way,float(cfg.fan_m),0.87)


func nova() -> void:
	for j in 12:
		_send(feet_point(),flat_aim().rotated(UP,TAU*j/12.0),float(cfg.nova_m),0.79)


func wall() -> void:
	posts = row(int(cfg.wall_n),float(cfg.half_m))


func raise() -> void:
	if not Slot.enough(self):
		note("full")
		return
	altar = spot_ahead()
	if not altar.is_finite():
		return
	post = Pedestal.new()
	post.caster = self
	post.set_meta(&"raised_by",source.get_instance_id())
	court.add_child(post)
	if duel==null:
		home.room.d.projectiles.register_summon(post)
	next_pass = float(cfg.arm_s)
	note("post",altar)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite():
		set_trap(a,float(cfg.rune_m))


func imbue() -> void:
	set_coat(_shed)


func _shed(h: HitEvent,_p: VoxelPart) -> void:
	coat = 0.0
	reply = coat_hit(h,source.torso.global_position)
	note("shed")


func _valid(f: Fighter) -> bool:
	if f==source or not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _rise(q: Dictionary,f: Fighter,p: VoxelPart,face: Vector3) -> bool:
	if warded(f,q.d,face,"animation"):
		return true
	if not _spend():
		return true
	var id := f.get_instance_id()
	var first := not struck.has(id)
	var k := clampf(float(q.k)*float(prop.k),0.22,1.0)
	var h := blow(f,p,face,q.d,budget*float(cfg.hit_k)*k,"animation")
	if h==null:
		return true
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	if first:
		var dv := float(cfg.shove_mps)*sqrt(k)
		pay_off(f,q.d,dv/maxf(0.1,Tuning.f("knockback.gain_hit")),Shape.powder(),"animation")
		var span := float(cfg.blind_s)*clampf(home.room.dazes(f),0.0,1.0)
		if span>=0.1 and not Knockback.guarded(f) and not home.blinded(f) and not (f is Creature and f.boss) and RuneTrap.claim_control(f,span):
			home.blind(f,span)
			if not f is Creature and home.room.mine(f) and DisplayServer.get_name()!="headless":
				var v := Veil.over(home,home.room,f,Tuning.value("light.glare"),span,quiet)
				v.layers = MagisterCam.caster_layer(f.slot)
				(v.material_override as ShaderMaterial).set_shader_parameter("rime",Shape.INK[0])
			note("dust",id)
	blooms.append({"at":q.at,"d":q.d,"born":age,"p":p,"lp":p.to_local(face)})
	note("pressure",id)
	note("risen",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func _step(q: Dictionary,dt: float) -> bool:
	if age<float(q.go):
		return false
	var step_m := minf(float(q.left),float(cfg.speed_mps)*dt)
	var a: Vector3 = q.at+q.d*step_m
	# Ignore a raised slab over the shade. A real drop or a missing
	# floor underneath it still ends this particular charge.
	var ray := PhysicsRayQueryParameters3D.create(a+UP*0.097,a-UP*0.34,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.55:
		return true
	q.at = hit.position
	q.left = float(q.left)-step_m
	if age>=float(q.seen):
		q.seen = age+0.052
		if Plot.lux(self,q.at)>float(cfg.lux):
			note("lit",q.at)
			return true
	for f: Fighter in others():
		if not _valid(f) or (q.id!=0 and f.get_instance_id()!=q.id):
			continue
		if struck.has(f.get_instance_id()) and spec.form!="raise":
			continue
		var from: Vector3 = q.at+UP*0.86
		var p := brushes(f,from,float(cfg.sweep_m))
		if not is_instance_valid(p):
			continue
		var pt := p.to_global(p.to_local(from).clamp(-p.half_ext,p.half_ext))
		if pt.y-q.at.y>float(cfg.high_m) or not sees(q.at+UP*0.11,pt):
			continue
		return _rise(q,f,p,pt)
	return q.left<=0.0


func _repeat() -> void:
	if age<next_pass or not tracks.is_empty() or turns>=int(cfg.raise_n):
		return
	var best := float(cfg.raise_m)
	var d := Vector3.ZERO
	for f: Fighter in others():
		if not _valid(f):
			continue
		var delta := (skin_at(f,altar)-altar).slide(UP)
		if delta.length()<best:
			best = delta.length()
			d = delta
	if best>=float(cfg.raise_m):
		return
	turns += 1
	_send(altar,d,float(cfg.raise_m),0.54)
	next_pass = age+float(Tuning.value("combo.animation").charge_interval)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live() or (not consumed and not _ready_prop()):
		retire()
		return
	if held>=0.0:
		var line := stream(dt)
		if not line.is_empty() and tracks.is_empty() and not consumed and age>=next_pass:
			_send(feet_point(),line.dir,float(cfg.beam_m),0.76)
			next_pass = age+0.29
	if not trap.is_empty():
		var f := sprung(true)
		if is_instance_valid(f) and _valid(f):
			_send(trap.at,skin_at(f,trap.at)-trap.at,float(cfg.rune_m)+0.51,0.94,f.get_instance_id())
			trap.clear()
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Wizard or source.grabbed_by is Fighter):
		var who: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(who,source.torso.global_position)
		coat = 0.0
		note("shed")
	if not reply.is_empty():
		for f: Fighter in others():
			if _valid(f) and coat_from(f,reply) and flat_gap(f,reply.at)<=float(cfg.reach_m):
				_send(feet_point(),skin_at(f,reply.at)-reply.at,float(cfg.reach_m),0.86,f.get_instance_id())
				break
		reply.clear()
	if age>spec.duration_s:
		posts.clear()
		altar = Vector3.INF
	if altar.is_finite():
		_repeat()
	if not posts.is_empty() and age>=float(cfg.arm_s):
		for foot: Vector3 in posts:
			for f: Fighter in others():
				if _valid(f) and flat_gap(f,foot)<=1.05:
					_send(foot,skin_at(f,foot)-foot,1.47,0.84)
					posts.clear()
					break
			if posts.is_empty():
				break
	for q: Dictionary in tracks.duplicate():
		if _step(q,dt):
			tracks.erase(q)
	while not blooms.is_empty() and age-float(blooms.front().born)>0.4:
		blooms.pop_front()


func _erase(a: Vector3,b: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in tracks.duplicate():
		var p: Vector3 = a if a==b else Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if p.distance_to(q.at)<=r+0.39 and sees(p,q.at+UP*0.056):
			tracks.erase(q)
			note("lit",q.at)


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	_erase(a,b,r)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		_erase(at,at,r)
	elif school=="necromancy" and not retired and _can_seize(at,r):
		note("seized",at)
		retire()


func _can_seize(at: Vector3,r: float) -> bool:
	# The projection moves beyond the source. A later Raise pass
	# can still be stopped after the original has been consumed.
	for q: Dictionary in tracks:
		var pt: Vector3 = q.at+UP*0.086
		if pt.distance_to(at)<=r+0.39 and sees(at,pt):
			return true
	if altar.is_finite() and at.distance_to(altar+UP*0.15)<=r+0.39 and sees(at,altar+UP*0.15):
		return true
	if not _ready_prop():
		return false
	var b: Node3D = prop.body
	var here := Growth.box_of(b).get_center() if b is Breakable else b.global_position
	return here.distance_to(at)<=r+0.49


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	for x: Vector3 in posts:
		if near_flat(at,x,0.96):
			return x
	if altar.is_finite() and near_flat(altar,at,cfg.raise_m):
		return altar
	return Vector3.INF


func busy() -> bool:
	return not tracks.is_empty() or not blooms.is_empty() or not posts.is_empty() or altar.is_finite() or not reply.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	_return_prop()
	held = -1.0
	coat = 0.0
	tracks.clear()
	posts.clear()
	reply.clear()
	trap.clear()
	altar = Vector3.INF
	if is_instance_valid(post) and not post.is_queued_for_deletion():
		post.caster = null
		post.retire()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	Shape.paint(self,out)
