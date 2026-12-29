extends "res://scripts/duel/pairs/gravity_cast.gd"
## Gravity then Size. A fixed warning precedes every fall. The heavy
## rider applies to real landing energy. It cannot manufacture a fall.
const BodyStep := preload("res://scripts/duel/pairs/measure_body.gd")
const MASS := &"ord_drop_mass"
const HEAVY := &"ord_heavy_drop"
const STAMP := preload("res://scripts/duel/pairs/wing_etch.gd")
var changes := {}
var reverse := false
var quiet := false
var self_paid := false
var drop_hits := BodyStep.Contacts.new()


func start() -> void:
	court.hits.landed.connect(_read_drop)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	if ev.result!=null and ev.result.glyphs.size()>1:
		reverse = ev.result.glyphs[1].polarity==RecognitionResult.Polarity.REVERSED
	super()


func _weigh(f: Fighter,p: VoxelPart) -> void:
	if f.has_meta(MASS) or f.has_meta(HEAVY) or f.has_meta(BodyStep.BUSY):
		return
	var k := Tuning.f("size.payload_step_down" if reverse else "size.payload_step_up")
	var span := float(cfg.step_s)*Tuning.f("combo.payload_share")
	var q := BodyStep.begin(self,f,p,k,span)
	if q.is_empty():
		return
	q["born"] = age
	q["last"] = -1.0
	q["rebound"] = reverse
	q["exponent"] = clampf(k*k*k,0.31,Tuning.f("size.max_mass_mult"))
	f.set_meta(MASS,self)
	if not reverse:
		f.set_meta(HEAVY,true)
	changes[q.id] = q
	note("ballast",k)
	cue("rock_knock",p.global_position)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.fighter != f:
		return false
	d = flat_aim() if d.is_zero_approx() else d.normalized()
	if not sky and warded(f, d, at, spec.subject):
		return false
	var cells: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, budget * float(cfg.hit_k) * k, spec.subject)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	if wet or p == f.head or p == f.torso or spec.form in ["rune", "imbue", "beam"] or spec.size_class == RecognitionResult.Size.SMALL or k < 0.74:
		h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power * k), 0.65, 1.0))
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	var speed := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.69, 1.0)
	h.set_meta(&"gauge_body", true)
	drop_hits.watch(h, f, p, cells, self, {"at":h.point, "push":push, "speed":speed, "frozen":frozen})
	return true


func _read_drop(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if not retired and is_instance_valid(source) and drop_hits.read(h, f, p, result) and not f is Creature:
		_confirm_drops()


func _confirm_drops() -> void:
	for q: Dictionary in drop_hits.take(self):
		var f: Fighter = q.f
		if not eligible(f) or f.untouchable or not BodyStep.hostile(self, f):
			continue
		var part: VoxelPart = q.p
		if q.has("arrival"):
			var stamp: Dictionary = q.h.get_meta(&"forge_arrival", {})
			part = stamp.get("receiver")
		if not is_instance_valid(part) or part.fighter != f or part.missing or part.severed or part.freeze or part.stone:
			continue
		pay_off_at(f, q.push, float(q.speed) / maxf(0.1, Tuning.f("knockback.gain_hit")), Chart.coating(wet, q.frozen), spec.subject, part, q.at)
		note("pressure", f.get_instance_id())
		if spec.form == "imbue":
			note("returned", f.get_instance_id())
		_weigh(f, part)


func opened(q: Dictionary) -> void:
	if spec.form=="nova" and not self_paid and flat_gap(source,q.at)<=float(cfg.ring_m)+0.54:
		self_paid = true
		_weigh(source,source.torso)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat>0 and h.kind!="burn" and h.momentum()>0 and not self_paid:
		self_paid = true
		_weigh(source,source.torso)
	super(h,p)


func landing_factor(f: Fighter,drop: float) -> float:
	if retired or not changes.has(f.get_instance_id()) or drop<=0.0:
		return 1.0
	var q: Dictionary = changes[f.get_instance_id()]
	if age>=float(q.end) or age-float(q.last)<0.32:
		return 1.0
	q.last = age
	var k := clampf(1.0+(float(q.exponent)-1.0)*float(cfg.fall_k),0.76,1.39)
	if reverse:
		q.rebound = true
	note("landing_factor",k)
	return k


func _release(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(MASS) and q.f.get_meta(MASS)==self:
		q.f.remove_meta(MASS)
		if not reverse:
			q.f.remove_meta(HEAVY)
	changes.erase(q.id)
	BodyStep.finish(self,q)


func _bounce(q: Dictionary) -> void:
	var f: Fighter = q.f
	if not q.rebound or f.torso.freeze or is_instance_valid(f.grabbed_by) or f.state!="stand" or Knockback.guarded(f):
		return
	var y := f.torso.global_position
	var foot := ground(y,1.62)
	if not foot.is_finite() or f.in_air() or not sees(y,y+UP*1.04):
		return
	if f.torso.linear_velocity.y>0.43:
		return
	var v := Knockback._cap(f,UP*minf(Tuning.f("combo.size_bounce"),2.86))
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.missing and not part.severed and not part.freeze:
			part.apply_central_impulse(v*part.mass)
	q.rebound = false
	note("bounce",q.id)
	cue("orb_seat",foot)


func after(_dt: float) -> void:
	_confirm_drops()
	for q: Dictionary in changes.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) \
				or (q.f != source and not BodyStep.hostile(self, q.f)):
			_release(q)
		elif reverse and age-float(q.born)>0.031:
			_bounce(q)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="size":
		return
	for q: Dictionary in changes.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			var mid: Vector3 = q.f.torso.global_position
			if at.distance_to(mid)<=r+0.65 and sees(at,mid):
				_release(q)


func busy() -> bool:
	return not changes.is_empty() or not drop_hits.waiting.is_empty() or super()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_read_drop):
		court.hits.landed.disconnect(_read_drop)
	drop_hits.waiting.clear()
	for q: Dictionary in changes.values():
		_release(q)
	super()


func details(out: Array) -> void:
	var ink := Color("ff9547") if not reverse else Color("ffdd90")
	var side := flat_aim().cross(UP)
	var rise := UP if reverse else -UP
	for q: Dictionary in marks:
		var u := clampf((age-float(q.born))/maxf(0.001,float(q.due)-float(q.born)),0.0,1.0)
		var at: Vector3 = q.at + UP*(1.54 if q.lifted else lerpf(float(cfg.drop_m),0.41,u*u*u))
		for j in 3:
			var y := at+rise*(0.36+j*0.14)
			for n in [-1,1]:
				STAMP.line(out,y+side*n*0.43-rise*0.28,y,0.083,ink,0.74)
	for q: Dictionary in changes.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var t := 0.0 if quiet else age
		var a: Vector3 = q.f.torso.global_position
		for j in 5:
			var axis := side.rotated(UP,j*TAU/5.0+t*0.79)
			var p := a+axis*0.46+rise*0.19
			var tangent := axis.cross(UP)
			for n in [-1,1]:
				STAMP.line(out,p+tangent*n*0.13-rise*0.15,p,0.069,ink,0.69)
			out.append(VoxelShape.cube(p+rise*0.14,0.102,Chart.GEM,0.64))
