extends "res://scripts/duel/pairs/red_shutter.gd"
## EFFIGY: HIM, WAIST HIGH, IN HIS OWN BLOOD. The needle draws it out of a real wound and it hangs there on two threads in the pose he
## had. Shoot it, and he flies the way it goes, through whatever stands beside him. It has no collision of its own: a sweep
## of the frozen pose, at six tenths of his size about its feet, says what is hit.
const Twin := preload("res://scripts/duel/pairs/cast_echo.gd")
const Doll := preload("res://scripts/duel/pairs/blood_doll.gd")
const True := preload("res://scripts/duel/pairs/true_push.gd")
var pull := {}
var echoes := {}
var screen: SolidPieces
var spent_shots := {}


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	# The first blood jet contact buys the picture. Reserve the balance
	# for a follow-up shot, never for a standing tick under the beam.
	if is_instance_valid(f) and not struck.has(f.get_instance_id()):
		Knockback._hold_hat(f)                               # (the doll wants him with his hat on)
		super(f,p,at,dir)


func _shut(f: Fighter,_part: VoxelPart,_at: Vector3) -> void:
	# Called only by the blood path's tissue confirmation, including
	# the separate cell-count witness for creatures.
	if retired or not is_instance_valid(f) or not is_instance_valid(f.torso) or not eligible(f):
		return
	var id := f.get_instance_id()
	if checked.has(id):
		return
	checked[id] = true
	_stand(f,_beside(f),_span(),2 if spec.form in ["bolt","rune","imbue","beam"] else 1)


func _span() -> float:
	match spec.form:
		"burst": return float(cfg.burst_doll_s)
		"wall","nova": return float(cfg.crowd_doll_s)
	return Tuning.f("combo.poppet.s")


## Where the blood came down: a step from him toward the caster and to the side, so that both are in one look.
func _beside(f: Fighter) -> Vector3:
	var body := preload("res://scripts/duel/pairs/body_print.gd").foot_of(f)
	if spec.form=="imbue":
		body = feet_point()+flat_aim()*1.3-UP*0.0
	var back := (source.torso.global_position-f.torso.global_position).slide(UP).normalized()
	if back.is_zero_approx():
		back = -flat_aim()
	for d: Vector3 in [back*0.72+back.cross(UP)*0.42,back*0.72-back.cross(UP)*0.42,back*0.8,back.cross(UP)*0.8,Vector3.ZERO]:
		if spec.form=="imbue":
			d = Vector3.ZERO
		var foot := ground(body+d+UP*0.5,1.4)
		if foot.is_finite() and sees(f.torso.global_position,foot+UP*0.7):
			return foot
	return body


func _stand(f: Fighter,foot: Vector3,span: float,shoves: int) -> bool:
	if not foot.is_finite():
		return false
	var k := float(cfg.doll_k)
	var own := preload("res://scripts/duel/pairs/body_print.gd").foot_of(f)
	var image := Doll.new()
	image.k = k
	if not Twin.offer(self,f,foot+(f.torso.global_position-own)*k,span,image,true):
		image.free()
		return false
	var pieces := []
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed:
			pieces.append({"p":p,"pose":Transform3D(p.global_basis.orthonormalized(),foot+(p.global_position-own)*k),"half":p.half_ext*k})
	var q: Dictionary = echoes[f.get_instance_id()]
	q.pieces = pieces
	q["shoves"] = shoves
	q["next"] = 0.0
	q["pulled"] = false
	if not is_instance_valid(screen):
		screen = court.solid
		screen.blade_walls.append(self)
	splash(foot+UP*0.5,UP,16,2.0,0.05,[INK[1],INK[2],INK[3]],0.4)
	cue("prism_split",f.torso.global_position)
	return true


## A doll of the foe who bleeds, wherever he points. When nobody bleeds yet, the spike that makes somebody.
func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		for f: Fighter in others():
			if not eligible(f) or f is Creature or Suture.friendly(self,f):
				continue
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and not p.missing and Suture._open(p):
					lasting = true
					if _stand(f,at,Tuning.f("combo.poppet.s"),1):
						checked[f.get_instance_id()] = true
						note("called",f)
						return
					break
	super()


func reflection(_f: Fighter,_origin: Vector3) -> Vector3:
	# An aim assist never volunteers the other player's easier target.
	return Vector3.INF


func _available(q: Dictionary) -> bool:
	return Twin.live(self,q) and eligible(q.f) and (left_for(q.f)>0.05 or int(q.shoves)>0) and not Suture.friendly(self,q.f)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or not home.live() or not is_instance_valid(source) or not source.alive or motion.is_zero_approx():
		return {}
	if p.state!=SolidPieces.FLY or p.ward_hit or p.contacts>0 or p.cast==0 or p.caster!=source or p.cast==cast_id or spent_shots.has(p.cast):
		return {}
	var best := {}
	for q: Dictionary in echoes.values():
		if not _available(q):
			continue
		var f: Fighter = q.f
		# The real fighter gets first refusal if still in the pose.
		if (f.torso.global_position-q.at).slide(UP).length()<0.28:
			continue
		for piece: Dictionary in q.pieces:
			var part: VoxelPart = piece.p
			if not is_instance_valid(part) or part.missing or part.severed or part.fighter!=f:
				continue
			var pose: Transform3D = piece.pose
			var inv := pose.affine_inverse()
			var ext: Vector3 = piece.half+Vector3.ONE*minf(p.radius,0.11)
			var box := AABB(-ext,ext*2.0)
			var hit: Variant = box.intersects_segment(inv*p.pos,inv*(p.pos+motion))
			if hit==null:
				continue
			var a: Vector3 = pose*hit
			var fraction := p.pos.distance_to(a)/motion.length()
			if fraction<float(best.get("fraction",INF)) and sees(p.pos,a):
				best = {"curtain":self,"fraction":fraction,"at":a,"id":q.id,"part":part,
					"local":((hit as Vector3)/float(cfg.doll_k)).clamp(-part.half_ext,part.half_ext),"way":pose.basis.inverse()*motion.normalized()}
	return best


func _allow(f: Fighter,p: VoxelPart) -> int:
	if f.sever_rules.is_empty():
		return Tuning.i("chip.vox_min")
	var axis: int = p._root_axis()[0] if p.def.get("ca")!=null else 1
	var threshold := float(f.sever_rules.get("stage_lost_share",0.0))
	return maxi(0,ceili(threshold*p.fx.size()/maxi(1,p.grid[axis]))-1)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	var q: Dictionary = echoes.get(cut.id,{})
	if retired or q.is_empty() or not _available(q) or p.state!=SolidPieces.FLY or spent_shots.has(p.cast):
		return false
	var f: Fighter = q.f
	var part: VoxelPart = cut.part
	if not is_instance_valid(part) or part.fighter!=f or part.missing or part.severed:
		return false
	var share := Tuning.f("combo.poppet.share")*Tuning.f("combo.payload_share")
	var amount := minf(left_for(f),minf(budget,p.mass_kg*p.vel.length())*share)
	if amount<=0.05 and p.energy:
		amount = minf(left_for(f),Tuning.f("combo.min_body_impact")*share)
	if amount<=0.05 and int(q.shoves)<=0:
		return false
	var fly := p.vel.normalized()
	var power := clampf((maxf(p.p0,p.mass_kg*p.vel.length())-float(cfg.shove_from))/float(cfg.shove_span),0.0,1.0) if not p.energy else clampf(0.45*p.charge_k,0.0,1.0)
	var dir := (part.global_basis*(cut.way as Vector3)).normalized()
	# An ordinary solid contact in front of the puppet wins before this
	# segment. A raised Ward also covers the remote end of the thread.
	if not warded(f,p.vel.normalized(),cut.at,"blood"):
		_shove(q,fly,lerpf(float(cfg.shove_mps[0]),float(cfg.shove_mps[1]),power))
		var h: HitEvent = blow(f,part,part.to_global(cut.local),dir,amount,"blood","cut") if amount>0.05 else null
		if h!=null:
			# The share of the wound stays a share: no wet payload and no copied sever.
			h.set_meta(&"bone_safe",true)
			h.set_meta(&"poppet_relay",p.cast)
			h.set_meta(&"drop_limit",_allow(f,part))
			h.set_meta(&"depth_k",minf(0.17,by_size("depth")*share))
			note("thread",part.part_name)
			note("echo_j",amount)
	spent_shots[p.cast] = true
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	splash(cut.at,-dir,13,2.5,0.052,[INK[0],INK[2],Color("fbe1d0")],0.48)
	cue("prism_ray",cut.at)
	return true


## The push is whole: he goes where the doll goes, at the shot's own weight, through table, bench and rack (true_push.gd).
func _shove(q: Dictionary,dir: Vector3,mps: float) -> void:
	q.image.knock(dir,mps)
	q["hit_at"] = age
	var f: Fighter = q.f
	if int(q.shoves)<=0 or age<float(q.next):
		return
	if Knockback.guarded(f) or f.state=="rising" or is_instance_valid(f.grabbed_by) or not RuneTrap.claim_control(f,float(cfg.shove_s)):
		note("immune",f)
		return
	q.shoves -= 1
	q.next = age+float(cfg.shove_gap_s)
	var d := (dir.slide(UP).normalized()*0.94+UP*float(cfg.shove_up)).normalized()
	if f is Creature:
		var look := {"kind":"plaster","colors":INK,"emit":0.0,"fill":0.1,"climb_s":0.1,"burn_s":0.2,"linger_s":0.3}
		pay_off(f,dir.slide(UP).normalized(),True.speed(self,f,mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"blood")
	elif not True.launch(self,f,d*mps,float(cfg.shove_s)):
		return
	note("shoved",f)
	told["shove_mps"] = mps
	cue("tether_snap",f.torso.global_position)
	splash(f.torso.global_position,dir,14,3.2,0.05,[INK[1],INK[2],INK[3]],0.4)


## Where the ray `a`-`b` meets the doll.
func _on_doll(q: Dictionary,a: Vector3,b: Vector3) -> bool:
	for piece: Dictionary in q.pieces:
		var inv: Transform3D = (piece.pose as Transform3D).affine_inverse()
		var ext: Vector3 = piece.half+Vector3.ONE*0.05
		if AABB(-ext,ext*2.0).intersects_segment(inv*a,inv*b)!=null:
			return true
	return false


## The ray that made the doll, held on it, draws him one metre nearer. Once.
func _haul(dt: float) -> void:
	if not pull.is_empty():
		var f: Fighter = pull.f
		if age>=float(pull.end) or not is_instance_valid(f) or not f.alive or not carry(f,pull.v,30.0,dt):
			pull = {}
		return
	if held<0.0 or jet.is_empty():
		return
	for q: Dictionary in echoes.values():
		if q.pulled or age<float(q.born)+0.35 or not _available(q) or not _on_doll(q,jet.from,jet.to):
			continue
		q.pulled = true
		var way: Vector3 = (source.torso.global_position-q.f.torso.global_position).slide(UP).normalized()
		q.image.knock(way,2.0)
		q["hit_at"] = age
		if Knockback.guarded(q.f) or warded(q.f,-way,q.f.torso.global_position,"blood") or not RuneTrap.claim_control(q.f,0.4):
			return
		pull = {"f":q.f,"v":way*2.6,"end":age+1.0/2.6}
		note("hauled",q.f)
		cue("tether_snap",q.at)
		return


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="life" and not retired:
		for q: Dictionary in echoes.values():
			var near_doll := Geometry3D.get_closest_point_to_segment(at,q.at-UP*0.5,q.at+UP*0.5)
			if near_doll.distance_to(at)<=r+0.3 or is_instance_valid(q.f) and brushes(q.f,at,r)!=null:
				note("thread_ended",at)
				Twin.strip(self,q)
		_release_screen()
	super(school,at,r,energy,from)


func _release_screen() -> void:
	if not echoes.is_empty():
		return
	if is_instance_valid(screen):
		screen.blade_walls.erase(self)
	screen = null


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	Twin.shine(self,a,b,width,skin)
	_release_screen()


func work(dt: float) -> void:
	super(dt)
	_haul(dt)
	for q: Dictionary in echoes.values():
		if not Twin.live(self,q) or (left_for(q.f)<=0.05 and int(q.shoves)<=0):
			if int(q.shoves)<=0 and is_instance_valid(q.image) and age<float(q.get("hit_at",-9.0))+1.1 and not retired and age<float(q.end):
				q.image.step(dt)          # (it hangs swinging a moment before it runs out)
				continue
			if is_instance_valid(q.image):
				splash(q.image.chest(),UP,18,1.6,0.05,[INK[0],INK[1],INK[2]],0.5)
			Twin.strip(self,q)
		else:
			q.image.step(dt)
	_release_screen()


func busy() -> bool:
	return super() or not echoes.is_empty()


func retire() -> void:
	for q: Dictionary in echoes.values():
		Twin.strip(self,q)
	_release_screen()
	super()


func paint(out: Array) -> void:
	const Filament := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not jet.is_empty():
		var tip_: Vector3 = jet.from+UP*0.093
		var end_: Vector3 = jet.to+UP*0.093
		for link: int in 9:
			Filament.line(out,tip_.lerp(end_,link/9.0),tip_.lerp(end_,(link+1)/9.0),0.061,Color("ff9eab"),1.18)
	super(out)
	var t := 0.0 if calm else age
	for q: Dictionary in echoes.values():
		if not Twin.live(self,q):
			continue
		var doll: Node3D = q.image
		# Two threads from a small cross, and one fine one from its breast to his.
		var tied: Array = doll.shoulders()
		for i in 2:
			var up: Vector3 = doll.knot+Vector3(0.2*(i*2-1),0.0,0.0)
			Filament.line(out,up,tied[i],0.02,Color("e9d9c8"),0.35)
		Filament.line(out,doll.knot+Vector3(-0.3,0.0,0.0),doll.knot+Vector3(0.3,0.0,0.0),0.05,INK[0])
		Filament.line(out,doll.knot+Vector3(0.0,0.0,-0.16),doll.knot+Vector3(0.0,0.0,0.16),0.05,INK[0])
		var f: Fighter = q.f
		var a: Vector3 = doll.chest()
		var b: Vector3 = f.torso.global_position
		var taut := clampf(1.0-(age-float(q.get("hit_at",-9.0)))*1.6,0.0,1.0)
		var sag := (1.0-taut)*minf(0.35,a.distance_to(b)*0.16)
		var steps := clampi(ceili(a.distance_to(b)/0.16),2,60)
		var last := a
		for n in range(1,steps+1):
			var u := float(n)/steps
			var pt := a.lerp(b,u)-UP*sag*4.0*u*(1.0-u)
			var bead := absf(u-fposmod(t*0.9,1.0))<0.03
			Filament.line(out,last,pt,0.024+0.02*taut,INK[3] if bead or taut>0.3 else INK[2],0.6+1.4*taut)
			last = pt
