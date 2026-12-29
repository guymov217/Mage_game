extends "res://scripts/duel/pairs/relay_light.gd"
## One lit hemisphere, keyed to the ray's last segment after glass or mirrors.
## Only shoulder, arm, thigh and shin move. A beam can move the pattern but
## never gets a second pit, more control time or another hand on the scale.
const Step := preload("res://scripts/duel/pairs/measure_body.gd")
const HALF := &"ord_lit_half"
const HOT := Color("ffa94a")
const COOL := Color("6ee6ff")
const IVORY := Color("fffbe0")
var halves := {}
var _half_receipts := Step.Contacts.new()
var answer := {}
var small := false
var still := false


func start() -> void:
	lasting = true
	court.hits.landed.connect(_half_landed)
	still = is_instance_valid(court.hud) and court.hud.reduce_motion
	small = ev.result != null and ev.result.glyphs.size() > 1 and ev.result.glyphs[1].polarity == RecognitionResult.Polarity.REVERSED
	super()


func release_look() -> Dictionary:
	return {"chunks":[IVORY,HOT,COOL], "sparks":[IVORY,HOT], "light":HOT, "n":10}


func _side(f: Fighter, at: Vector3, d: Vector3) -> String:
	var right := Vector3.RIGHT.rotated(UP,f.yaw)
	var facing := right.dot(-d)
	if absf(facing) < 0.21:
		facing = right.dot(at-f.torso.global_position)
	return "L" if facing < 0.0 else "R"


func _eligible_half(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze or is_instance_valid(f.grabbed_by):
		return false
	if f.state in ["down","rising"] or Knockback.guarded(f):
		return false
	return not f is Creature or (not (f as Creature).boss and not (f as Creature).reactor().guarded() and float(home.room.yields(f)) > 0.0)


func _clear_parts(q: Dictionary) -> void:
	for row_: Array in q.parts:
		if is_instance_valid(row_[0]):
			var part: VoxelPart = row_[0]
			part.mass = maxf(0.001,part.mass-float(row_[1]))
			part.remove_meta(Step.BULK)
	q.parts.clear()


func _collect(q: Dictionary, p: VoxelPart, side: String) -> void:
	var f: Fighter = q.f
	var include := []
	if f is Creature:
		var right := Vector3.RIGHT.rotated(UP,f.yaw)
		for piece: VoxelPart in f.parts:
			if is_instance_valid(piece) and piece != f.torso and (piece.global_position-f.torso.global_position).dot(right)*(1.0 if side=="R" else -1.0)>0.065:
				include.append(piece)
		if include.is_empty():
			include.append(p)
	else:
		if not q.boot:
			for key: String in ["upperArm","forearm"]:
				include.append(f.by_name.get(key+side))
		if not q.own:
			for key: String in ["thigh","shin"]:
				include.append(f.by_name.get(key+side))
	_clear_parts(q)
	q.side = side
	for part: VoxelPart in include:
		if not is_instance_valid(part) or part.freeze or part.severed or part.missing:
			continue
		var delta := (float(q.k)-1.0)*0.44*minf(part.mass,part.nominal_mass)
		part.mass += delta
		part.set_meta(Step.BULK,q.k)
		q.parts.append([part,delta])
	q.lean = (-1.0 if side=="R" else 1.0) * (-1.0 if small else 1.0)
	if spec.form == "burst":
		q.lean *= 1.14


func _fit(f: Fighter, part: VoxelPart, side: String, own := false) -> void:
	if not _eligible_half(f) or f.has_meta(Step.BUSY) or f.has_meta(HALF):
		return
	var duration := minf(float(cfg.span_s),spec.duration_s) if own else float(cfg.span_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if duration < 0.055 or (not own and (Tuning.i("combo.zone_control_hits") < 1 or not RuneTrap.claim_control(f,duration))):
		return
	var step := Tuning.f("size.payload_step_down" if small else "size.payload_step_up")
	var k := clampf(lerpf(1.0,step,clampf(Tuning.f("combo.payload_share")*spec.power,0.64,1.0)),0.72,1.36)
	var q := {"f":f, "id":f.get_instance_id(), "parts":[], "side":side, "own":own, "boot":spec.form=="rune",
		"k":k, "born":age, "end":age+duration, "lean":0.0}
	_collect(q,part,side)
	if q.parts.is_empty():
		return
	f.set_meta(Step.BUSY,get_instance_id())
	f.set_meta(HALF,self)
	halves[q.id] = q
	note("lit_half",side)


func _release(q: Dictionary) -> void:
	_clear_parts(q)
	if is_instance_valid(q.f) and q.f.get_meta(HALF,null)==self:
		q.f.remove_meta(HALF)
		if q.f.get_meta(Step.BUSY,0)==get_instance_id():
			q.f.remove_meta(Step.BUSY)
	halves.erase(q.id)
	note("levelled",q.id)


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not eligible(f) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed or not at.is_finite():
		return
	var side := _side(f,at,dir)
	if spec.form=="rune" and not f is Creature:
		side = "L" if p == f.by_name.get("shinL") else "R"
	var id := f.get_instance_id()
	if struck.has(id):
		if spec.form=="beam" and halves.has(id) and side != halves[id].side:
			_collect(halves[id],p,side)
		return
	# The optical trace gives the real contact, including off-centre
	# rays. Reserve one wound now. The queue decides if it took.
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f,way,at,"light"):
		return
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id<=0 else 0
	var h := blow(f,p,at,way,budget*float(cfg.hit_k)*k,"light","burn",0.2)
	if h == null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"gauge_body",true)
	eats(h,float(cfg.get("pit_m",0.038)))
	var flat := way.slide(UP)
	_half_receipts.watch(h,f,p,cells,self,{"side":side,"at":h.point,"cancelled":false,
		"way":flat.normalized() if flat.length()>0.05 else flat_aim()})


func eligible(f: Fighter) -> bool:
	return not retired and Step.hostile(self,f) and _light_target(f) and not f.untouchable


func _half_landed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not _half_receipts.waiting.has(h):
		return
	if not robe_contact(result) or result.get("blocked",false) or (not f is Creature and not result.has("dmg")):
		_half_receipts.waiting.erase(h)
	elif _half_receipts.read(h,f,p,result) and not f is Creature:
		_settle_halves()


func _settle_halves() -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		_half_receipts.waiting.clear()
		return
	for q: Dictionary in _half_receipts.take(self):
		var f: Fighter = q.f
		var p: VoxelPart = q.h.get_meta(&"forge_arrival",{}).get("receiver") if q.has("arrival") else q.p
		if not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.stone or p.freeze:
			continue
		var tint := COOL if small else HOT
		var look := {"kind":"plaster","colors":[Color("fffbe0"),tint],"fill":0.084,"emit":1.26,
			"climb_s":0.11,"burn_s":0.2,"linger_s":0.34}
		var speed := maxf(Tuning.f("combo.min_body_impact"),float(cfg.recoil_mps))
		pay_off_at(f,q.way,speed,look,"light",p,q.at)
		note("pit",p)
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
		if not q.cancelled:
			_fit(f,p,q.side)


func imbue() -> void:
	super()
	if is_instance_valid(ev.caster) and is_instance_valid(ev.caster.held_wand()):
		var side: String = ev.caster.wand_side()
		_fit(source,source.arm[side].fore,side,true)


func _shed(h: HitEvent,_sleeve: VoxelPart) -> void:
	answer = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func walk_curve(f: Fighter,velocity: Vector3) -> Vector3:
	var q: Dictionary = halves.get(f.get_instance_id(),{})
	if q.is_empty() or q.own or DuelDodge.passing(f):
		return velocity
	var turn := float(q.lean)*Tuning.f("combo.lopsided.curve")
	var u := clampf((age-float(q.born))*2.25,0.0,1.0)
	var along := velocity.slide(UP).normalized().dot(Vector3.RIGHT.rotated(UP,f.yaw))
	# The leg affects lateral steering, never flight or jump height.
	return velocity.slide(UP).rotated(UP,turn*u)*(1.0-turn*along*0.39)+UP*velocity.y


func tilt(f: Fighter,axis: Vector3,hand: String) -> Vector3:
	var q: Dictionary = halves.get(f.get_instance_id(),{})
	if q.is_empty() or q.own or q.boot or (not hand.is_empty() and hand!=q.side):
		return axis
	return axis.rotated(UP,float(q.lean)*Tuning.f("combo.lopsided.aim_bias"))


func launch_half(f: Fighter,hand: String,shot: CastEvent) -> void:
	var q: Dictionary = halves.get(f.get_instance_id(),{})
	if q.is_empty() or hand!=q.side:
		return
	if q.own:
		var step := shot.aim_dir * float(cfg.reach_m) * (-0.5 if small else 1.0)
		if sees(shot.tip,shot.tip+step):
			shot.tip += step
			shot.lock_point += step
		return
	shot.aim_dir = tilt(f,shot.aim_dir,hand)
	shot.lock_point = shot.tip+shot.aim_dir*shot.tip.distance_to(shot.lock_point)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school in ["size","shadow"]:
		for pending: Dictionary in _half_receipts.waiting.values():
			if at.distance_to(pending.at)<=r+0.69:
				pending.cancelled = true
		for q: Dictionary in halves.values():
			if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and at.distance_to(q.f.torso.global_position)<=r+0.69:
				_release(q)


func work(dt: float) -> void:
	super(dt)
	_settle_halves()
	if retired:
		return
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		answer = coat_grab(source.grabbed_by,source.torso.global_position)
		coat = 0.0
		note("shed")
	if not answer.is_empty():
		for item: Array in near(answer.at,float(cfg.coat_m)):
			if coat_from(item[0],answer):
				relay(item[0],answer.at,false)
				break
		answer.clear()
	for q: Dictionary in halves.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or (not q.own and not Step.hostile(self,q.f)) or not _eligible_half(q.f) or (q.own and coat<=0.0) or q.parts.is_empty():
			_release(q)


func busy() -> bool:
	return super() or not halves.is_empty() or not answer.is_empty() or not _half_receipts.waiting.is_empty()


func retire() -> void:
	_half_receipts.waiting.clear()
	for q: Dictionary in halves.values():
		_release(q)
	answer.clear()
	super()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


## A gilded pendulum with only one pan. The break on one side indicates
## which hand is free even with no colour and a stationary camera.
func _pan(out: Array,at: Vector3,h: Vector3,r: float) -> void:
	var tint := COOL if small else HOT
	var pulse := 0.0 if still else sin(age*4.7)*0.11
	for i in 17:
		var u := float(i)/16.0
		var a := PI*(u-0.5)
		var v := h*cos(a)*(0.74+pulse)+UP*sin(a)
		out.append(VoxelShape.cube(at+v*r,0.055+0.053*absf(sin(a)),tint if i%4 else IVORY,1.38))
	for i in 8:
		out.append(VoxelShape.cube(at+h*(0.5-float(i)/7.0)*r-UP*r*0.17,0.051,IVORY,1.02))
	for i in 4:
		out.append(VoxelShape.cube(at+h*(0.5+i*0.04)*r-UP*(i*0.067+0.17*r),0.056+i*0.018,tint,1.23))


## Keep the balance beam legible between optical pulses. Each segment is
## already clipped by Needle, including redirects and stops at a Ward.
## Only the picture persists. A pulse never fires from the drawing code.
var _lit_path: Array = []


func _paint_balance_beam(out: Array, tint: Color) -> void:
	if not streaks.is_empty():
		_lit_path = streaks
	elif _lit_path.is_empty() or age >= float(_lit_path[0].born) + float(cfg.beat_s):
		_lit_path = []
	for line: Dictionary in _lit_path:
		var a: Vector3 = line.a
		var b: Vector3 = line.b
		var progress := clampf((age - float(line.born)) / float(cfg.beat_s), 0.0, 1.0)
		var size_m := 0.067 if still else lerpf(0.082, 0.058, progress)
		var color := IVORY.lerp(tint, 0.45 if still else progress * 0.76)
		var count := clampi(ceili(a.distance_to(b) / 0.056), 1, 260)
		for i in count:
			var t := (i + 0.5) / count
			var pt := a.lerp(b, t)
			var remaining := pt.distance_to(b)
			out.append(VoxelShape.cube(pt, minf(size_m, remaining), color, 1.4))
			if i % 12 == 6 and remaining > 0.16:
				# Ticks grow towards the heavy end. Invert them for shrink.
				var height := lerpf(0.035, 0.115, 1.0 - t if small else t)
				out.append(VoxelShape.cube(pt + UP * height, 0.044, tint, 1.2))


func paint(out: Array) -> void:
	var tint := COOL if small else HOT
	if held >= 0.0 and not retired and spec.form == "beam":
		_paint_balance_beam(out, tint)
	else:
		_lit_path = []
		paint_light(out, tint)
	var side := flat_aim().cross(UP)
	if lamp.is_finite():
		_pan(out,lamp,side,0.48)
	if not trap.is_empty():
		for i in 15:
			var u := i/14.0
			var pt: Vector3 = trap.at+UP*0.05+side*sin(PI*u)*0.49+flat_aim()*(u-0.5)*1.25
			out.append(VoxelShape.cube(pt,0.114,IVORY if i%4==0 else COOL if small else HOT,1.12))
	if halo.is_finite():
		for i in 11:
			var d := side.rotated(UP,TAU*i/11)
			_pan(out,halo+d*spec.radius_m*minf(1.0,age/float(cfg.ring_s)),d,0.34)
	for foot: Vector3 in posts:
		for i in 10:
			out.append(VoxelShape.cube(foot+UP*(0.09+i*0.18),0.077,IVORY if i%3 else HOT,1.04))
		_pan(out,foot+UP*1.68,side,0.29)
	for q: Dictionary in halves.values():
		if not is_instance_valid(q.f):
			continue
		var h := Vector3.RIGHT.rotated(UP,q.f.yaw)*(1.0 if q.side=="R" else -1.0)
		for row_: Array in q.parts:
			if is_instance_valid(row_[0]):
				var p: VoxelPart = row_[0]
				_pan(out,p.global_position+h*0.093,h,clampf(p.half_ext.length()*1.25,0.16,0.31))
