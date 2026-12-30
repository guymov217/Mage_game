extends "res://scripts/duel/pairs/bench_drive.gd"
## Choose once at release. The blood on the floor is actual settled
## loss. A victim's earlier wound has to predate the new impact.
const Supply := preload("res://scripts/duel/pairs/risen_supply.gd")
const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Sutures := preload("res://scripts/duel/pairs/life_suture.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const HEALED := &"ord_fresh_closure"
const DYE := Color("bd123e")
const GLEAM := Color("ff6d70")
const GORE := Color("661532")
var raised := []
var volley := []
var sealed := {}
var spouts := []


func raise() -> void:
	# One chosen liquid or prop supplies a repeat site. It is not a
	# living follower and must not evict another caster-owned summon.
	base = spot_ahead()
	if base.is_finite():
		lasting = true
		cue("chunk_rise",base)
		note("post",base)


func wake_stock() -> Dictionary:
	Ledger.ensure(home)
	var origin := source.torso.global_position
	var item := Supply.nearest(home,origin)
	return Stock.nearest(court,origin,false) if item.is_empty() else item


func _lift(item: Dictionary) -> bool:
	var bank: Node = home.get_node_or_null("PairedBlood")
	if not is_instance_valid(bank) or not item.has("ord_red_pool"):
		return false
	for i: int in bank.pool_marks.size():
		var mark: Dictionary = bank.pool_marks[i]
		if is_same(item.ord_red_pool,mark) and float(mark.v)>0.00001 and bank.age<float(mark.end):
			bank.pool_marks.remove_at(i)
			item.id = cast_id
			raised.append(item)
			note("pool",raised.size())
			return true
	return false


func take_pool(item: Dictionary) -> bool:
	if not _lift(item):
		return false
	if spec.form in ["burst","nova"]:
		var origin := source.torso.global_position
		for rest_mark: Dictionary in Supply.stock(home,origin):
			if rest_mark.distance<=float(cfg.burst_m if spec.form=="burst" else cfg.nova_m):
				_lift(rest_mark)
	return true


func release_look() -> Dictionary:
	return {"chunks":[GORE,DYE],"light":DYE,"sparks":[GLEAM],"shape":"drop","n":9}


func bolt() -> void:
	if raised.is_empty():
		super()
		return
	var a: Vector3 = prop.at+UP*0.29
	var dir := a.direction_to(ev.lock_point)
	_charge(a,ev.aim_dir if dir.is_zero_approx() else dir,1.0)


func _scatter(cone: bool) -> void:
	if raised.is_empty():
		super(cone)
		return
	var eye := source.torso.global_position
	var targets := near(eye,float(cfg.burst_m if cone else cfg.nova_m))
	for q: Dictionary in raised:
		var a: Vector3 = q.at+UP*0.29
		var best := INF
		var dir := UP
		for victim: Array in targets:
			var f: Fighter = victim[0]
			if not Garden.opponent(self,f):
				continue
			var b: Vector3 = victim[2].global_position
			if cone and flat_aim().dot(eye.direction_to(b).slide(UP).normalized())<cos(deg_to_rad(float(cfg.burst_deg))):
				continue
			if a.distance_to(b)<best and sees(a,b):
				dir = a.direction_to(b)
				best = a.distance_to(b)
		volley.append({"from":a,"dir":dir,"k":float(q.k)/float(prop.k),"go":age+float(cfg.wind_s)})
	if not volley.is_empty():
		wake = volley.pop_front()


func _fire() -> void:
	var n := thrown.size()
	super()
	for q: Dictionary in volley:
		wake = q
		super()
	volley.clear()
	for i in range(n,thrown.size()):
		var p: SolidPieces.Piece = thrown[i]
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO
		if not raised.is_empty():
			p.wet = Tuning.f("combo.payload_share")
	note("darts",thrown.size()-n)


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if _owns_prop(p):
		super(p,hit,k,native)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if Garden.opponent(self,f):
		super(f,p,at,d,k)


func _viable(f: Fighter,p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.missing and not p.severed and p.fighter==f and not SpellHits.cauterized(p) and not p.has_meta(&"rime_stump") and not p.has_meta(&"cocoon_dry") and not p.has_meta(&"chilblain_hold") and not p.has_meta(&"blood_finger")


func _old_cuts(f: Fighter) -> Array:
	var cuts := []
	for p: VoxelPart in f.parts:
		if not _viable(f,p):
			continue
		var flow := p.bleed+p.artery
		if flow>0.0:
			cuts.append({"p":p,"open":true,"amount":flow})
		elif p.has_meta(HEALED):
			var past: Dictionary = p.get_meta(HEALED)
			if VoxelPart.clock()-float(past.when)<Tuning.f("combo.reopen_window_s"):
				cuts.append({"p":p,"open":false,"amount":float(past.amount),"past":past})
	return cuts


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var cuts := _old_cuts(f)
	var h := super(f,p,at,d,J,school,kind,heat)
	if h==null or cuts.is_empty():
		return h
	if f is Creature:
		if not f.reactor().guarded() and home.room.yields(f)>0.0:
			_split(f,cuts)
		return h
	h.set_meta(&"ord_risen",{"id":get_instance_id(),"target":f.get_instance_id(),"limb":p.get_instance_id(),"cuts":cuts})
	if not court.hits.landed.is_connected(_receipt):
		court.hits.landed.connect(_receipt)
	return h


func _receipt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not h.has_meta(&"ord_risen") or not is_instance_valid(f) or not is_instance_valid(p):
		return
	var entry: Dictionary = h.get_meta(&"ord_risen")
	if entry.id!=get_instance_id() or entry.target!=f.get_instance_id() or entry.limb!=p.get_instance_id():
		return
	h.remove_meta(&"ord_risen")
	if not res.is_empty() and not res.get("blocked",false) and not res.get("clot",false) and not res.get("cocoon",false):
		_split(f,entry.cuts)


func _split(f: Fighter,cuts: Array) -> void:
	if not Garden.opponent(self,f) or sealed.has(f.get_instance_id()):
		return
	for q: Dictionary in cuts:
		if not is_instance_valid(q.p) or not _viable(f,q.p):
			continue
		var p: VoxelPart = q.p
		var cap := maxf(0.0,Tuning.f("blades.wound_bleed_cap")-p.bleed-p.artery)
		var more := 0.0
		if q.open:
			if p.bleed+p.artery<=0.0:
				continue
			more = minf(cap,minf(float(q.amount),p.bleed+p.artery)*(Tuning.f("blades.serrated_bleed_mult")-1.0))
		elif p.has_meta(HEALED) and is_same(p.get_meta(HEALED),q.past) and VoxelPart.clock()-float(q.past.when)<Tuning.f("combo.reopen_window_s"):
			more = minf(cap,maxf(float(q.amount),0.23)*Tuning.f("combo.payload_share"))
			p.remove_meta(HEALED)
		if more<=0.0:
			continue
		p.bleed += more
		spouts.append({"p":p,"f":f,"born":age})
		var key := "torn" if q.open else "reopened"
		note(key,int(told.get(key,0))+1)
		cue("splinter_burst",p.global_position)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school!="life":
		super(school,at,r,energy,from)
		return
	for f: Fighter in others():
		if not Garden.opponent(self,f):
			continue
		var p := brushes(f,at,r+0.21)
		if p!=null and sees(at,p.global_position):
			sealed[f.get_instance_id()] = true
	for q: Dictionary in spouts.duplicate():
		if not is_instance_valid(q.f) or not is_instance_valid(q.p):
			spouts.erase(q)
			continue
		if sealed.has(q.f.get_instance_id()) and _viable(q.f,q.p) and Sutures.close(q.p):
			note("bound",q.f.get_instance_id())
			spouts.erase(q)


func tick_extra(_dt: float) -> void:
	spouts = spouts.filter(func(q):return age-float(q.born)<float(cfg.bloom_s) and is_instance_valid(q.p) and is_instance_valid(q.f) and q.p.bleed+q.p.artery>0.0)


func ongoing() -> bool:
	return not spouts.is_empty()


func finish_extra() -> void:
	volley.clear()
	spouts.clear()
	raised.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_receipt):
		court.hits.landed.disconnect(_receipt)


func _break(at: Vector3,d: Vector3) -> void:
	if raised.is_empty():
		super(at,d)
	else:
		splash(at,d,11,2.45,0.065,[GLEAM,DYE,GORE],0.69)
		cue("rain_blown",at)


func _flight() -> Callable:
	return super() if raised.is_empty() else _dart


func _dart(t: float,_speed: float) -> Array:
	var out := []
	for i in 9:
		var u := float(i)/9.0
		var a := Vector3.BACK*(u-0.43)*0.71
		out.append(VoxelShape.cube(a,0.049+sin(u*PI)*0.109,GLEAM if i<3 else DYE,0.78))
		if i>=4:
			for n: int in [-1,1]:
				var s := 0.063+u*0.061
				var offset := Vector3.RIGHT.rotated(Vector3.BACK,t*9.4 if not rest else 0.0)*s*n
				out.append(VoxelShape.cube(a+offset,0.073,GORE,0.43))
	return out


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	if raised.is_empty():
		super(out,a,s,k,t)
		return
	for i in 7:
		var u := float(i)/6.0
		var off := s*0.063*sin(t*7.5+u*PI)*k
		out.append(VoxelShape.cube(a+off+UP*(u-0.34)*0.41*k,(0.146-0.073*u)*k,GLEAM if i==6 else DYE,0.72))


func detail(out: Array) -> void:
	var side := flat_aim().cross(UP)
	var t := 0.0 if rest else age
	if age<0.42:
		for q: Dictionary in raised:
			var u := clampf(age/0.31,0.0,1.0)
			var tip: Vector3 = q.at+UP*(0.61*u)
			Ink.line(out,q.at+UP*(0.38*u),tip,0.112,DYE,0.91)
	if is_instance_valid(gate):
		for i in 14:
			var off := side*float(cfg.wall_half_m)*(float(i)/6.5-1.0)
			var toe := gate.global_position+off+UP*0.051
			var top := toe+UP*(float(cfg.wall_height_m)-0.097+sin(t*5.13+i*1.27)*0.113)
			for sign_: int in [-1,1]:
				var d := flat_aim()*float(cfg.wall_depth_m)*0.53*sign_
				Ink.line(out,toe+d,top+d,0.131,DYE if i%2 else GORE,0.61)
				out.append(VoxelShape.cube(top+d,0.123,GLEAM,0.94))
	for q: Dictionary in spouts:
		if not is_instance_valid(q.p):
			continue
		var u := clampf((age-float(q.born))/float(cfg.bloom_s),0.0,1.0)
		var a: Vector3 = q.p.global_position
		for i in 4:
			var dir := side.rotated(UP,i*2.39)
			var b := a+dir*u*0.42+UP*(u*0.48-u*u*0.83)
			Ink.line(out,b,b+dir*0.132,0.061*(1.0-u*0.74),GLEAM if i==2 else DYE,0.91)
