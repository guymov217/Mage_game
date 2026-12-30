extends "res://scripts/duel/pairs/red_shutter.gd"
## The ticket is paid before this cast exists. Only the portion opened
## on this forearm may rewind. No stolen blood, mana shortfall, old
## wound, internal loss or shared bowl can ever be refunded.
const GOLD := Color("ffc25a")
const AMBER := Color("fa7432")
const Rim := preload("res://scripts/duel/pairs/wing_etch.gd")
const TICKET := &"ord_red_time"
var arm: VoxelPart
var allowance := 0.0
var allocated := 0.0
var repaid := 0.0
var remits := []
var broken_clock := false
var receipts := {}
var stream_due := 0.0
var pulse := -1.0


func start() -> void:
	arm = casting_arm()
	var price := maxf(0.0,float(Grammar.extras(spec).get("blood_price",0.0))-float(ev.get_meta(&"paid_from_bowl",0.0)))
	allowance = minf(ev.wound_bleed,price*Tuning.f("blood.debt_bleed_per_mana"))
	if is_instance_valid(arm) and allowance>0.0:
		if not source.has_meta(TICKET):
			source.set_meta(TICKET,{})
		var ledger: Dictionary = source.get_meta(TICKET)
		ledger[self] = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[INK[1],INK[2]],"light":AMBER,"sparks":[GOLD,INK[3]],"n":12}


func _arrow(t: float,v: float) -> Array:
	var out := super(t,v)
	for i in 7:
		var a := UP.rotated(Vector3.BACK,TAU*i/7.0+(0.0 if calm else t*5.01))
		out.append(VoxelShape.cube(a*0.216+Vector3.BACK*0.27,0.092,GOLD,1.14))
	Rim.line(out,Vector3.BACK*0.28,Vector3.BACK*0.28+UP*0.17,0.068,AMBER,1.21)
	return out


func nova() -> void:
	super()
	pulse = age+0.31


func _pulse_again() -> void:
	pulse = -1.0
	var a := feet_point()+UP*0.86
	for row: Array in near(a,float(cfg.nova_m)):
		var f: Fighter = row[0]
		if supports(f):
			receive(f,row[2],row[2].global_position,a.direction_to(row[2].global_position))
	splash(a,UP,12,1.76,0.073,[AMBER,GOLD,INK[2]],0.76)
	note("second_pulse")


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or retired or f==source or Suture.friendly(self,f):
		return
	if spec.form!="beam" or not struck.has(f.get_instance_id()):
		super(f,p,at,dir)
		if spec.form=="beam":
			stream_due = age+Tuning.f("combo.blood_time.delay_s")
		return
	if age<stream_due or not eligible(f) or p.severed or p.missing or warded(f,dir,at,"blood"):
		return
	stream_due = age+Tuning.f("combo.blood_time.delay_s")
	var h := blow(f,p,at,dir,budget*0.147,"blood","cut")
	if h!=null:
		h.wet = float(Grammar.element("blood").wet)
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"red_eye",get_instance_id())
		h.set_meta(&"depth_k",by_size("depth")*Tuning.f("blood.power")*0.43)
		SpellHits.set_edge(h,dir.cross(UP).normalized()*0.083)


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	# Red Shutter calls this only after its exact hit landed on live
	# tissue or a creature lost actual cells to this particular spell.
	if retired or not is_instance_valid(f) or p.fighter!=f or p.severed or p.missing or f==source or Suture.friendly(self,f):
		return
	if not f is Creature:
		if SpellHits.cauterized(p):
			return
		p.bleed += float(cfg.nick)*minf(1.0,spec.power)
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p,0.19)
	note("opened",f.get_instance_id())
	if broken_clock or not _live_cut():
		return
	var id := f.get_instance_id()
	if receipts.has(id) and spec.form!="beam":
		return
	receipts[id] = true
	var fraction := 0.5 if spec.form in ["wall","nova","burst","beam","raise"] else 1.0
	var share := minf(allowance*fraction,allowance-allocated)
	if share<=0.00001:
		return
	allocated += share
	remits.append({"at":at,"p":p,"local":p.to_local(at),"born":age,"due":age+Tuning.f("combo.blood_time.delay_s"),
		"flow":share,"held":0.0})
	note("promised",share)
	cue("orb_seat",at)


func _live_cut() -> bool:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(arm) or arm!=casting_arm() or arm.fighter!=source:
		return false
	ev.sync_cut(arm)
	return ev.open_cut>0.00001 and arm.bleed>0.00001


func trace_spill(owner: Fighter,actual: float,dt: float) -> float:
	if retired or broken_clock or owner!=source or remits.is_empty() or actual<=0.0 or not _live_cut():
		return 0.0
	for key: StringName in [&"cocoon_dry",&"rime_stump",&"chilblain_hold",&"blood_finger"]:
		if arm.has_meta(key):
			return 0.0
	var rate := 1.0
	if owner.has_meta(&"hour_grip"):
		rate = float(owner.get_meta(&"hour_grip").speed(owner))
	var left := minf(ev.open_cut,arm.bleed)
	var reserved := 0.0
	for q: Dictionary in remits:
		var own := minf(left,float(q.flow))
		var keep := minf(actual-reserved,owner.blood_lost(own*rate,dt)*Tuning.f("combo.blood_time.refund"))
		q.held = float(q.held)+keep
		reserved += keep
		left -= own
	return reserved


func _return(q: Dictionary) -> void:
	remits.erase(q)
	if broken_clock or not _live_cut():
		return
	var share := minf(float(q.flow),ev.open_cut)*Tuning.f("combo.blood_time.refund")
	var saved := minf(share,arm.bleed)
	if saved<=0.00001:
		return
	arm.bleed -= saved
	ev.sync_cut(arm)
	var back := minf(float(q.held),maxf(0.0,100.0-source.blood))
	source.blood += back
	repaid += saved
	note("returned_blood",back)
	note("rebate",repaid)
	cue("orb_seat",arm.global_position)
	splash(arm.global_position,UP,10,1.38,0.059,[INK[2],AMBER,GOLD],1.03)


func _owns_needle(p: SolidPieces.Piece) -> bool:
	return p.caster==source and not p.has_meta(&"catcher_hold") and not p.has_meta(&"catcher_return")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="life" and _live_cut():
		close_price(at,r,"sealed")
		if told.has("sealed"):
			broken_clock = true
			remits.clear()
			if spec.form=="beam" and ev.held_fn.is_valid():
				var pen := ev.held_fn.get_object() as Caster
				if pen!=null and pen.beam_state().get("ev")==ev:
					pen.beam_state().clear()
			retire()
	elif school=="chaos":
		if is_instance_valid(arm) and arm.global_position.distance_to(at)<=r+0.17 and sees(at,arm.global_position):
			broken_clock = true
		for q: Dictionary in remits:
			if at.distance_to(q.at)<=r+0.27 and sees(at,q.at):
				broken_clock = true
		for shot: SolidPieces.Piece in thrown:
			if shot.in_flight() and _owns_needle(shot) and shot.pos.distance_to(at)<=r+shot.radius and sees(at,shot.pos):
				broken_clock = true
		if broken_clock:
			remits.clear()
			note("scrambled",at)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if pulse>=0.0 and age>=pulse:
		_pulse_again()
	for q: Dictionary in remits.duplicate():
		if not _live_cut():
			remits.clear()
			break
		if is_instance_valid(q.p) and not q.p.severed and not q.p.missing:
			q.at = q.p.to_global(q.local)
		if age>=float(q.due):
			_return(q)


func busy() -> bool:
	return super() or pulse>=0.0 or not remits.is_empty()


func retire() -> void:
	# Liquid shots remain real bodies when taken by a Catcher.
	for p: SolidPieces.Piece in thrown.duplicate():
		if not _owns_needle(p):
			thrown.erase(p)
	if is_instance_valid(source) and source.has_meta(TICKET):
		var ledger: Dictionary = source.get_meta(TICKET)
		ledger.erase(self)
		if ledger.is_empty():
			source.remove_meta(TICKET)
	pulse = -1.0
	remits.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	if held>=0.0 and not retired and not jet.is_empty():
		# The return clock's gold glint winds along the existing dark red stream.
		var start: Vector3 = jet.from+UP*0.054
		var end: Vector3 = jet.to+UP*0.054
		for strip in 10:
			Rim.line(out,start.lerp(end,strip/10.0),start.lerp(end,(strip+1)/10.0),0.083,GOLD,1.06)
	if not is_instance_valid(arm):
		return
	for q: Dictionary in remits:
		var far := arm.global_position
		var u := clampf((age-float(q.born))/maxf(0.001,float(q.due)-float(q.born)),0.0,1.0)
		var clock: Vector3 = q.at+UP*0.36
		for n in 8:
			var axis := UP.rotated(flat_aim(),n*TAU/8.0)
			out.append(VoxelShape.cube(clock+axis*0.27,0.088,GOLD if n%2 else AMBER,0.95))
		Rim.line(out,clock,clock+UP.rotated(flat_aim(),-TAU*u)*0.235,0.074,GOLD,1.14)
		for n in 17:
			var x := clampf(u*1.2-n*0.012,0.0,1.0)
			var a: Vector3 = q.at.lerp(far,x)+UP*sin(PI*x)*0.51
			out.append(VoxelShape.cube(a,0.045+(16-n)*0.004,GOLD if n<4 else INK[2],1.07))
