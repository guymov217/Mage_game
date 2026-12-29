extends "res://scripts/duel/pairs/relay_light.gd"
## The first needle never obscures a trace or takes control. A later
## visible exposure spends the adaptation once, including across casters.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const Iris := preload("res://scripts/duel/pairs/iris_art.gd")
const PUPIL := &"ord_adapted"
const SHADE := &"ord_iris_shield"
var eyes := {}
var puffs := []
var spent := {}
var reply := {}
var fixtures := []
var quiet := false
var next_read := 0.0


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	fixtures = Lamps.fixtures(court)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Iris.GOLD,Iris.SMOKE], "sparks":[Iris.GOLD], "light":Iris.SMOKE, "n":9}


func _lit(f: Fighter) -> bool:
	var eye := Sight.point(f)
	for lamp_: Light3D in fixtures:
		if not is_instance_valid(lamp_) or not lamp_.is_visible_in_tree() or lamp_.light_energy <= 0.0:
			continue
		var reach := float(cfg.lamp_m)
		if lamp_ is OmniLight3D:
			reach = minf(reach, lamp_.omni_range)
		elif lamp_ is SpotLight3D:
			reach = minf(reach, lamp_.spot_range)
			if (-lamp_.global_basis.z).angle_to(lamp_.global_position.direction_to(eye)) > deg_to_rad(lamp_.spot_angle):
				continue
		if eye.distance_to(lamp_.global_position) < reach and Sight.sees(self,f,lamp_.global_position):
			return true
	return false


func _ready_eyes(f: Fighter) -> bool:
	if not _light_target(f) or not f.alive or Knockback.guarded(f) or spent.has(f.get_instance_id()):
		return false
	if f is Creature and (f.boss or int(f.memory.get("summoner",-1)) == source.slot):
		return false
	return not f.has_meta(SHADE) and Sight.point(f).is_finite()


func _prime(f: Fighter) -> void:
	if not _ready_eyes(f):
		return
	var id := f.get_instance_id()
	if not eyes.has(id):
		if f.has_meta(PUPIL):
			return
		f.set_meta(PUPIL,self)
		eyes[id] = {"f":f,"lit":_lit(f),"born":age}
		note("adapted",id)
	eyes[id]["end"] = age + Tuning.f("combo.dark_adapt.linger_s")


func _drop(id: int) -> void:
	var f: Fighter = eyes[id].f if is_instance_valid(eyes[id].f) else null
	if f != null and f.has_meta(PUPIL) and f.get_meta(PUPIL) == self:
		f.remove_meta(PUPIL)
	eyes.erase(id)


func _puff(at: Vector3, follow: Fighter = null) -> void:
	if not at.is_finite():
		return
	var stop := age + Tuning.f("combo.dark_adapt.duration_s")
	if spec.form == "beam":
		puffs.clear()
	if puffs.size() >= 8:
		puffs.pop_front()
	puffs.append({"at":at,"follow":follow,"moves":follow != null,"born":age,"end":stop})
	note("puff",at)


func focus(hit: Dictionary, at: Vector3, dir: Vector3, k: float) -> void:
	var f: Fighter = hit.get("fighter")
	if f == null:
		if not hit.is_empty():
			var a := at-dir*0.11
			if (hit.get("n",Vector3.ZERO) as Vector3).y > 0.68 and sees(a,a+UP*1.43):
				a += UP*1.43
			_puff(a)
		return
	var p: VoxelPart = hit.get("part")
	if not _light_target(f) or not is_instance_valid(p) or p.fighter != f:
		return
	if f is Creature and int(f.memory.get("summoner",-1)) == source.slot:
		return
	var id := f.get_instance_id()
	if struck.has(id):
		if spec.form == "beam" and _ready_eyes(f):
			_puff(Sight.point(f))
			_prime(f)
		return
	var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,Iris.SMOKE)
	if h == null:
		return
	h.heat = 0.2
	note("pressure",id)
	if spec.form == "imbue":
		note("returned",id)
	if _ready_eyes(f):
		_puff(Sight.point(f),f if spec.form == "raise" else null)
		_prime(f)


func imbue() -> void:
	super()
	if source.has_meta(PUPIL):
		var prev: Variant = source.get_meta(PUPIL)
		if is_instance_valid(prev):
			prev._drop(source.get_instance_id())
	source.set_meta(SHADE,self)
	note("shield",source.get_instance_id())


func _shed(h: HitEvent,_p: VoxelPart) -> void:
	reply = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func _unshade() -> void:
	if is_instance_valid(source) and source.has_meta(SHADE) and source.get_meta(SHADE) == self:
		source.remove_meta(SHADE)


func _dazzle(id: int, lamp_hit: bool) -> void:
	var f: Fighter = eyes[id].f
	if not _ready_eyes(f):
		return
	spent[id] = true
	_drop(id)
	var span := Tuning.f("combo.dark_adapt.step_out_s") if lamp_hit else float(cfg.blind_s)*Tuning.f("combo.dark_adapt.blind_mult")
	span *= clampf(home.room.dazes(f),0.0,1.0)
	if span < 0.08 or home.blinded(f) or Tuning.i("combo.zone_control_hits") < 1 or not RuneTrap.claim_control(f,span):
		return
	home.blind(f,span)
	if not f is Creature and home.room.mine(f) and DisplayServer.get_name() != "headless":
		var v := Veil.over(home,home.room,f,Tuning.value("light.glare"),span,quiet)
		v.layers = MagisterCam.caster_layer(f.slot)
		(v.material_override as ShaderMaterial).set_shader_parameter("rime",Color("a99174"))
	note("lamp" if lamp_hit else "dazzled",id)
	note("duration",span)


func _expose(origin: Vector3, at: Vector3, radius: float, skin: Fighter, clear: bool) -> void:
	if retired or not at.is_finite():
		return
	var ray := skin != null
	var front := origin if origin.is_finite() else at
	var r := Tuning.f("combo.dark_adapt.radius_m")
	for id: int in eyes.keys():
		var f: Fighter = eyes[id].f if is_instance_valid(eyes[id].f) else null
		if not _ready_eyes(f) or age >= float(eyes[id].end):
			continue
		var eye := Sight.point(f)
		var near_pt := Geometry3D.get_closest_point_to_segment(eye,front,at) if ray and not front.is_equal_approx(at) else at
		if (f != skin and eye.distance_to(near_pt) > r+radius) or not sees(eye,near_pt):
			continue
		var lamp_at := front if ray or near_pt.distance_to(eye)<0.61 else near_pt
		if DuelWard.covers(f,lamp_at.direction_to(eye)) or not Sight.sees(self,f,lamp_at):
			continue
		_dazzle(id,false)
	if clear:
		for q: Dictionary in puffs.duplicate():
			var point := at if front.is_equal_approx(at) else Geometry3D.get_closest_point_to_segment(q.at,front,at)
			if point.distance_to(q.at) <= r+radius and sees(point,q.at):
				puffs.erase(q)
				note("lifted",point)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	_expose(a,b,width,skin,true)


func felt(school: String,at: Vector3,r: float,_energy: float,from: Vector3) -> void:
	if school=="light":
		_expose(from,at,r,null,true)


func flame(at: Vector3,r: float) -> void:
	_expose(at,at,r,null,false)


func shatter(_at: Vector3,_r: float) -> void: pass


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if coat <= 0.0:
		_unshade()
	if not reply.is_empty():
		for item: Array in near(reply.at,float(cfg.coat_m)):
			if coat_from(item[0],reply):
				relay(item[0],reply.at,false)
				break
		reply.clear()
	if age < next_read:
		return
	next_read = age + float(cfg.scan_s)
	for q: Dictionary in puffs.duplicate():
		if age >= float(q.end) or (q.moves and (not is_instance_valid(q.follow) or not _ready_eyes(q.follow))):
			puffs.erase(q)
			continue
		if q.moves:
			q.at = Sight.point(q.follow)
		for f: Fighter in others():
			if not _ready_eyes(f) or (spec.form=="imbue" and not struck.has(f.get_instance_id())):
				continue
			var eye := Sight.point(f)
			if eye.distance_to(q.at) <= Tuning.f("combo.dark_adapt.radius_m") and sees(eye,q.at) and not DuelWard.covers(f,flat_aim()):
				_prime(f)
	for id: int in eyes.keys():
		var q: Dictionary = eyes[id]
		if age >= float(q.end) or not is_instance_valid(q.f) or not _ready_eyes(q.f) or not q.f.has_meta(PUPIL) or q.f.get_meta(PUPIL) != self:
			_drop(id)
			continue
		var bright := _lit(q.f)
		if bright and not q.lit:
			_dazzle(id,true)
		q.lit = bright


func busy() -> bool:
	return super() or not eyes.is_empty() or not puffs.is_empty() or not reply.is_empty()


func retire() -> void:
	if retired:
		return
	_unshade()
	for id: int in eyes.keys():
		_drop(id)
	puffs.clear()
	reply.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	paint_light(out,Iris.GOLD)
	Iris.paint(self,out)
