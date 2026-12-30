extends "res://scripts/duel/pairs/fire_front.gd"
## Real water is the lamp. The front keeps its dry knockback, while
## wet bodies or puddles can light a second victim beside the arc.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Pulse := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Fork := preload("res://scripts/duel/pairs/arc_path.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const WHITE := Color("fffdea")
var bubbles := []
var dark := []
var seams := {}


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[SKY,MINT],"light":WHITE,"sparks":[WHITE,MINT],"n":14}


func water(_at: Vector3,_r: float) -> void: pass
func arcane(_at: Vector3,_r: float) -> void: pass
func _control(_f: Fighter,_k: float) -> void: pass


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func shade(at: Vector3,r: float) -> void:
	if not retired:
		dark.append({"at":at,"r":r+0.32,"end":age+float(cfg.dark_s)})


func _shaded(at: Vector3) -> bool:
	for q: Dictionary in dark:
		if age<q.end and at.distance_to(q.at)<=q.r and sees(q.at,at):
			return true
	return false


func _dazzle(f: Fighter,a: Vector3,own: bool) -> void:
	if not eligible(f) or controlled.has(f.get_instance_id()) or not is_instance_valid(f.torso):
		return
	var eye := Garden.Sight.point(f)
	var dir := a.direction_to(eye)
	if not eye.is_finite() or not sees(a,eye) or _shaded(eye):
		return
	if not own and f.torso.global_position.distance_to(a)>Tuning.f("combo.water_flash.radius_m"):
		return
	if not own and (DuelWard.covers(f,dir) or spec.form=="imbue"):
		return
	if Knockback.guarded(f) or f.state!="stand" or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var id := f.get_instance_id()
	controlled[id] = true
	var lens := preload("res://scripts/duel/pairs/lens_sink.gd").nearest(self,a,eye,true)
	if not lens.is_empty():
		lens.cast.consume_path(self,lens)
		return
	var info: Dictionary = Tuning.value("light.glare")
	var span := minf(float(info.limit_s),float(cfg.blink_s))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<=0.05 or not RuneTrap.claim_control(f,span):
		return
	home.blind(f,span)
	if f is Creature:
		f.stagger = maxf(f.stagger,minf(span,0.15))
	elif home.room.mine(f) and DisplayServer.get_name()!="headless":
		var mask := Veil.over(home,home.room,f,info,span,quiet)
		mask.layers = MagisterCam.caster_layer(f.slot)
		(mask.material_override as ShaderMaterial).set_shader_parameter("rime",Color("bdfdf1"))
	Pulse.light(self,eye-UP*0.16,eye,f)
	note("blink",id)


func _burst_light(a: Vector3,wearer: Fighter = null) -> void:
	if muted or retired or not a.is_finite() or _shaded(a):
		return
	var key := a.snapped(Vector3.ONE*0.76)
	if is_instance_valid(wearer):
		_dazzle(wearer,a,true)
	if float(seams.get(key,-1.0))>age:
		return
	seams[key] = age+float(cfg.strobe_s)
	bubbles.append({"at":a,"born":age})
	note("bubble",a)
	cue("snow_glint",a)
	var radius := Tuning.f("combo.water_flash.radius_m")
	for j in 6:
		var b := a+flat_aim().rotated(UP,j*TAU/6.0)*radius+UP*0.69
		if sees(a,b):
			Pulse.light(self,a,b)
	for f: Fighter in others():
		if f!=wearer:
			_dazzle(f,a,false)


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	if Fork.wet(self,f):
		_burst_light(pt,f)
	elif spec.form=="imbue" and Fork.wet(self,source):
		_burst_light(source.torso.global_position,f)
	else:
		note("dry",f.get_instance_id())
	return true


func _feed(q: Dictionary,old: float,now: float) -> void:
	if muted or retired or spec.form=="imbue":
		return
	var a: Vector3 = q.from
	var d: Vector3 = q.dir
	for pool: Dictionary in home.water_floor.pools:
		var spot: Vector3 = pool.at
		if pool.left<=0.0 or not home.soaked(spot):
			continue
		var diff := spot-a
		var r := float(pool.r)
		var metres := diff.slide(UP).length() if q.ring else diff.dot(d)
		if metres<old-r-0.49 or metres>now+r+0.22 or absf(diff.y)>2.39:
			continue
		if not q.ring and diff.slide(d).slide(UP).length()>float(cfg.front_m)+r:
			continue
		var lamp := spot+UP*0.14
		if _path(a,lamp)>0.0:
			_burst_light(lamp)
	# Other casts can own a live surface without a RoomWater pool.
	for i: int in (10 if q.ring else 1):
		var sample: Vector3 = a+flat_aim().rotated(UP,i*TAU/10.0)*now if q.ring else q.at
		var floor_at := ground(sample,2.36)
		if floor_at.is_finite() and home.soaked(floor_at) and _path(a,floor_at+UP*0.18)>0.0:
			_burst_light(floor_at+UP*0.14)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	bubbles = bubbles.filter(func(q):return age-q.born<float(cfg.pop_s))
	dark = dark.filter(func(q):return age<q.end)
	for k: Vector3 in seams.keys():
		if age>seams[k]:
			seams.erase(k)


func active() -> bool:
	return super() or not bubbles.is_empty()


func retire() -> void:
	bubbles.clear()
	dark.clear()
	seams.clear()
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	for i in 3:
		var d := flat_aim().rotated(UP,seed+i*TAU/3.0)
		var top := at+d*0.131+UP*k*(0.69+0.082*sin(t*3.1+i))
		Ink.line(out,at+d*0.08,top,0.057,MINT,0.86)
		out.append(VoxelShape.cube(top,0.114,WHITE,1.18))


func _details(out: Array,t: float) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		var ray_in: Vector3 = jet.from
		var ray_out: Vector3 = jet.to
		var ray_len := ray_in.distance_to(ray_out)
		if ray_len>0.01:
			var ray_axis := ray_in.direction_to(ray_out)
			var ray_side := ray_axis.cross(UP).normalized() if absf(ray_axis.y)<0.93 else Vector3.RIGHT
			var ray_steps := clampi(ceili(ray_len/0.099),1,176)
			for ray_i: int in ray_steps:
				var ray_pt := ray_in.lerp(ray_out,(ray_i+0.5)/ray_steps)
				out.append(VoxelShape.cube(ray_pt,0.102,MINT if ray_i%5 else WHITE,1.03))
				if ray_i%11==6:
					var mist_side := ray_side.rotated(ray_axis,t*2.84+ray_i)
					for pearl_sign: int in [-1,1]:
						out.append(VoxelShape.cube(ray_pt+mist_side*pearl_sign*0.107,0.079,SKY,0.93))
	super(out,t)
	for q: Dictionary in bubbles:
		var u := clampf((age-float(q.born))/float(cfg.pop_s),0,1)
		for i in 18:
			var d := flat_aim().rotated(UP,i*2.39)
			var rise := sin(u*PI)*(0.27+0.18*(i%4))
			var r := (0.219+0.26*(i%5))*(1.0-u)
			var at: Vector3 = q.at+d*r+UP*rise
			var k := 0.081+0.038*(i%3)
			out.append(VoxelShape.cube(at,k,WHITE if i%2 else MINT,1.49))
			if i%3==1:
				Ink.line(out,at,at+d*0.12+UP*0.18,0.049,SKY,1.03)
