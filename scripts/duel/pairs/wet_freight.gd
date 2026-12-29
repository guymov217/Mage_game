extends "res://scripts/duel/pairs/bench_drive.gd"
## The moving object and its floor contact share the same charge.
## A wet charge must be in the room, visible, paid and never homing.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const SEA := Color("236eb6")
const FOAM := Color("b8f8ff")
const ICE := Color("83dffa")
var amount := 0.0
var iced := false
var contacts := {}
var wake_points := []
var last_drop := Vector3.INF
var charges := {}
var sampled := Vector3.INF


func release_look() -> Dictionary:
	return {"chunks":[OAK,SEA,BRASS],"sparks":[FOAM,GRAIN],"light":SEA,"n":12}


func _flash() -> Dictionary:
	return {"kind":"plaster","colors":[SEA,FOAM,BRASS],"climb_s":0.12,"burn_s":0.14,
		"linger_s":0.44,"top":0.91,"size":0.079,"fill":0.17,"run_m":0.27}


func _fire() -> void:
	var n := thrown.size()
	super()
	if thrown.size()<=n:
		return
	var p: SolidPieces.Piece = thrown.back()
	p.g = 0.0
	p.g_after = 0.0
	p.can_sever = false
	p.radius = float(cfg.radius_m)
	p.half = Vector3.ZERO
	charges[p.id] = {"from":p.pos,"dir":p.vel.normalized(),"boosted":false}
	launched(p)


func launched(_p: SolidPieces.Piece) -> void: pass
func traverse(_p: SolidPieces.Piece,_foot: Vector3) -> void: pass
func sample_at(_at: Vector3) -> void: pass
func scatter(_cone: bool) -> void: pass
func power_k() -> float: return 1.0
func trail_tick(_dt: float) -> void: pass


func _floor(at: Vector3) -> Vector3:
	if not at.is_finite():
		return Vector3.INF
	var foot := ground(at+UP*0.11)
	if not foot.is_finite() or not sees(at+UP*0.09,foot+UP*0.076):
		return Vector3.INF
	return foot


func _scatter(cone: bool) -> void:
	scatter(cone)
	super(cone)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if retired or not is_instance_valid(f) or f==source or not home.can_hit(f) or not f.alive or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or DuelDodge.passing(f):
		return
	if (f is Creature and int(f.memory.get("summoner",-1))==source.slot) or (not f is Creature and friend(f)):
		return
	var id := f.get_instance_id()
	if (struck.has(id) and spec.form!="raise") or contacts.get(id,0.0)>age:
		return
	var dir := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f,dir,at,spec.subject):
		return
	if spec.form not in ["burst","nova"]:
		sample_at(at)
	var force := clampf(k*power_k(),0.08,1.48)
	var h := blow(f,p,at,dir,budget*(float(cfg.launch_k)+float(cfg.body_k))*force,spec.subject)
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.chip_m)*sqrt(force))
	contacts[id] = age+float(cfg.recover_s)
	_touched[id] = true
	if not iced:
		var wet := clampf(float(cfg.wet)*power_k(),0.34,1.0)
		h.wet = wet
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(p,wet)
		if not f is Creature and ClothLayer.on():
			ClothLayer.soak(f,p,at,wet)
		note("soaked",p)
	else:
		note("dry_hit",p)
	var speed := minf(Tuning.f("combo.max_push"),float(cfg.recoil_mps)*force)
	var flat := dir.slide(UP).normalized()
	pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),speed,_flash(),spec.subject)
	note("drive",speed)
	_payload(f,p,at,dir,k)


func tick_extra(dt: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and charges.has(p.id) and p.caster==source:
			var foot := _floor(p.pos)
			if foot.is_finite():
				traverse(p,foot)
	if is_instance_valid(gate) and not gate.broken and is_instance_valid(Matter.current):
		Matter.current.prop_state(gate).wet = 1.0
	trail_tick(dt)


func _break(at: Vector3,d: Vector3) -> void:
	splash(at,d,15,2.27,0.079,[ICE,FOAM] if iced else [OAK,SEA,FOAM],0.77)
	cue("ice_crack" if iced else "rock_knock",at)


func _shape(out: Array,a: Vector3,axis: Vector3,k: float,t: float) -> void:
	var forward := axis.cross(UP).normalized()
	var dark := OAK.lerp(SEA,clampf(amount,0.0,1.0)*0.65)
	for i in 12:
		var phase := TAU*i/12.0+t*3.79
		var d := axis*cos(phase)+forward*sin(phase)
		for j in range(-2,3):
			var w := (0.19-0.008*absf(float(j)))*k
			var at := a+d*w+UP*j*k*0.089
			var c := BRASS if abs(j)==1 else dark
			out.append(VoxelShape.cube(at,0.107*k,ICE if iced else c,0.36))
		if i%3==0:
			var drop := a+d*0.215*k-UP*(0.041+0.22*fposmod(i*0.3+t*2.91,1.0))
			out.append(VoxelShape.cube(drop,0.083*k,FOAM if i%2 else SEA,0.98))
	Ink.line(out,a-axis*k*0.171+UP*k*0.199,a+axis*k*0.171+UP*k*0.199,0.103*k,FOAM if iced else GRAIN)


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	_shape(out,a,s,k*(1.0+amount*0.27),t)


func detail(out: Array) -> void:
	if not wake.is_empty():
		Ink.line(out,ev.tip,wake.from,0.134,SEA,0.9)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			var d := p.vel.normalized()
			for j in 7:
				var s := flat_aim().cross(UP).rotated(d,j*TAU/7.0)
				var pt := p.pos+s*0.16
				Ink.line(out,pt,pt+s*0.095-d*(0.24+0.051*j),0.046,FOAM if j%2 else SEA,0.96)
	for pt: Vector3 in wake_points:
		Ink.line(out,pt+UP*0.039,pt+UP*0.046-flat_aim()*0.31,0.058,FOAM,0.67)


func finish_extra() -> void:
	charges.clear()
	wake_points.clear()
	contacts.clear()
