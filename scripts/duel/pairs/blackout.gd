extends "res://scripts/duel/pairs/loom_wisp.gd"
## Two shutters close over a single exposure. The skin contact, facing
## sample and dark tail have different times. Only the skin pays damage.
const Screen := preload("res://scripts/duel/pairs/veil.gd")
const CHAR := Color("161328")
const LILAC := Color("665780")
const PEARL := Color("f7e7bd")
var shutters := {}


func busy() -> bool:
	return super() or not shutters.is_empty()


func bolt() -> void:
	var p := throw_body("shadow", budget, _arrived.bind(1.0), _seed_shell, ev.tip, ev.aim_dir, by_size("wisp_mps"))
	if p != null:
		Wisp.launch(self, p)


func _seed_shell(t: float, speed: float) -> Array:
	var out := []
	var roll := 0.0 if _quiet else t * 2.3
	for i in 15:
		var u := i / 14.0
		var w := 0.046 + 0.16 * sin(PI*u)
		for sign_: float in [-1.0, 1.0]:
			var pt := Vector3(w*sign_, (u-0.5)*0.39, u*0.37).rotated(Vector3.BACK,roll)
			out.append(VoxelShape.cube(pt,0.134,CHAR,0.0))
			if look.haze or look.bright:
				out.append(VoxelShape.cube(pt+Vector3.BACK*minf(t*speed,u*0.79),0.072,LILAC,0.0))
		if i in [5,6,7,8,9] or look.bright:
			out.append(VoxelShape.cube(Vector3(0,(u-0.5)*0.31,u*0.16),0.069,PEARL,0.0))
	return out


func plume(q: Dictionary) -> void:
	if q.kind in ["touch","floor","burst","nova"]:
		q.end = age + float(cfg.echo_s)


func _rider(f: Fighter, _p: VoxelPart, h: HitEvent, at: Vector3, k: float) -> void:
	var eye := Brow.point(f)
	if not eye.is_finite():
		return
	# The seed comes to rest on the near side of the struck body. It
	# stays in the world, so leaving its radius or getting behind cover
	# during the opening gives the defender a second way out.
	var incoming := h.velocity.slide(UP).normalized()
	if spec.form in ["rune","raise"] or incoming.is_zero_approx():
		incoming = (eye-source.torso.global_position).slide(UP).normalized()
	if incoming.is_zero_approx():
		incoming = flat_aim()
	var point := eye - incoming * float(cfg.brow_m)
	if not sees(eye,point) or not sees(at,point):
		return
	var key := f.get_instance_id()
	var due := age + float(cfg.warn_s)
	shutters[key] = {"id":key,"f":f,"at":point,"dir":incoming,"born":age,"due":due,"k":k,
		"sampled":false,"blind":false,"dark":false,"end":due + float(cfg.echo_s),"screen":null}
	note("warn",point)
	cue("orb_seat",point)


func _sample(q: Dictionary) -> void:
	q.sampled = true
	var f: Fighter = q.f
	var eye := Brow.point(f)
	if not eye.is_finite() or eye.distance_to(q.at) > float(cfg.escape_m) or not Brow.sees(self,f,q.at):
		note("turned_away",q.id)
		return
	if not home.can_hit(f) or Knockback.guarded(f) or home.blinded(f) or (f is Creature and f.boss):
		return
	var glare: Dictionary = Tuning.value("light.glare")
	var first := float(glare.limit_s) * Tuning.f("combo.payload_share")
	var strength := clampf(sqrt(spec.power*float(q.k)),0.55,1.0) * clampf(home.room.dazes(f),0.0,1.0)
	var span := minf(Tuning.f("rune.control_max_s"),(first+Tuning.f("combo.blackout.dark_s"))*strength)
	if span < 0.11 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		note("immune",q.id)
		return
	home.blind(f,span)
	q.blind = true
	q.stamp = f.get_meta(&"pair_blind")
	q.end = age + span
	q.turn = age + minf(span*0.42,float(cfg.close_s))
	if f is Creature:
		f.stagger = maxf(f.stagger,minf(span*0.26,float(cfg.flinch_s)))
	elif home.room.mine(f) and DisplayServer.get_name()!="headless":
		# A single low-contrast veil below the pen. The white pin lives
		# only in the world. Even the first screen tint is muted violet.
		var mask := Screen.over(home,home.room,f,glare,span,_quiet)
		mask.layers = MagisterCam.caster_layer(f.slot)
		(mask.material_override as ShaderMaterial).set_shader_parameter("rime",LILAC)
		q.screen = mask
	note("blink",q.id)
	note("blind_span",span)
	cue("snow_glint",q.at)


func _release(q: Dictionary) -> void:
	if q.blind and is_instance_valid(q.f) and q.f.get_meta(&"pair_blind",-1.0)==q.stamp:
		q.f.remove_meta(&"pair_blind")
	if is_instance_valid(q.screen):
		q.screen.hide()
		q.screen.queue_free()
	shutters.erase(q.id)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in shutters.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not home.live():
			_release(q)
			continue
		if not q.sampled and age>=float(q.due):
			_sample(q)
		if not q.blind:
			continue
		if q.f.get_meta(&"pair_blind",-1.0)!=q.stamp:
			_release(q)
			continue
		if is_instance_valid(q.screen):
			var phase := smoothstep(float(q.due),float(q.turn),age)
			(q.screen.material_override as ShaderMaterial).set_shader_parameter("rime",LILAC.lerp(CHAR,phase))
		if not q.dark and age>=float(q.turn):
			q.dark = true
			note("dark",q.id)
			cue("mud_out",q.at)


func retire() -> void:
	for q: Dictionary in shutters.values():
		_release(q)
	super()


func _exit_tree() -> void:
	for q: Dictionary in shutters.values():
		_release(q)
	super()


func _fan(out: Array, at: Vector3, side: Vector3, axis: Vector3, span: float, seam: float) -> void:
	# A fan of peaked slats with a thin warm seam between the leaves.
	if span<=0.001:
		return
	for j in range(-3,4):
		var tilt := j*0.165
		var dir := (axis*cos(tilt)+side*sin(tilt))*span
		for i in 7:
			var u := i/6.0
			var pos := at + dir * u
			var colour := LILAC if i==6 else CHAR
			if j==0 and i>=2:
				colour = CHAR.lerp(PEARL,seam)
			out.append(VoxelShape.cube(pos,span*(0.108+u*0.072),colour,0.0))


func paint(out: Array) -> void:
	super(out)
	var side := flat_aim().cross(UP)
	for q: Dictionary in mounts:
		if not q.alive:
			continue
		var at: Vector3 = q.at
		var t := clampf((age-float(q.start))/0.27,0.0,1.0)
		var open := 0.25 if age<float(q.armed) else 0.83
		match q.kind:
			"wall":
				var j := posts.find(q.foot)
				var height := (1.94 if j%2==0 else 1.11)*t
				if j%2==0:
					_fan(out,q.foot,side,UP,height,open)
				else:
					_fan(out,q.foot+UP*height,side,-UP,height,open)
			"raise":
				_fan(out,q.foot,side,UP,2.8*t,open)
				_fan(out,q.foot+UP*2.8,side,-UP,1.38*t,open)
			"coat":
				_fan(out,at-flat_aim()*0.32,side,UP,0.67,open)
			"burst","nova":
				var centre: Vector3 = at if q.kind=="nova" else at+flat_aim()*float(cfg.fan_m)*t
				_fan(out,centre-UP*0.57,side,UP,0.89,open)
			"floor":
				_fan(out,at,side,UP,0.57,open)
	for q: Dictionary in shutters.values():
		var x: Vector3 = q.dir.cross(UP)
		var at: Vector3 = q.at
		var rise := smoothstep(float(q.born),float(q.due),age)
		var shut := smoothstep(float(q.due),float(q.due)+float(cfg.close_s),age)
		var fade := 1.0-smoothstep(float(q.end)-0.17,float(q.end),age)
		var pin := rise*(1.0-shut)
		for j in range(-5,6):
			var u := j*0.098
			var h := (0.31-absf(u)*0.43)*(1.0-shut)
			for sign_: float in [-1.0,1.0]:
				out.append(VoxelShape.cube(at+x*u+UP*(h+0.087)*sign_,0.119*fade,CHAR,0.0))
			out.append(VoxelShape.cube(at+x*u,0.092*fade,CHAR.lerp(PEARL,pin),0.23*pin))
