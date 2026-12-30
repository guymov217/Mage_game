extends "res://scripts/duel/pairs/hot_blood.gd"
## Transfer one paid supply of clotting. An opposing body takes the
## knock and the skin chips. The queue closes only this blow's flow.
const Vessel := preload("res://scripts/duel/pairs/blood_bank_art.gd")
const Trim := preload("res://scripts/duel/pairs/wing_etch.gd")
const ROSE := Color("ff4168")
const GREEN := Color("80f3ba")
const CREAM := Color("ffeed1")
const WINE := Color("711342")
var allowance := 0.0
var sent := 0.0
var sewn := {}
var stitches := []
var stopped := false
var coat_at := 0.0


func start() -> void:
	var paid := minf(ev.blood_debt,float(Grammar.extras(spec).get("blood_price",0.0)))
	allowance = minf(ev.open_cut,paid*Tuning.f("blood.debt_bleed_per_mana"))
	note("supply",allowance)
	super()


func release_look() -> Dictionary:
	return {"chunks":[WINE,ROSE],"sparks":[CREAM,GREEN],"light":ROSE,"n":14}


func bolt() -> void:
	fly("blood",_arrive,Vessel.dart)
	for p: SolidPieces.Piece in thrown:
		p.kind = "cut"
		p.mass_kg = float(Grammar.element("blood").mass)
	cue("hand_out",ev.tip)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or stopped or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		receive(f,hit.part,hit.at,hit.dir)
	splash(hit.at,UP,11,2.16,0.044,[ROSE,CREAM,GREEN],0.34)


func _wash_circle(cone: bool) -> void:
	var centre := feet_point()+UP*0.93
	var radius := float(cfg.fan_m if cone else cfg.ring_m)
	var patients := []
	for item: Array in near(centre,radius):
		var f: Fighter = item[0]
		var p: VoxelPart = item[2]
		var d := centre.direction_to(p.global_position)
		if cone and flat_aim().dot(d.slide(UP).normalized())<cos(deg_to_rad(float(cfg.half_deg))):
			continue
		if Suture.friendly(self,f):
			if Suture.has_wound(f):
				patients.append(f)
		else:
			receive(f,p,p.global_position,d)
	for ally: Fighter in patients:
		_mend(ally,allowance/maxf(1.0,float(patients.size())))
	flashes.append({"at":centre,"dir":flat_aim(),"cone":cone,"r":radius,"born":age})
	cue("bubble_pop",centre)


func nova() -> void:
	_wash_circle(false)


func burst() -> void:
	_wash_circle(true)


func imbue() -> void:
	set_coat(worn)
	coat_at = float(cfg.sew_s)
	cue("hand_close",source.torso.global_position)


func supports(f: Fighter) -> bool:
	if stopped or retired or not is_instance_valid(f) or not f.alive or not eligible(f):
		return false
	if Suture.friendly(self,f):
		return f!=source and sent<allowance and (spec.form=="beam" or not sewn.has(f.get_instance_id())) and Suture.has_wound(f)
	return not struck.has(f.get_instance_id())


func _mend(f: Fighter,limit: float) -> bool:
	if ev.has_meta(&"ord_bloom_patient") and (not is_instance_valid(f) or ev.get_meta(&"ord_bloom_patient")!=f.get_instance_id()):
		return false
	if stopped or retired or sent>=allowance or not Suture.friendly(self,f):
		return false
	for p: VoxelPart in Suture.wounds(f):
		if SpellHits.cauterized(p):
			continue
		# Never spend an Imbue on its own casting debt.
		var reserve := ev.open_cut if f==source and p==casting_arm() else 0.0
		var ordinary := maxf(0.0,p.bleed-reserve)
		var amount := minf(minf(allowance-sent,limit),ordinary+p.artery)
		if amount<=0.00001:
			continue
		var artery := minf(p.artery,amount)
		p.artery = maxf(0.0,p.artery-artery)
		p.bleed = maxf(0.0,p.bleed-(amount-artery))
		sent = minf(allowance,sent+amount)
		sewn[f.get_instance_id()] = true
		stitches.append({"p":p,"born":age,"ally":true})
		splash(p.global_position,UP,6,1.7,0.052,[GREEN,CREAM],0.71)
		note("mended",sent)
		cue("orb_seat",p.global_position)
		return true
	return false


func receive(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	if not supports(f):
		return
	if Suture.friendly(self,f):
		var k := float(cfg.dose_k) if spec.form=="beam" else (0.5 if spec.form=="wall" else 1.0)
		if preload("res://scripts/duel/pairs/false_target.gd").spend(f,at):
			sewn[f.get_instance_id()] = true
			sent = minf(allowance,sent+allowance*k)
			note("decoy",f)
			return
		_mend(f,allowance*k)
		return
	var h := point(f,p,at,d,Vessel.mark(true))
	if h==null:
		return
	h.set_meta(&"gift_close",true)
	h.set_meta(&"depth_k",minf(0.43,by_size("depth")*Tuning.f("blood.power")))
	eats(h,float(cfg.pit_m))
	stitches.append({"p":p,"born":age,"ally":false})
	note("pressure",f.get_instance_id())
	note("sealed_cut",p.part_name)
	cue("hand_close",h.point)


func _cross() -> void:
	if not trap.is_empty() and age>=float(trap.arm):
		for ally: Fighter in others():
			if not Suture.friendly(self,ally) or not supports(ally) or ally.in_air() or not on_bed(ally,trap.at,float(trap.r)):
				continue
			if _mend(ally,allowance):
				note("sprung",ally)
				trap.clear()
				break
	super()


func _stop(reason: String) -> void:
	if stopped:
		return
	stopped = true
	if spec.form=="beam" and ev.held_fn.is_valid():
		var pen := ev.held_fn.get_object() as Caster
		if pen!=null and pen.beam_state().get("ev")==ev:
			pen.beam_state().clear()
	held = -1.0
	jet.clear()
	trap.clear()
	line.clear()
	counters.clear()
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	note(reason)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if not retired and not stopped and school=="life":
		close_price(at,r,"closed")
		if told.has("closed"):
			_stop("starved")


func flame(at: Vector3,r: float) -> void:
	if retired or stopped:
		return
	var touched := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius:
			touched = true
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to).distance_to(at)<=r:
		touched = true
	for q: Dictionary in line:
		if near_flat(q.at,at,r+0.17):
			touched = true
	if not trap.is_empty() and near_flat(at,trap.at,r):
		touched = true
	if coat>0.0 and is_instance_valid(source) and at.distance_to(source.torso.global_position)<=r+0.38:
		touched = true
	if touched:
		_stop("cauterized")
		splash(at,UP,13,1.92,0.059,[WINE,ROSE,CREAM])
		cue("steam_hiss",at)


func work(dt: float) -> void:
	stitches = stitches.filter(func(s):return age-float(s.born)<0.43 and is_instance_valid(s.p))
	if not stopped and not retired:
		if ev.open_cut>0.0:
			ev.sync_cut(casting_arm())
			if ev.open_cut<=0.0:
				_stop("starved")
		if spec.form=="bolt":
			help_in_flight(_arrive)
		if coat>0.0 and age>=coat_at:
			coat_at = age+float(cfg.sew_s)
			_mend(source,allowance*float(cfg.dose_k))
	super(dt)


func busy() -> bool:
	return super() or not stitches.is_empty()


func retire() -> void:
	_stop("spent")
	stitches.clear()
	super()


func paint(out: Array) -> void:
	if not jet.is_empty():
		Vessel._thread(out,jet.from,jet.to,age,GREEN,0.13)
	for q: Dictionary in line:
		var high := 1.63 if q.post else 1.22
		var up := minf(1.0,age/float(cfg.arm_s))
		var foot: Vector3 = q.at+UP*0.08
		for s: float in [-1.0,1.0]:
			var prev := foot
			for i in 10:
				var u := (i+1.0)/10.0
				var next := foot+UP*high*u*up+flat_aim().cross(UP)*s*sin(TAU*u+age*2.8)*0.17
				Trim.line(out,prev,next,0.081,ROSE if s>0.0 else GREEN,0.46)
				prev = next
			out.append(VoxelShape.cube(prev,0.087,CREAM,0.71))
	if not trap.is_empty():
		for i in 6:
			var d := flat_aim().rotated(UP,i*TAU/6.0)
			var at: Vector3 = trap.at+UP*0.053
			Trim.line(out,at+d*0.12,at+d*0.64+d.cross(UP)*0.18,0.062,ROSE)
			Trim.line(out,at+d*0.64+d.cross(UP)*0.18,at+d*0.78,0.059,GREEN)
	if coat>0.0 and is_instance_valid(source):
		for s: float in [-1.0,1.0]:
			var a := source.torso.global_position+Vector3.RIGHT*0.22*s
			Trim.line(out,a+UP*0.2,a-UP*0.22,0.067,ROSE)
	for a: Dictionary in flashes:
		for i in 16:
			var d := flat_aim().rotated(UP,(i-7.5)*0.085 if a.cone else TAU*i/16.0)
			var v := minf(1.0,(age-float(a.born))/0.44)
			var tip: Vector3 = a.at+d*float(a.r)*v+UP*sin(v*PI)*0.24
			out.append(VoxelShape.cube(tip,0.121*(1.0-0.71*v),ROSE if i%2 else GREEN,0.89))
	for stitch: Dictionary in stitches:
		if not is_instance_valid(stitch.p):
			continue
		var u := (age-float(stitch.born))/0.43
		for i in 5:
			var y := UP*(i-2)*0.058
			var arm := Vector3.RIGHT*maxf(0.024,0.16*(1.0-u))
			Trim.line(out,stitch.p.global_position+y-arm,stitch.p.global_position+y+arm,0.046,GREEN if stitch.ally else CREAM,0.68)
