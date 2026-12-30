extends "res://scripts/duel/pairs/wearable_bead.gd"
## The rebound acts on one body, never the player's drawn stroke.
## A puddle can pass on a spark but cannot make a second wound.
const Layer := preload("res://scripts/duel/pairs/tincture_layer.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const TAG := &"ord_mercury_cuff"
const SILVER := Color("c1deff")
const EYE := Color("f560b8")
var coats := {}
var pools := []


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	super()


func bead_ink() -> Color:
	return SILVER


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(p) or p.has_meta(&"transmute_locked"):
		return super(f,p,at,d,k,frozen)
	# Capture before the physical hit signal. Any handler can turn
	# the victim or replace an attachment while the cut is pending.
	var origin := at-(flat_aim() if d.is_zero_approx() else d.normalized())*0.89
	var seen := Sight.sees(self,f,origin)
	var old := Plate.pick(f,p,at,maxf(0.12,p.half_ext.length()*1.16),false)
	var garment: ClothSurface
	if old.is_empty() and not f is Creature:
		garment = ClothLayer.surface(p)
	var ok := super(f,p,at,d,k,frozen)
	if ok:
		for stamp: Dictionary in pending.values():
			if stamp.f==f and stamp.p==p:
				stamp["seen"] = seen
				stamp["old"] = old
				stamp["garment"] = garment
	return ok


func _bind(stamp: Dictionary) -> void:
	var f: Fighter = stamp.f
	var p: VoxelPart = stamp.p
	if not stamp.has("old") or not eligible(f) or not mobile(f) or f.has_meta(TAG) or is_instance_valid(f.holding) or not is_instance_valid(p) or p.severed or p.stone or p.freeze or p.missing or p.fighter!=f or p.has_meta(&"transmute_locked"):
		return
	var old: Dictionary = stamp.get("old",{})
	if not old.is_empty() and not Plate.attached(old):
		return
	var list := [p]
	if spec.form=="beam" and not f is Creature:
		var shins := RuneTrap.shins_of(f)
		if shins.size()==2 and sees(stamp.at,shins[0].global_position) and sees(stamp.at,shins[1].global_position):
			list = shins
	var layers := []
	for limb: VoxelPart in list:
		var where: Vector3 = stamp.at if p==limb else limb.global_position
		var a := Layer.fit(self,f,limb,where,Tuning.f("combo.alch_psychic.slosh_mass")/list.size(),float(cfg.cap_kg)/list.size())
		if a.is_empty():
			continue
		if p==limb and (old.is_empty()!=a.cell.is_empty() or (not old.is_empty() and not is_same(old.ad,a.cell.ad))):
			Layer.release(self,a)
			continue
		if p==limb and not f is Creature and old.is_empty() and (not is_instance_valid(a.cloth) or a.cloth!=stamp.get("garment")):
			Layer.release(self,a)
			continue
		a["last"] = limb.linear_velocity
		a["swing"] = Vector3.ZERO
		a["lag"] = Vector3.ZERO
		layers.append(a)
	if layers.is_empty():
		return
	var span := control(f,Tuning.f("combo.alch_psychic.invert_s") if stamp.get("seen",false) else float(cfg.rear_s))
	if span<=0.0:
		for a: Dictionary in layers:
			Layer.release(self,a)
		return
	f.set_meta(TAG,self)
	var q := {"id":f.get_instance_id(),"f":f,"layers":layers,"end":age+span,"awake":bool(stamp.get("seen",false)),"shake":0.0,"kicks":0.0}
	coats[q.id] = q
	note("sloshing" if q.awake else "weight",q.id)
	cue("bubble_pop",layers.front().p.global_position)


func conductor(f: Fighter) -> VoxelPart:
	if not eligible(f):
		return null
	var q: Dictionary = coats.get(f.get_instance_id(),{})
	if q.is_empty() or age>=q.end or not f.has_meta(TAG) or f.get_meta(TAG)!=self:
		return null
	for a: Dictionary in q.layers:
		if Layer.live(self,a):
			return a.p
	return null


func liquid(p: VoxelPart,ad: Dictionary) -> bool:
	if not is_instance_valid(p) or not eligible(p.fighter):
		return false
	var q: Dictionary = coats.get(p.fighter.get_instance_id(),{})
	if q.is_empty() or age>=q.end or not p.fighter.has_meta(TAG) or p.fighter.get_meta(TAG)!=self:
		return false
	for a: Dictionary in q.layers:
		if a.p==p and not a.cell.is_empty() and is_same(ad,a.cell.ad) and Layer.live(self,a):
			return true
	return false


func _drain(q: Dictionary,pour: bool) -> void:
	coats.erase(q.id)
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	for a: Dictionary in q.layers:
		if pour and Layer.live(self,a) and pools.size()<int(cfg.pool_n):
			var at := ground(a.p.global_position)
			if at.is_finite() and sees(at+UP*0.12,a.p.global_position):
				pools.append({"at":at,"end":age+float(cfg.pool_s),"spent":false,"lit":-1.0})
				note("poured",at)
		Layer.release(self,a)
	q.layers.clear()


func _lag(a: Dictionary,q: Dictionary,dt: float) -> bool:
	var p: VoxelPart = a.p
	var v := p.linear_velocity
	var dv := (v-(a.last as Vector3)).slide(UP).limit_length(float(cfg.step_mps))
	a.last = v
	var shaking := dv.length()>float(cfg.shed_mps) or p.angular_velocity.length()>float(cfg.wiggle_rps)
	if not q.awake:
		a.swing = Vector3.ZERO
		return shaking
	var lag: Vector3 = a.lag
	lag = (lag*exp(-float(cfg.ease)*dt)-dv*float(cfg.gain)).limit_length(float(cfg.drag_mps))
	var impulse := lag*minf(1.0,dt*float(cfg.ease))
	var left := maxf(0.0,float(cfg.total_mps)-float(q.kicks))
	impulse = impulse.limit_length(left)
	if impulse.length()>0.0001:
		p.apply_central_impulse(impulse*p.mass)
		q.kicks += impulse.length()
	a.lag = lag
	a.swing = lag*0.17
	return shaking


func attend(dt: float) -> void:
	for id: int in coats.keys():
		var q: Dictionary = coats[id]
		if not eligible(q.f) or not mobile(q.f) or is_instance_valid(q.f.holding) or not q.f.has_meta(TAG) or q.f.get_meta(TAG)!=self:
			_drain(q,false)
			continue
		var shaking := false
		for a: Dictionary in q.layers.duplicate():
			if not Layer.live(self,a):
				Layer.release(self,a)
				q.layers.erase(a)
			else:
				shaking = _lag(a,q,dt) or shaking
		if q.layers.is_empty():
			_drain(q,false)
			continue
		var still: bool = q.f.torso.linear_velocity.slide(UP).length()<float(cfg.still_mps)
		q.shake = float(q.shake)+dt if still and shaking else maxf(0.0,float(q.shake)-dt*0.56)
		if age>=q.end or q.shake>=Tuning.f("combo.alch_psychic.shake_s"):
			if age<q.end:
				note("shaken",id)
			_drain(q,true)
	for q: Dictionary in pools.duplicate():
		if age>=q.end or not ground(q.at,0.33).is_finite():
			pools.erase(q)


func spark(at: Vector3,r: float) -> void:
	for q: Dictionary in pools:
		if q.spent or at.distance_to(q.at)>r+float(cfg.pool_m) or not sees(at+UP*0.09,q.at+UP*0.09):
			continue
		q.spent = true
		q.lit = age+0.21
		for f: Fighter in others():
			if not eligible(f) or not mobile(f) or f.in_air() or flat_gap(f,q.at)>float(cfg.pool_m):
				continue
			var p := leg(f)
			if is_instance_valid(p) and sees(q.at+UP*0.08,p.global_position):
				p.apply_central_impulse(UP*p.mass*float(cfg.spark_mps))
				note("conducted",p)
				break


func _close(q: Dictionary,at: Vector3,r: float) -> bool:
	for a: Dictionary in q.layers:
		if Layer.live(self,a) and at.distance_to(a.p.global_position)<=r+0.24 and sees(at,a.p.global_position):
			return true
	return false


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if school=="light":
		for q: Dictionary in coats.values():
			if q.awake and _close(q,at,r):
				q.awake = false
				note("cleared",q.id)


func reverse_wear(at: Vector3,r: float) -> void:
	for q: Dictionary in coats.values():
		if _close(q,at,r):
			_drain(q,false)
			note("restored",q.id)
	for q: Dictionary in pools.duplicate():
		if at.distance_to(q.at)<r+float(cfg.pool_m) and sees(at+UP*0.06,q.at+UP*0.06):
			pools.erase(q)


func lasting_wear() -> bool:
	return not coats.is_empty() or not pools.is_empty()


func release_wear() -> void:
	for q: Dictionary in coats.values():
		_drain(q,false)
	pools.clear()


func details(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,11,Color("63a8c5"),Color("f2ffff"))
	for q: Dictionary in coats.values():
		for a: Dictionary in q.layers:
			if not Layer.live(self,a):
				continue
			var p: VoxelPart = a.p
			var v: Vector3 = a.swing
			for i in 7:
				var theta := TAU*i/7.0
				var u := Vector3(cos(theta),0.0,sin(theta))
				var top := p.to_global((u+UP*0.76)*p.half_ext)
				var tip := p.to_global((u-UP*0.81)*p.half_ext)+v
				Etch.line(out,top,tip,0.071,SILVER if i%2 else Color("7797ca"),0.39)
				out.append(VoxelShape.cube(tip-UP*0.018,0.079,EYE if q.awake and i%2 else SILVER,0.83))
	for q: Dictionary in pools:
		for i in 10:
			var d := flat_aim().rotated(UP,i*TAU/10.0)
			var a: Vector3 = q.at+UP*0.034
			var tip := a+d*float(cfg.pool_m)*(0.76+0.13*cos(i*3.7))
			Etch.line(out,a,tip,0.096,Etch.GOLD if q.lit>age else SILVER,0.52)
			out.append(VoxelShape.cube(tip,0.089,SILVER,0.8))
