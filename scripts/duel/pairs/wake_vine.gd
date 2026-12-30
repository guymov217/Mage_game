extends "res://scripts/duel/pairs/rescue_seed.gd"
## A wet sprig passes a single shock. The same contact buys an ally
## the normal stand-up transition without erasing nets, grips or wounds.
const Water := preload("res://scripts/duel/pairs/arc_path.gd")
const SKY := Color("62f4ff")
const LIME := Color("c8ff82")
var bursts := []
var feedback := false
var rescue_until := -1.0


func palette() -> Array:
	return [Color("237458"),LIME,Color("fffbcc"),SKY]


func _flash(f: Fighter,p: VoxelPart,aid_: bool) -> void:
	bursts.append({"f":f,"p":p,"aid":aid_,"born":age})
	cue("fuse_spit",p.global_position)
	splash(p.global_position,UP,9,1.94,0.047,[SKY,LIME,Hedge.LEAF],0.37)


func _backwash(f: Fighter,p: VoxelPart) -> void:
	var dir := p.global_position.direction_to(f.torso.global_position)
	if dir.is_zero_approx():
		dir = UP
	p.apply_central_impulse(dir*p.mass*float(cfg.backwash_mps))
	f.stamina = maxf(0.0,f.stamina-float(cfg.wet_cost))
	note("leak",f.get_instance_id())


func _wake(f: Fighter,p: VoxelPart) -> bool:
	if not Suture.friendly(self,f) or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return false
	var fallen := f.state=="down" and f.can_stand() and not f.limp and not is_instance_valid(f.grabbed_by)
	if f.stagger<=0.0 and f.daze_t<=0.0 and not fallen:
		return false
	f.daze_t = 0.0
	f.stagger = 0.0
	if fallen:
		f.down_timer = 0.0
		note("rising",f.get_instance_id())
	if Water.wet(self,f):
		_backwash(f,p)
	_flash(f,p,true)
	note("wake",f.get_instance_id())
	return true


func aid(f: Fighter,p: VoxelPart,_flat: Vector3) -> void:
	if not _wake(f,p) and spec.form in ["wall","raise","beam","rune"]:
		assisted.erase(f.get_instance_id())


func received(f: Fighter,p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void:
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p,0.2)
	_flash(f,p,false)
	var span := control(f,float(cfg.limp_s))
	if span>0.0:
		f.stagger = maxf(f.stagger,span)
		note("limp",f.get_instance_id())


func _shed(h: HitEvent,p: VoxelPart) -> void:
	super(h,p)
	if not _reply.is_empty():
		rescue_until = age+0.12


func upkeep(dt: float) -> void:
	super(dt)
	bursts = bursts.filter(func(q):return age-float(q.born)<0.31)
	if spec.form=="imbue" and (coat>0.0 or age<rescue_until) and _wake(source,source.torso):
		coat = 0.0
		rescue_until = -1.0
		note("rescued",source.slot)
	if spec.form=="beam" and not feedback and not jet.is_empty() and Water.wet(self,source):
		feedback = true
		_backwash(source,source.torso)
		_flash(source,source.torso,true)


func extra() -> bool:
	return super() or not bursts.is_empty() or age<rescue_until


func stop_all() -> void:
	super()
	bursts.clear()
	rescue_until = -1.0


func details(out: Array) -> void:
	if held>=0.0 and not retired and not jet.is_empty():
		for segment in 8:
			var stem_a: Vector3 = jet.from.lerp(jet.to,segment/8.0)
			var stem_b: Vector3 = jet.from.lerp(jet.to,(segment+1)/8.0)
			Ink.line(out,stem_a,stem_b,0.084,LIME if segment%4==1 else SKY,1.09)
	super(out)
	var right := flat_aim().cross(UP)
	for q: Dictionary in bursts:
		if not is_instance_valid(q.p) or q.p.missing or q.p.severed:
			continue
		var a: Vector3 = q.p.global_position
		var dir := UP if q.aid else -UP
		var seed := a+dir*(age-float(q.born))*1.4
		for n: int in [-1,1]:
			var base := seed+right*0.17*n
			var tip := base+dir*0.28+right*0.14*n
			Ink.line(out,seed,base+dir*0.09,0.052,LIME,1.09)
			Ink.line(out,base+dir*0.09,tip,0.046,SKY,1.18)
			Ink.line(out,tip,tip-right*n*0.19+dir*0.065,0.053,LIME,1.11)
	for stem: Dictionary in roots:
		var top: Vector3 = stem.at+UP*Hedge.height(self,stem)
		for i in 3:
			var arm := right.rotated(UP,TAU*i/3.0)
			var wing := top+UP*0.25+arm*0.21
			Ink.line(out,top,wing,0.061,SKY,1.02)
			Ink.line(out,wing,wing-arm*0.13,0.042,LIME,1.1)
			Ink.line(out,wing-arm*0.13,wing+UP*0.21,0.037,SKY,1.2)
