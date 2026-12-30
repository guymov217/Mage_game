extends "res://scripts/duel/pairs/hanging_lens.gd"
## The spark can hunt a conductor but only body contact catches dry cloth.
## One cost for all the sparks. Real ground contacts can drain them dry.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LILAC := Color("e6d8ff")
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Plate := preload("res://scripts/duel/pairs/plate_arc.gd")
const CORE := Color("ffef49")
var jolts := []
var spent := {}
var charge_left := -1
var scan_due := 0.0
var earth := false


func start() -> void:
	charge_left = Tuning.i("combo.sprite.charges")+(int(cfg.large_bonus) if spec.form=="raise" else 0)
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[LILAC,CORE],"light":CORE,"sparks":[CORE,LILAC],"n":13}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func burst() -> void:
	for i: int in [-1,0,1]:
		var d := ev.aim_dir.rotated(UP,float(i)*float(cfg.fan_rad))
		_gate(ev.tip,ev.tip+d*float(cfg.train_m),d,float(cfg.orb_m),"train",0.82)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not super(f,p,at,d,k,frozen):
		return false
	if charge_left>0 and not earth:
		var id := f.get_instance_id()
		charge_left -= 1
		spent[id] = 1
		Plate.limp(self,f,0.71)
		_snap(at+UP*0.31,at)
		note("brush",id)
		note("reserve",charge_left)
	return true


func _move_gate(q: Dictionary,dt: float) -> void:
	if q.mode=="park" and spec.form in ["bolt","raise","nova","burst"] and q.has("lure") and not earth:
		var a: Vector3 = q.at
		var b := a.move_toward(q.lure,float(cfg.hunt_mps)*dt)
		if sees(a,b):
			q.at = b
	elif q.mode in ["sail","slide","wheel","train"] and q.has("lure") and not earth:
		var axis: Vector3 = q.n
		var aim: Vector3 = q.at.direction_to(q.lure)
		if aim.dot(axis)>0.06:
			q.n = axis.slerp(aim,minf(1.0,dt*float(cfg.turn_hz))).normalized()
			q.goal = q.at+q.n*minf(q.at.distance_to(q.goal),q.at.distance_to(q.lure))
	super(q,dt)


func _snap(a: Vector3,b: Vector3) -> void:
	jolts.append({"a":a,"b":b,"born":age})
	cue("fuse_spit",b)
	splash(b,UP,8,2.4,0.039,[LILAC,CORE],0.79)


func _zap(q: Dictionary,pick: Dictionary) -> void:
	var a: Vector3 = q.at
	var leg := Arc.segment(self,a,pick.at,{},pick,true)
	if leg.kind in ["miss","wall","ward"]:
		if leg.kind=="ward":
			gates.erase(q)
		return
	if leg.f==null:
		if leg.kind not in ["pool","metal","grounded"]:
			return
		note("earthed",leg.at)
	elif eligible(leg.f,q.single) and is_instance_valid(leg.part):
		var f: Fighter = leg.f
		var id := f.get_instance_id()
		var axis := a.direction_to(leg.at)
		var share := Tuning.f("combo.payload_share")*float(q.k)/Tuning.i("combo.sprite.charges")
		var h := blow(f,leg.part,leg.at,axis,budget*share,"lightning","burn")
		if h==null:
			return
		h.charge_e = share
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(share))
		var flat := axis.slide(UP).normalized()
		pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),float(cfg.jolt_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Ink.pay(true),"lightning")
		if not spent.has(id):
			Plate.limp(self,f,share)
			note("spark_gap",a.distance_to(leg.at))
		spent[id] = int(spent.get(id,0))+1
		note("shocked",spent[id])
		note("pressure",id)
	else:
		return
	_snap(a,leg.at)
	charge_left -= 1
	q["next"] = age+float(cfg.recharge_s)
	q.erase("lure")
	if spec.form in ["burst","nova","wall"] or charge_left<=0:
		gates.erase(q)
	note("reserve",charge_left)


func _seek(q: Dictionary,sites: Array) -> void:
	q.erase("lure")
	if q.mode in ["fall","wand"] or q.single!=0 or age<float(q.get("next",0.0)):
		return
	var choices := []
	for pt: Dictionary in sites:
		if pt.has("f"):
			if not eligible(pt.f) or int(spent.get(pt.f.get_instance_id(),0))>=int(cfg.per_body):
				continue
			var c := pt.duplicate()
			c.at = skin_at(pt.f,q.at)
			choices.append(c)
		elif not pt.has("piece"):
			choices.append(pt)
	var pick := Arc.nearest(self,choices,q.at,Tuning.f("combo.sprite.seek_m"))
	if pick.is_empty():
		return
	q["lure"] = pick.at
	if q.at.distance_to(pick.at)<=Tuning.f("combo.sprite.arc_m"):
		_zap(q,pick)


func upkeep(dt: float) -> void:
	super(dt)
	jolts = jolts.filter(func(j):return age-float(j.born)<0.21)
	if earth or age<scan_due or gates.is_empty() or charge_left<=0:
		return
	scan_due = age+float(cfg.scan_s)
	var sites := Arc.conductors(self,ev.tip)
	for q: Dictionary in gates.duplicate():
		if charge_left>0:
			_seek(q,sites)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or school not in ["earth","gravity"]:
		return
	if school=="gravity":
		super(school,at,r,energy,origin)
		return
	for q: Dictionary in gates:
		if q.at.distance_to(at)<=r+float(q.r) and sees(at,q.at):
			charge_left = 0
			earth = true
			note("discharged",q.at)
			break


func extra() -> bool:
	return super() or not jolts.is_empty()


func stop_all() -> void:
	jolts.clear()
	spent.clear()
	super()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.071,Color("fff191"),1.02)
	super(out)
	var spin := 0.0 if quiet else age*9.0
	for q: Dictionary in gates:
		if q.mode=="fall" or earth or charge_left<=0:
			continue
		for i in 3:
			var d := Vector3.RIGHT.rotated(UP,spin+i*TAU/3.0)
			var tip: Vector3 = q.at+d*0.259+UP*0.14
			Ink.line(out,q.at,tip,0.072,CORE,1.25)
			Ink.line(out,tip,tip-d*0.092+UP*0.165,0.042,LILAC,0.91)
		if q.has("lure"):
			Ink.line(out,q.at,q.at.move_toward(q.lure,0.43),0.056,CORE,1.39)
	for j: Dictionary in jolts:
		var mid: Vector3 = j.a.lerp(j.b,0.54)+UP*0.14
		Ink.line(out,j.a,mid,0.074,CORE,1.41)
		Ink.line(out,mid,j.b,0.069,LILAC,1.27)
