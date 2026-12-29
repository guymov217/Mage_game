extends "res://scripts/duel/pairs/corpse_garden.gd"
## Nature then Necromancy. The root bends toward a cold remain on its
## lane. Fire clears it cleanly. A blade risks the cutter's own face.
const Flower := preload("res://scripts/duel/pairs/rooted_jaw.gd")
var tendrils := []
var traces := []
var bare_tip := Vector3.INF
var guess_at := INF
var fed := false
var torn := false


func start() -> void:
	super()
	jet_ivory_light = 0.54


func _root(goal: Vector3,k: float) -> void:
	var a := feet_point()
	if not a.is_finite() or not goal.is_finite():
		return
	var run := (goal-a).slide(UP).limit_length(float(cfg.beam_m))
	if run.length()<0.09:
		run = flat_aim()*0.41
	tendrils.append({"at":a,"tip":a+run,"d":run.normalized(),"k":k,"path":[a],"born":age})
	note("root",a)
	cue("root_creep",a)


func bolt() -> void:
	var length := clampf(ev.tip.distance_to(ev.lock_point),0.28,float(cfg.beam_m))
	_root(ev.tip+ev.aim_dir*length,1.0)


func burst() -> void:
	var length := clampf(ev.tip.distance_to(ev.lock_point),1.6,float(cfg.burst_m))
	for i: int in [0,-1,1]:
		_root(ev.tip+ev.aim_dir.rotated(UP,float(i)*0.28)*length,0.57)


func _finish_root(q: Dictionary,plant: bool) -> void:
	tendrils.erase(q)
	if not plant or torn:
		return
	var a: Vector3 = q.path[0]
	var b: Vector3 = q.at
	var candidates := stock_along(a,b,Tuning.f("combo.nature_necro.seek_m"))
	_plant(candidates,b,q.path)
	traces.append({"path":q.path,"born":age})


func _advance(q: Dictionary,dt: float) -> void:
	var at: Vector3 = q.at
	var goal: Vector3 = q.tip
	var distance := (goal-at).slide(UP).length()
	var step := minf(distance,dt*float(cfg.root_mps))
	var tip := ground(at+q.d*step,0.61)
	if not tip.is_finite() or absf(tip.y-at.y)>float(cfg.rise_m) or not sees(at+UP*0.13,tip+UP*0.13):
		note("root_stopped",at)
		_finish_root(q,false)
		return
	q.at = tip
	var last: Vector3 = q.path.back()
	if tip.distance_to(last)>0.19:
		q.path.append(tip)
	for f: Fighter in others():
		if not eligible(f) or flat_gap(f,tip)>float(cfg.touch_m):
			continue
		var p := brushes(f,tip+UP*0.83,1.14) if f is Creature else leg(f)
		if not is_instance_valid(p) or f.in_air() or not sees(tip+UP*0.19,p.global_position):
			continue
		var point := p.to_global(p.to_local(tip+UP*0.51).clamp(-p.half_ext,p.half_ext))
		if struck.has(f.get_instance_id()) or _impact(f,p,point,q.d,q.k,false):
			_finish_root(q,true)
		else:
			_finish_root(q,false)
		return
	if distance<=step+0.037 or age-float(q.born)>1.51:
		_finish_root(q,true)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if is_instance_valid(jet.hit.get("fighter")):
		var f: Fighter = jet.hit.fighter
		if not eligible(f) or (not struck.has(f.get_instance_id()) and not _impact(f,jet.hit.part,jet.to,jet.dir,0.84,false)):
			return
	if _sampled or jet.hit.get("ward",false):
		return
	_sampled = true
	var a := feet_point()
	var b := ground(jet.to-jet.dir*0.091)
	if not b.is_finite() or not sees(a+UP*0.14,b+UP*0.14):
		return
	var path := [a,b]
	_plant(stock_along(a,b,Tuning.f("combo.nature_necro.seek_m")),b,path)
	traces.append({"path":path,"born":age})


func rider(f: Fighter,_p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	note("root_contact",f.get_instance_id())
	if spec.form=="imbue" and grabbed==f.get_instance_id():
		var wrist := _wrist(f,face)
		if is_instance_valid(wrist) and _snare(f,wrist,ground(wrist.global_position),Tuning.f("combo.corpse_bloom.grip_s")):
			note("wrist",grabbed)


func _wrist(f: Fighter,at: Vector3) -> VoxelPart:
	if f is Creature:
		return brushes(f,at,float(cfg.coat_m))
	var result: VoxelPart
	var best := float(cfg.coat_m)
	for side: String in ["L","R"]:
		var p: VoxelPart = f.arm[side].fore
		if is_instance_valid(p) and not p.severed and not p.missing and p.global_position.distance_to(at)<best:
			best = p.global_position.distance_to(at)
			result = p
	return result


func setup_site(q: Dictionary) -> void:
	if spec.form=="imbue" or torn or (spec.form=="rune" and not blocked.is_empty()):
		return
	var path := [q.at]
	_plant(stock_along(q.at,q.at,float(q.r)),q.at,path)
	traces.append({"path":path,"born":age})


func _plant(candidates: Array,at: Vector3,path: Array) -> void:
	if torn or retired or spent>=Tuning.i("duel.max_summons"):
		return
	if candidates.is_empty():
		if not bare_tip.is_finite():
			bare_tip = at
			guess_at = age+float(cfg.check_s)
		return
	fed = true
	for stock: Dictionary in candidates:
		if spent>0 and spec.form not in ["wall","burst","nova"]:
			break
		if not _space_for_bone():
			note("full")
			break
		if _summon(stock.at,stock):
			path.append(stock.along)
			path.append(stock.at)
			note("fed",stock.part)


func _summon(origin: Vector3,stock: Dictionary) -> bool:
	if spent>=Tuning.i("duel.max_summons") or not _space_for_bone() or Fingers.buried(self,origin):
		return false
	var body: Guard
	if stock.is_empty():
		body = Guard.new()
	else:
		var bloom := Flower.new()
		if spec.form=="raise":
			bloom.height = 1.71
		body = bloom
	var way := flat_aim()
	var side := way.cross(UP)
	var foot := Vector3.INF
	for offset: Vector3 in [Vector3.ZERO,side*0.49,-side*0.49,way*0.51,-way*0.51,side*0.89,-side*0.89]:
		var pt := ground(origin+offset+UP*0.15)
		if body.can_stand(self,pt) and not Fingers.buried(self,pt) and sees(origin+UP*0.14,pt+UP*0.57):
			foot = pt
			break
	if not foot.is_finite() or (not stock.is_empty() and not Fingers.spend(stock)):
		body.free()
		note("no_room")
		return false
	var hp := Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share")
	body.wake(self,foot,way,origin,hp)
	body.lead = {"ready":age+float(cfg.rise_s)+(0.51 if stock.is_empty() else 0.0)}
	guards.append(body)
	spent += 1
	if duel==null:
		home.room.d.projectiles.register_summon(body)
	note("walker" if stock.is_empty() else "maw",body.get_instance_id())
	cue("root_burst",foot)
	return true


func _beat_guard(body: Guard,dt: float) -> void:
	if Fingers.buried(self,body.global_position):
		body.retire()
		return
	if body.used_hand:
		body.curl = move_toward(body.curl,1.0,dt*7.8)
		if age>=body.release_at:
			body.retire()
		return
	if age<float(body.lead.ready):
		return
	if not body is Flower:
		var victim := choose(body)
		if victim!=null:
			var pt := collar(body,victim)
			if pt.is_finite() and body.pursue(pt,dt,float(cfg.step_mps),float(cfg.claw_m)):
				if rake(body,victim,pt):
					body.used_hand = true
					body.release_at = age+0.36
				else:
					body.retire()
		return
	var reach := Tuning.f("combo.corpse_bloom.reach_m")
	for f: Fighter in others():
		if not _live_foe(f) or f.in_air() or used.has(f.get_instance_id()) or flat_gap(f,body.global_position)>reach:
			continue
		var p := leg(f)
		if not is_instance_valid(p) or p.severed or p.missing or p.global_position.distance_to(body.global_position)>reach+0.39:
			continue
		if not body.clear_to(p.global_position):
			continue
		var d := (p.global_position-body.global_position).slide(UP)
		if not d.is_zero_approx():
			body.face = d.normalized()
		if warded(f,body.face,p.global_position,"nature"):
			continue
		if _snare(f,p,body.global_position,Tuning.f("combo.corpse_bloom.grip_s"),body):
			body.used_hand = true
			body.grip_part = p
			body.release_at = age+Tuning.f("combo.corpse_bloom.grip_s")+0.18
			note("snapped",f.get_instance_id())
			break


func grow(dt: float) -> void:
	for q: Dictionary in tendrils.duplicate():
		var left := dt
		while left>0.00001 and q in tendrils:
			var slice := minf(left,0.145/float(cfg.root_mps))
			_advance(q,slice)
			left -= slice
	if bare_tip.is_finite() and age>=guess_at and tendrils.is_empty() and marks.is_empty():
		if not fed and not torn and spent==0:
			_summon(bare_tip,{})
		bare_tip = Vector3.INF
	while not traces.is_empty() and age-float(traces[0].born)>0.73:
		traces.pop_front()


func extra() -> bool:
	return bare_tip.is_finite() or not tendrils.is_empty() or not traces.is_empty() or super()


func uproot() -> void:
	tendrils.clear()
	traces.clear()
	bare_tip = Vector3.INF


func harm_guard(body: Guard,amount: float,school: String) -> void:
	if body.dead:
		return
	if school=="fire":
		body.retire()
		note("burnt")
	else:
		super(body,amount,school)


func _prune(at: Vector3,r: float) -> void:
	for q: Dictionary in tendrils.duplicate():
		for p: Vector3 in q.path:
			if at.distance_to(p)<=r+0.28:
				torn = true
				bare_tip = Vector3.INF
				tendrils.clear()
				note("root_burnt",p)
				return
	if bare_tip.is_finite() and at.distance_to(bare_tip)<=r+0.29:
		bare_tip = Vector3.INF
		torn = true


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	if retired:
		return
	_prune(at,r)
	for body: Guard in guards.duplicate():
		if body.gap(at)<=r:
			body.retire()
			note("burnt",at)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if not retired and school=="life":
		_prune(at,r)


func bloom_cut(a: Vector3,b: Vector3,r: float,seat: int) -> void:
	if retired:
		return
	for body: Guard in guards.duplicate():
		if not body is Flower:
			continue
		var crown := body.global_position+UP*(float(body.height)-0.23)
		var pt := b if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(crown,a,b)
		if body.gap(pt)>r+0.11:
			continue
		var pen: Caster = home.room.hand(seat) if seat>=0 else null
		if is_instance_valid(pen) and is_instance_valid(pen.wizard):
			var cutter := pen.wizard.f
			if is_instance_valid(cutter) and cutter.slot==seat and _live_foe(cutter) and body.clear_to(cutter.torso.global_position):
				var fog := _puff(cutter.torso.global_position,0.68,float(cfg.puff_s),cutter.get_instance_id())
				_toxin(fog,cutter)
				note("cutter",cutter.get_instance_id())
		body.retire()
		note("severed_flower",pt)


func _site_art(out: Array,at: Vector3,r: float,t: float,primed: bool) -> void:
	var side := flat_aim().cross(UP)
	var height := 0.12 if primed else (1.31 if spec.form in ["wall","raise"] else 0.36)
	for s: float in [-1.0,1.0]:
		var a := at+side*s*minf(0.39,r*0.24)
		var b := a+UP*height+side*s*0.21
		Anatomy.bone(out,a,b,0.113,MOSS)
		head(out,b,0.23 if primed else 0.56,0.58+0.26*sin(t*2.7),PETAL,true)


func _decorate(out: Array,body: Guard,_hands: PackedVector3Array) -> void:
	if not body is Flower or not is_instance_valid(body.grip_part):
		return
	var at := body.global_position+UP*(float(body.height)-0.23)
	var pt := at.lerp(body.grip_part.global_position,body.curl)
	Anatomy.bone(out,at,pt,0.146,MOSS)
	head(out,pt,0.71,body.curl,PETAL,true)


func _extras(out: Array) -> void:
	super(out)
	for q: Dictionary in tendrils+traces:
		for i in range(1,q.path.size()):
			var a: Vector3 = q.path[i-1]+UP*0.081
			var b: Vector3 = q.path[i]+UP*0.081
			Anatomy.bone(out,a,b,0.117,MOSS)
			if i%3==0:
				Anatomy.bone(out,b,b+UP*0.183+flat_aim().cross(UP)*0.132,0.081,VIOLET)
