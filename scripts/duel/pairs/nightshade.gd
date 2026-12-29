extends "res://scripts/duel/pairs/loom_wisp.gd"
## The dark carrier pays for the contact. The ground mark waits, then
## tests a real foot again. It cannot wound the body a second time.
const Ring := preload("res://scripts/duel/pairs/nightshade_view.gd")
const BERRY := Color("ab65c2")
const LEAF := Color("48496a")
const THORN := Color("20182a")
var shoots := {}
var bitten := {}


func busy() -> bool:
	return super() or not shoots.is_empty() or not bitten.is_empty()


func bolt() -> void:
	var p := throw_body("shadow",budget,_arrived.bind(1.0),_pod,ev.tip,ev.aim_dir,by_size("wisp_mps"))
	if p!=null:
		Wisp.launch(self,p)


func _pod(t: float,speed: float) -> Array:
	var out := []
	for i in 14:
		var u := i/13.0
		var a := TAU*u+(0.0 if _quiet else 3.8*t)
		var spine := Vector3(cos(a),sin(a),0.0)
		var at := Vector3.BACK*(u*minf(1.17,0.13+speed*t)-0.16)
		out.append(VoxelShape.cube(at,0.165-u*0.083,THORN,0.0))
		out.append(VoxelShape.cube(at+spine*0.125,0.108,BERRY if look.bright or i%4==0 else LEAF,0.0))
		if look.haze:
			out.append(VoxelShape.cube(at+spine*0.217,0.052,Night.INK[3],0.0))
	return out


func plume(q: Dictionary) -> void:
	if q.kind in ["touch","floor","burst","nova"]:
		q.end = age+0.53
	if q.kind=="burst":
		var p: Vector3 = q.foot+flat_aim()*float(cfg.fan_m)*0.59
		var foot := ground(p+UP*0.31)
		if foot.is_finite() and sees(q.at,foot+UP*0.53):
			q.at = foot+UP
			q.foot = foot


func _rider(f: Fighter,_p: VoxelPart,_h: HitEvent,at: Vector3,_k: float) -> void:
	if f.has_meta(Ring.KEY) or (f is Creature and f.boss):
		return
	var p := Growth.lowest(f)
	if not is_instance_valid(p):
		return
	var foot := ground(p.global_position)
	if not foot.is_finite() or not sees(foot+UP*0.11,p.global_position) or not sees(at,p.global_position):
		return
	var id := f.get_instance_id()
	shoots[id] = {"f":f,"id":id,"at":foot,"due":age+float(cfg.prick_s)}
	home.scar.mark(foot,0.31,"soil")
	note("shoot",foot)
	cue("root_creep",foot)


func _prick(q: Dictionary) -> void:
	shoots.erase(q.id)
	var f: Fighter = q.f
	var foot: Vector3 = q.at
	if not is_instance_valid(f) or not home.can_hit(f) or not f.alive or DuelDodge.passing(f) or f.has_meta(Ring.KEY):
		return
	var p := brushes(f,foot+UP*0.11,float(cfg.tread_m))
	if p==null or (not f is Creature and f.in_air()) or p.global_position.y-p.half_ext.y>foot.y+0.46 or not sees(foot+UP*0.11,p.global_position):
		note("escaped",q.id)
		return
	var span := Tuning.f("combo.nightshade.duration_s")*Tuning.f("combo.payload_share")*clampf(home.room.dazes(f),0.0,1.0)
	span = minf(span,Tuning.f("rune.control_max_s"))
	if Tuning.i("combo.zone_control_hits")<1 or span<=0.06 or Knockback.guarded(f) or not RuneTrap.claim_control(f,span):
		note("resisted",q.id)
		return
	# Store the shared geometry only. Do not set a generic blind flag.
	var aperture := {"owner":get_instance_id(),"radius":2.7}
	f.set_meta(Ring.KEY,aperture)
	q.view = aperture
	q.born = age
	q.end = age+span
	q.mask = null
	if f is Creature:
		f.stagger = maxf(f.stagger,minf(span*0.23,0.21))
	elif home.room.mine(f) and DisplayServer.get_name()!="headless":
		var mask := Ring.new()
		mask.layers = MagisterCam.caster_layer(f.slot)
		add_child(mask)
		q.mask = mask
	bitten[q.id] = q
	note("prick",q.id)
	cue("root_burst",foot)


func _cure(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(Ring.KEY) and is_same(q.f.get_meta(Ring.KEY),q.view):
		q.f.remove_meta(Ring.KEY)
	if is_instance_valid(q.mask):
		q.mask.hide()
		q.mask.queue_free()
	bitten.erase(q.id)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in shoots.values():
		if age>=float(q.due):
			_prick(q)
	for q: Dictionary in bitten.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not q.f.has_meta(Ring.KEY) or not is_same(q.f.get_meta(Ring.KEY),q.view):
			_cure(q)
			continue
		var u := (age-float(q.born))/(float(q.end)-float(q.born))
		var k := smoothstep(0.0,0.63,u)*(1.0-smoothstep(0.78,1.0,u))
		q.view.radius = lerpf(2.7,Tuning.f("combo.nightshade.view_min"),k)
		if is_instance_valid(q.mask):
			q.mask.close_ring(q.view.radius,k*float(cfg.calm_edge if _quiet else cfg.edge))


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="life":
		return
	for q: Dictionary in bitten.values():
		if is_instance_valid(q.f) and brushes(q.f,at,r)!=null and sees(at,Brow.point(q.f)):
			_cure(q)
			note("antidote",q.id)
			cue("prism_split",at)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in shoots.values():
		if near_flat(q.at,at,r+0.23) and absf(at.y-q.at.y)<r+0.62 and sees(at,q.at+UP*0.12):
			shoots.erase(q.id)
			note("scorched",q.at)
			splash(q.at,UP,11,1.71,0.051,[THORN,BERRY],0.03)
	for q: Dictionary in mounts:
		if q.kind in ["wall","raise","coat"] and (q.at as Vector3).distance_to(at)<=r+0.78 and sees(at,q.at):
			q.alive = false
			posts.erase(q.foot)
			if q.kind=="raise":
				rise = Vector3.INF
			if q.kind=="coat":
				coat = 0.0
			note("scorched",q.at)
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at)<=r:
		trap.clear()
		note("scorched",at)


func retire() -> void:
	for q: Dictionary in bitten.values():
		_cure(q)
	shoots.clear()
	super()


func _exit_tree() -> void:
	for q: Dictionary in bitten.values():
		_cure(q)
	super()


func _briar(out: Array,base: Vector3,side: Vector3,h: float,w: float) -> void:
	for i in 11:
		var u := i/10.0
		var branch := side * (-1.0 if i%2 else 1.0)
		var pt := base+UP*h*u+branch*w*0.14
		out.append(VoxelShape.cube(pt,maxf(0.09,h*0.127),THORN,0.0))
		if i%3==1:
			out.append(VoxelShape.cube(pt+branch*w*0.51,w*0.53,BERRY,0.14))
		for j in 3:
			out.append(VoxelShape.cube(pt+(branch*w+UP*h*0.15)*j/3.0,0.115-0.024*j,LEAF,0.0))


func paint(out: Array) -> void:
	super(out)
	var side := flat_aim().cross(UP)
	for q: Dictionary in mounts:
		if not q.alive or q.kind=="touch":
			continue
		var h := 0.53
		if q.kind=="wall":
			h = 0.67 if posts.find(q.foot)%2==0 else 1.57
		elif q.kind=="raise":
			h = 1.79
		var base: Vector3 = q.foot if q.kind!="coat" else q.at-UP*0.25
		var grow := clampf((age-float(q.start))/0.27,0.17,1.0)
		_briar(out,base,side,h*grow,0.33)
		if q.kind=="raise":
			for d: float in [-1.0,1.0]:
				_briar(out,base+side*0.49*d,side,grow,0.31)
	for q: Dictionary in shoots.values():
		var rise := 1.0-clampf((float(q.due)-age)/float(cfg.prick_s),0.0,1.0)
		for j in 3:
			var dir := side.rotated(UP,TAU*j/3.0)
			_briar(out,q.at+dir*0.31,dir,0.1+rise*0.47,0.19)
	for q: Dictionary in bitten.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			var eye := Brow.point(q.f)
			if eye.is_finite():
				for j in 9:
					var offset := side.rotated(UP,TAU*j/9.0)*0.208
					out.append(VoxelShape.cube(eye+offset,0.059,BERRY,0.15))
