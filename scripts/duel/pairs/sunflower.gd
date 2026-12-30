extends "res://scripts/duel/pairs/living_scale.gd"
## Every bloom shares the drawing's one Glare ledger. Later pulses
## still reveal illusions. Only exposed stalks can be cut or burned.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Glare := preload("res://scripts/duel/pairs/glare_flash.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const DAY := Color("fffce2")
const GOLD := Color("ffbc3a")
const STEM := Color("417d36")
var flowers := []
var flares := []
var planted := 0
var read_at := 0.0


func palette() -> Array:
	return [STEM,Color("a1e443"),DAY,GOLD]


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _plant(a: Vector3,h: float,cap := false) -> void:
	if not a.is_finite() or planted>=int(cfg.flowers) or not sees(a+UP*0.09,a+UP*h):
		return
	for q: Dictionary in flowers:
		if q.at.distance_to(a)<0.76:
			return
	var n := 1 if spec.form=="burst" else Tuning.i("combo.life_light.flashes")
	var aim := flat_aim()
	flowers.append({"at":a,"tip":a+UP*h,"h":h,"cap":cap,"d":aim,"born":age,"due":age+float(cfg.notice_s),"left":n,"n":planted})
	planted += 1
	note("planted",a)
	if planted==1:
		cue("root_creep",a)


func _pod(a: Vector3) -> void:
	var foot := ground(a,4.76)
	if not foot.is_finite():
		return
	var d := (source.torso.global_position-foot).slide(UP).normalized()
	var front := ground(foot+UP*0.09+d*minf(float(cfg.offset_m),flat_gap(source,foot)*0.47))
	if front.is_finite() and sees(foot+UP*0.34,front+UP*0.34):
		_plant(front,float(cfg.high_m))
	else:
		_plant(foot,float(cfg.high_m))


func received(_f: Fighter,_p: VoxelPart,at: Vector3,_d: Vector3,_k: float) -> void:
	if spec.form in ["bolt","burst"]:
		_pod(at)


func aid(_f: Fighter,p: VoxelPart,_flat: Vector3) -> void:
	_pod(p.global_position)


func on_surface(hit: Dictionary,_k: float) -> void:
	_pod(hit.at+hit.get("normal",UP)*0.12)


func imbue() -> void:
	super()
	var eye := Garden.Sight.point(source)
	if eye.is_finite():
		_plant(eye+UP*0.25,0.41,true)


func _sweep(q: Dictionary) -> void:
	if q.get("planted",false) and not flowers.any(func(stem):return stem.at==q.at and not stem.cap):
		return
	super(q)


func setup_site(q: Dictionary) -> void:
	q["planted"] = spec.form in ["wall","raise","rune"]
	match spec.form:
		"nova":
			for a: Vector3 in ring(6,1.56):
				_plant(a,float(cfg.high_m))
		"wall","rune","raise":
			_plant(q.at,float(cfg.tall_m if spec.form=="raise" else cfg.high_m))


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty() or planted>=int(cfg.flowers):
		return
	var a: Vector3 = jet.from
	var d: Vector3 = jet.dir
	var distance := 1.13+1.62*planted
	if distance<a.distance_to(jet.to):
		var foot := ground(a+d*distance,5.1)
		if foot.is_finite() and sees(a,foot+UP*0.29):
			_plant(foot,float(cfg.high_m))


func _face(q: Dictionary) -> void:
	if q.cap:
		var eye := Garden.Sight.point(source)
		if not eye.is_finite() or coat<=0.0:
			flowers.erase(q)
			return
		q.at = eye+UP*0.25
		q.tip = q.at+UP*float(q.h)
		q.d = Garden.direction(self,source)
		return
	var best := float(cfg.read_m)*1.53
	for f: Fighter in others():
		if not eligible(f):
			continue
		var eye := Garden.Sight.point(f)
		var gap := eye.distance_to(q.tip)
		if gap>best or gap<0.02 or not sees(q.tip,eye):
			continue
		best = gap
		q.d = (eye-q.tip).normalized()
		note("watching",f.get_instance_id())


func _flash(q: Dictionary) -> void:
	var at: Vector3 = q.tip
	var reach := float(cfg.read_m)
	var span := float(cfg.glare_s)*Tuning.f("combo.payload_share")
	var head: Vector3 = q.d
	# Cut each revealing spoke at the first solid. A later pulse
	# never has to dazzle a player in order to reveal an illusion.
	for j in 12:
		var to := at+flat_aim().rotated(UP,TAU*j/12.0)*reach
		var ray := PhysicsRayQueryParameters3D.create(at,to,MASK)
		var h := get_world_3d().direct_space_state.intersect_ray(ray)
		Contacts.light(self,at,h.get("position",to))
	for f: Fighter in others():
		if not eligible(f):
			continue
		var eye := Garden.Sight.point(f)
		if not eye.is_finite() or eye.distance_to(at)>reach or not sees(at,eye):
			continue
		if q.cap and head.dot(at.direction_to(eye))<0.32:
			continue
		Contacts.light(self,at,eye,f)
		note("revealed",f.get_instance_id())
		if Tuning.i("combo.zone_control_hits")>0 and mobile(f) and Glare.flash(self,at,reach,span,1.0,false,f)>0:
			note("dazzled",f.get_instance_id())
	flares.append({"a":at,"d":head,"born":age})
	q.left -= 1
	q.due = age+Tuning.f("combo.life_light.period_s")
	note("pulsed",q.left)
	cue("snow_glint",at)
	if int(q.left)<=0:
		flowers.erase(q)
		note("wilt",q.n)


func upkeep(_dt: float) -> void:
	var scan := age>=read_at
	if scan:
		read_at = age+float(cfg.turn_s)
	for q: Dictionary in flowers.duplicate():
		if scan or q.cap or age>=float(q.due):
			_face(q)
		if age>=float(q.due) and flowers.has(q):
			_flash(q)
	flares = flares.filter(func(q):return age-float(q.born)<0.32)


func _snip(a: Vector3,b: Vector3,r: float,why: String) -> void:
	if retired:
		return
	for q: Dictionary in flowers.duplicate():
		var hit := Geometry3D.get_closest_points_between_segments(a,b,q.at+UP*0.067,q.tip)
		if hit[0].distance_to(hit[1])>r+float(cfg.leaf_m) or not sees(hit[0],hit[1]):
			continue
		flowers.erase(q)
		if q.cap:
			coat = 0.0
		note(why,q.n)
		cue("root_snap",hit[1])
		splash(hit[1],UP,8,1.67,0.055,palette(),0.45)


func shade(at: Vector3,r: float) -> void:
	_snip(at,at+UP*0.074,r,"smothered")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_snip(a,b,r,"snipped")


func flame(at: Vector3,r: float) -> void:
	_snip(at,at+UP*0.074,r,"burnt")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("burnt",at)


func extra() -> bool:
	return not flowers.is_empty() or not flares.is_empty()


func stop_all() -> void:
	flowers.clear()
	flares.clear()


func glows() -> Array:
	var lamps := []
	for q: Dictionary in flares:
		lamps.append({"at":q.a,"e":0.68 if quiet else 2.39,"r":float(cfg.read_m),"c":DAY})
	return lamps


func details(out: Array) -> void:
	if held>=0.0 and not retired and not jet.is_empty():
		for segment in 8:
			var stem_a: Vector3 = jet.from.lerp(jet.to,segment/8.0)
			var stem_b: Vector3 = jet.from.lerp(jet.to,(segment+1)/8.0)
			Ink.line(out,stem_a,stem_b,0.084,GOLD if segment%4==1 else DAY,1.09)
	var t := 0.0 if quiet else age
	for q: Dictionary in flowers:
		var a: Vector3 = q.at
		var b: Vector3 = q.tip
		var normal: Vector3 = q.d
		if normal.length_squared()<0.01:
			normal = flat_aim()
		var side := normal.cross(UP if absf(normal.y)<0.9 else Vector3.RIGHT).normalized()
		var u := clampf((age-float(q.born))*4.19,0.0,1.0)
		var tip := a.lerp(b,u)
		var seed_glow := 1.0-clampf((float(q.due)-age)*2.61,0.0,1.0)
		var stem := a.lerp(tip,0.54)+side*0.073*sin(t*3.1+int(q.n))
		Ink.line(out,a,stem,0.084,STEM)
		Ink.line(out,stem,tip,0.071,STEM)
		for j: int in [-1,1]:
			Ink.line(out,stem,stem+side*j*0.26+UP*0.14,0.126,Color("97da43"))
		for i in 10:
			var d := side.rotated(normal,TAU*i/10.0)
			var edge := tip+d*(0.32+0.12*seed_glow)*u+normal*0.08
			Ink.line(out,tip,edge,0.119,GOLD,0.63)
			Ink.line(out,edge,edge+d*0.089,0.088,DAY,0.49+seed_glow)
		out.append(VoxelShape.cube(tip+normal*0.087,0.19,DAY,0.64+seed_glow))
	for q: Dictionary in flares:
		var a: Vector3 = q.a
		var u := clampf((age-float(q.born))/0.32,0.0,1.0)
		for j in 10:
			var d := flat_aim().rotated(UP,TAU*j/10.0)+UP*0.43*sin(j*3.74)
			Ink.line(out,a+d*u,a+d*(0.56+u),0.067*(1.0-u),DAY,0.86)
