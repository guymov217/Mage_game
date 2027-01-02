extends "res://scripts/duel/pairs/relay_light.gd"
## The ray ends in a black sun (black_sun.gd): the hall's lamps go out, everybody is a dark figure with a turning shadow, and its
## last ring of fire dazzles whoever looks at it, the caster too. Three seconds to turn away, stand behind something, or break it
## with light. Shadow turns the ray aside before it opens. The Imbue is a thin rim round the head: strike him from in front and
## it is you who is dazzled; it also keeps the Dark Stare off him.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const Sun := preload("res://scripts/duel/pairs/black_sun.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const SHADE := &"ord_iris_shield"
const GOLD := Color("ffc65a")
const COAL := Color("0d0b0c")
var suns: Array = []
var reply := {}
var quiet := false
var opened := false


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[COAL,GOLD], "sparks":[GOLD], "light":GOLD, "n":9}


# ------------------------------------------------------------------------------------------------ where it hangs

func _open(at: Vector3, how: Dictionary) -> Sun:
	if retired:
		return null
	var foot := ground(at+UP*0.3)
	if not foot.is_finite():
		foot = Vector3(at.x,source.ground_level,at.z)
	var s := Sun.new()
	add_child(s)
	s.open(self,foot,(source.torso.global_position-foot).slide(UP).normalized(),how)
	suns.append(s)
	opened = true
	note("black_sun",s.at)
	cue("fire_in",s.at)
	return s


## It opens where the ray ends, once in a cast: before a man it circles him, on a wall it circles the place struck.
func _land(at: Vector3, f: Fighter) -> void:
	match spec.form:
		"burst":
			if not opened:
				_open(source.torso.global_position+flat_aim()*1.9,{"r":float(cfg.small_r),"high":2.1,"ring":0.35,"turn":TAU*0.5,"life":float(cfg.small_s),"reach":float(cfg.small_reach_m),"lamps":8.0})
		"beam":
			if not opened:
				_open(at,{"r":float(cfg.sun_r)*0.75,"high":2.5,"ring":1.2,"turn":TAU*0.4,"life":Tuning.f("combo.dark_adapt.duration_s")+float(cfg.warn_s)})
			else:
				var foot := ground(at+UP*0.3)
				for s: Sun in suns:
					if s.live() and not s.closing and foot.is_finite():
						s.mid = s.mid.move_toward(foot,float(cfg.drag_mps)*float(cfg.beat_s))
		"rune":
			if not opened:
				_open(at,{"born":float(cfg.step_s),"r":float(cfg.sun_r)*0.85,"high":2.6,"ring":1.7,"turn":TAU/3.0,"life":Tuning.f("combo.dark_adapt.duration_s")})
		"bolt":
			if not opened:
				var far := (at-source.torso.global_position).slide(UP)
				_open(source.torso.global_position+far.limit_length(float(cfg.far_m)),{"r":float(cfg.sun_r),"high":3.0,"ring":2.0,"turn":TAU/3.0,"life":Tuning.f("combo.dark_adapt.duration_s")})
	if is_instance_valid(f):
		note("adapted",f.get_instance_id())


func wall() -> void:
	posts = row(int(cfg.wall_n),float(cfg.band_m))
	lasting = true
	var mid := spot_ahead()
	if mid.is_finite():
		_open(mid,{"born":0.2,"r":1.05,"high":1.35,"ring":0.0,"band":float(cfg.band_m),"across":flat_aim().cross(UP),"life":Tuning.f("combo.dark_adapt.duration_s"),"reach":float(cfg.small_reach_m)+1.0})


func nova() -> void:
	super()
	_open(source.torso.global_position,{"follow":source,"r":float(cfg.sun_r),"high":3.1,"ring":0.0,"life":Tuning.f("combo.dark_adapt.duration_s"),"reach":float(cfg.nova_reach_m)})


func raise() -> void:
	super()
	var at := spot_ahead()
	if at.is_finite():
		_open(at,{"r":float(cfg.sun_r)*1.1,"high":3.3,"ring":0.0,"rises":1.6,"life":float(cfg.raise_s)})


func imbue() -> void:
	super()
	source.set_meta(SHADE,self)
	note("shield",source.get_instance_id())


func focus(hit: Dictionary, at: Vector3, dir: Vector3, k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if f == null:
		_land(at-dir*0.3,null)
		return
	if not is_instance_valid(p) or p.fighter != f or not _light_target(f):
		return
	if f is Creature and int(f.memory.get("summoner",-1)) == source.slot:
		return
	var id := f.get_instance_id()
	if struck.has(id):
		_land(f.torso.global_position,null)
		return
	var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,GOLD)
	if h == null:
		return
	h.heat = 0.2
	note("pressure",id)
	if spec.form == "imbue":
		note("returned",id)
	_land(f.torso.global_position,f)


## The sun of the Raise burns whoever stands under it once; it does not hunt.
func lamp_light(f: Fighter, _dt: float) -> void:
	if age > _optic_next:
		_optic_next = age+float(cfg.beat_s)
		if not struck.has(f.get_instance_id()):
			relay(f,suns[0].at if not suns.is_empty() else lamp,false)


# ------------------------------------------------------------------------------------------------ who looks at it

## The ring of fire: whoever has it before his eyes, at that instant and with nothing between. The caster is no exception.
func look_at_me(s: Sun) -> void:
	for f: Fighter in others()+[source]:
		if not is_instance_valid(f) or not f.alive or not home.can_hit(f) or (f != source and friend(f)):
			continue
		var eye := Sight.point(f)
		if not eye.is_finite() or eye.distance_to(s.at) > s.reach or not Sight.sees(self,f,s.at) or DuelWard.covers(f,s.at.direction_to(eye)):
			continue
		_dazzle(f,float(cfg.blind_s))


func _dazzle(f: Fighter, span: float) -> void:
	if f is Creature and (f.boss or int(f.memory.get("summoner",-1)) == source.slot):
		return
	if f.has_meta(SHADE) or Knockback.guarded(f):
		return
	span *= clampf(home.room.dazes(f),0.0,1.0)
	if span < 0.08 or home.blinded(f) or Tuning.i("combo.zone_control_hits") < 1 or not RuneTrap.claim_control(f,span):
		return
	home.blind(f,span)
	_cower(f)
	if not f is Creature and home.room.mine(f) and DisplayServer.get_name() != "headless":
		var v := Veil.over(home,home.room,f,Tuning.value("light.glare"),span,quiet)
		v.layers = MagisterCam.caster_layer(f.slot)
		(v.material_override as ShaderMaterial).set_shader_parameter("rime",Color("fff0c8"))
	note("dazzled_self" if f == source else "dazzled",f.get_instance_id())
	note("duration",span)


## White before his eyes: the arm goes up over them, he bends back from it and stumbles away from where it was.
func _cower(f: Fighter) -> void:
	if f is Creature or f.state != "stand":
		return
	var from: Vector3 = suns[0].at if not suns.is_empty() else source.torso.global_position
	var away := (f.torso.global_position-from).slide(UP).normalized()
	if away.is_zero_approx() or f == source:
		away = -Push.look(self,f)
	var id := f.get_instance_id()
	var now := RuneTrap.clock()
	if not RuneTrap._reacts.has(id):
		RuneTrap._reacts[id] = {}
	RuneTrap._reacts[id]["cover"] = [now,now+float(cfg.cower_s),away]
	RuneTrap._reacts[id]["recoil"] = [now+0.1,now+float(cfg.cower_s)*0.6,away]
	f.reel(away*float(cfg.cower_mps),float(cfg.cower_s)*0.7,0.35,UP.cross(away)*float(cfg.cower_rad),float(cfg.cower_s)*0.8,0.2)
	note("cowers",id)


func _shed(h: HitEvent,_p: VoxelPart) -> void:
	reply = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func _unshade() -> void:
	if is_instance_valid(source) and source.has_meta(SHADE) and source.get_meta(SHADE) == self:
		source.remove_meta(SHADE)


# ------------------------------------------------------------------------------------------------ what breaks it

func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	for s: Sun in suns:
		if s.live() and s.band <= 0.0 and age > s.born and s.touches(Geometry3D.get_closest_point_to_segment(s.at,a,b),width-0.1):
			s.crack()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		for s: Sun in suns:
			if s.live() and age > s.born and s.touches(at,r*0.3):
				s.crack()


## The black band takes a ray whole: it ends in it (burning_ray._shadow asks every cast).
func moon_entry(a: Vector3,b: Vector3) -> Dictionary:
	for s: Sun in suns:
		if s.band <= 0.0 or not s.live() or age < s.born:
			continue
		var n := s.across.cross(UP)
		var da := (a-s.at).dot(n)
		var db := (b-s.at).dot(n)
		if da*db >= 0.0:
			continue
		var p := a.lerp(b,da/(da-db))
		if s.touches(p,0.0):
			return {"at":p,"cast":self,"gate":s}
	return {}


func absorb_moon(gate: Node,_power: float) -> void:
	note("swallowed",gate.at)
	cue("coal_out",gate.at)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for s: Sun in suns.duplicate():
		s.step(dt)
		if s.over():
			suns.erase(s)
			s.queue_free()
	# The ray let go: its sun draws in at once.
	if spec.form == "beam" and held < 0.0:
		for s: Sun in suns:
			if s.live():
				s.close_now()
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if coat <= 0.0:
		_unshade()
	if not reply.is_empty():
		for f: Fighter in others():
			if not coat_from(f,reply):
				continue
			if Sight.sees(self,f,Sight.point(source)):
				_dazzle(f,float(cfg.halo_s))
			for item: Array in near(reply.at,float(cfg.coat_m)):
				if item[0] == f:
					relay(f,reply.at,false)
			break
		reply.clear()


func busy() -> bool:
	return super() or not suns.is_empty() or not reply.is_empty()


func retire() -> void:
	if retired:
		return
	_unshade()
	for s: Sun in suns:
		if is_instance_valid(s):
			s.give_back()
			s.queue_free()
	suns.clear()
	reply.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


# ------------------------------------------------------------------------------------------------ the picture

func paint(out: Array) -> void:
	paint_light(out,GOLD)
	var t := 0.0 if quiet else age
	if not trap.is_empty():
		# The mark: the same black disc, lying on the floor.
		for i in 40:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/40.0)
			var lick := 0.06+0.12*pow(0.5+0.5*sin(i*1.9+t*2.4),2.0)
			Ink.line(out,trap.at+UP*0.05+d*0.62,trap.at+UP*0.05+d*(0.62+lick),0.055,GOLD,1.2)
		for x in range(-5,6):
			for z in range(-5,6):
				if Vector2(x,z).length() < 5.3:
					out.append(VoxelShape.cube(trap.at+Vector3(x,0.0,z)*0.115+UP*0.02,0.118,COAL,0.0))
	if coat > 0.0 and is_instance_valid(source.head):
		var head: VoxelPart = source.head
		var cam := get_viewport().get_camera_3d()
		var see := head.global_position-cam.global_position if cam != null else Vector3.FORWARD
		var x := see.cross(UP).normalized()
		var y := x.cross(see.normalized())
		for i in 46:
			var a := TAU*i/46.0
			var d := x*cos(a)+y*sin(a)
			var lick := pow(0.5+0.5*sin(a*6.0+t*3.1),3.0)*0.13
			out.append(VoxelShape.cube(head.global_position+UP*0.1+d*0.44,0.05,Color("fffbea"),1.7))
			if lick > 0.03:
				out.append(VoxelShape.cube(head.global_position+UP*0.1+d*(0.47+lick),0.045,GOLD,1.3))
