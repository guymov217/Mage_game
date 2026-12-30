extends "res://scripts/duel/pairs/pressure_front.gd"
## The floor pays the recoil. A low stance taken before arrival
## cushions both beats. Changing stance later is still ordinary input.
const Chips := preload("res://scripts/duel/pairs/wave_debris.gd")
const TAG := &"ord_double_beat"
const GOLD := Color("f6be63")
var balances := {}
var risen := {}


func release_look() -> Dictionary:
	return {"chunks":[MINT,GOLD],"light":SKY,"sparks":[GOLD,SKY],"n":13}


func initial(q: Dictionary) -> void:
	q["low"] = bool(q.f.ripple_braced)
	q["floor"] = not q.f.in_air()


func _mobile(f: Fighter) -> bool:
	if not eligible(f) or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or is_instance_valid(f.holding) or f.has_meta(&"ord_treetop") or RuneTrap.has_status(f,"rooted"):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func heard(stamp: Dictionary) -> void:
	var f: Fighter = stamp.f
	if not _mobile(f) or not stamp.floor or f.in_air() or f.has_meta(TAG) or Tuning.i("combo.zone_control_hits")<1:
		return
	var span := Tuning.f("combo.ripple.beat_s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.08 or not RuneTrap.claim_control(f,span*2.0):
		return
	var q := {"id":f.get_instance_id(),"f":f,"low":stamp.low,"born":age,"next":age+span,"end":age+2.0*span,"up":false,"weight":[]}
	f.set_meta(TAG,self)
	balances[q.id] = q
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and p.fighter==f and not p.missing and not p.severed and not p.freeze and not p.stone and p.gravity_scale>0.0:
			q.weight.append({"p":p,"base":p.gravity_scale,"last":p.gravity_scale})
	_scale(q,Tuning.f("combo.ripple.heavy") if not q.low else 1.0)
	note("cushioned" if q.low else "deep",q.id)


func knee(f: Fighter) -> float:
	var q: Dictionary = balances.get(f.get_instance_id(),{})
	return float(cfg.bend_k) if not q.is_empty() and not q.low and not q.up and not retired else 0.0


func _scale(q: Dictionary,k: float) -> void:
	for a: Dictionary in q.weight.duplicate():
		var p: VoxelPart = a.p
		if not is_instance_valid(p) or not is_equal_approx(p.gravity_scale,a.last):
			q.weight.erase(a)
			continue
		if p.severed or p.missing or p.stone or p.freeze or p.fighter!=q.f:
			p.gravity_scale = a.base
			q.weight.erase(a)
			continue
		p.gravity_scale = float(a.base)*k
		a.last = p.gravity_scale


func _release(q: Dictionary) -> void:
	_scale(q,1.0)
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	balances.erase(q.id)


func _hop(q: Dictionary) -> void:
	var f: Fighter = q.f
	q.up = true
	if f.in_air() or not sees(f.torso.global_position,f.torso.global_position+UP*float(cfg.over_m)) or (is_instance_valid(f.head) and not sees(f.head.global_position,f.head.global_position+UP*float(cfg.over_m))):
		_release(q)
		note("no_floor",f)
		return
	_scale(q,Tuning.f("combo.ripple.light"))
	var lift := float(cfg.hop_mps)*float(cfg.cushion_k) if q.low else float(cfg.hop_mps)
	for a: Dictionary in q.weight:
		var p: VoxelPart = a.p
		var v := clampf(lift-p.linear_velocity.y,0.0,lift)
		p.apply_central_impulse(UP*v*p.mass)
	note("light",lift)
	cue("bubble_pop",f.torso.global_position)


func _touch_arc(q: Dictionary,old: float,now: float) -> void:
	super(q,old,now)
	if muted or q.blocked or risen.size()>=int(cfg.debris_n) or q.get("scan_m",0.0)>now:
		return
	q["scan_m"] = now+0.36
	var a: Vector3 = q.from
	var ray: Vector3 = q.dir
	var center: Vector3 = q.from if q.ring else q.at
	for p: Breakable.Piece in Chips.candidates(self,center,now+1.78 if q.ring else float(cfg.chip_m)):
		if risen.size()>=int(cfg.debris_n):
			break
		if risen.has(p.get_instance_id()) or p.has_meta(&"ord_grabbed") or p.has_meta(&"ord_woken_prop"):
			continue
		var d := p.global_position-a
		var span := d.slide(UP).length() if q.ring else d.dot(ray)
		if span<old-0.5 or span>now+0.14 or (not q.ring and d.slide(ray).length()>float(cfg.chip_m)) or not Chips.visible(self,p,a):
			continue
		Chips.wake(p)
		risen[p.get_instance_id()] = true
		p.apply_central_impulse(UP*p.mass*float(cfg.chip_mps))
		note("jumping",p)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for q: Dictionary in balances.values():
		if age>=q.end or not _mobile(q.f) or not q.f.has_meta(TAG) or q.f.get_meta(TAG)!=self:
			_release(q)
		elif age>=q.next and not q.up:
			_hop(q)


func _lifted(at: Vector3,r: float) -> void:
	for q: Dictionary in balances.values():
		if is_instance_valid(q.f) and is_instance_valid(brushes(q.f,at,r)) and sees(at,q.f.torso.global_position):
			_release(q)
			note("freed",q.id)


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if school=="levitation":
		_lifted(at,r)


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	var nearby := false
	for q: Dictionary in fronts:
		if q.ring:
			var d: Vector3 = at-q.from
			nearby = absf(d.slide(UP).length()-float(q.radius))<r+0.36 and absf(d.y)<r+1.18 and sees(q.from,at)
		else:
			nearby = at.distance_to(q.at)<r+float(q.r) and sees(q.at,at)
		if nearby:
			break
	if nearby or fronts.is_empty():
		super(at,r)
	_lifted(at,r)


func active() -> bool:
	return super() or not balances.is_empty()


func retire() -> void:
	for q: Dictionary in balances.values():
		_release(q)
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	for i in 3:
		var d := flat_aim().rotated(UP,seed+i*TAU/3.0)
		var tip := at+UP*k*(0.69+0.12*sin(t*4.0+i))
		Ink.line(out,at+d*0.17,tip,0.061,SKY)
		Ink.line(out,tip,tip+d*0.18-UP*0.23,0.072,GOLD)


func _details(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in balances.values():
		if not is_instance_valid(q.f):
			continue
		var a: Vector3 = q.f.torso.global_position
		var d := UP if q.up else -UP
		for i in 4:
			var v := flat_aim().rotated(UP,i*TAU/4.0)
			var reach := 0.56 if q.up else (0.22 if q.low else 0.41)
			var tip := a+v*0.43+d*(reach+(0.0 if quiet else 0.054*sin(12.0*t)))
			var ink := SKY if q.up else GOLD
			var across := v.cross(UP)
			if not q.up:
				Ink.line(out,tip-d*0.25-across*0.139,tip-d*0.25+across*0.139,0.098,ink,0.72)
			for sign_: float in [-1.0,1.0]:
				Ink.line(out,tip,tip+across*0.141*sign_-d*0.16,0.068,ink,0.88)
				if q.up:
					Ink.line(out,tip-d*0.19,tip+across*0.107*sign_-d*0.302,0.054,MINT,0.86)
