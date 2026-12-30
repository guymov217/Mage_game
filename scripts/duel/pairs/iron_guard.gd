extends "res://scripts/duel/pairs/bench_drive.gd"
## Real empty armour spends its prop once. A heavy straight pass pays
## first. A bare shoulder takes the glancing shove. Actual iron
## alone can pull the original fitting back toward the gauntlet.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Supply := preload("res://scripts/duel/pairs/live_metal.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Ferrous := preload("res://scripts/duel/pairs/ferrous_load.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const STEEL := Color("7c97bc")
const EDGE := Color("bfedff")
const RED := Color("ff745d")
var pending := {}
var gloves := {}
var discharged := false
var glances := {}


static func stock(court_: Courtyard,from: Vector3) -> Dictionary:
	var choice := {}
	for q: Dictionary in Supply.row(court_,from,Vector3.FORWARD,true):
		if q.kind!="iron":
			continue
		if choice.is_empty():
			choice = q
		var tag := String(q.model).to_lower()
		if "armor" in tag or "armour" in tag or "gauntlet" in tag:
			return q
	return choice


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


func wake_stock() -> Dictionary:
	if spec.form=="raise" and not Slots.enough(self):
		note("full")
		return {}
	return stock(court,source.torso.global_position)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	court.hits.landed.connect(_paid)
	super()
	if not prop.is_empty():
		note("suit",prop.id)


func eligible(f: Fighter) -> bool:
	return not retired and Garden.opponent(self,f) and not blocked.has(f.get_instance_id())


func release_look() -> Dictionary:
	return {"chunks":[STEEL,INK,EDGE],"sparks":[RED,EDGE],"light":EDGE,"n":12}


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		backs = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _fire() -> void:
	var n := thrown.size()
	super()
	if n<thrown.size():
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO
		p.mat = "metal_gauntlet"


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if _owns_prop(p):
		super(p,hit,k,native)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if eligible(f):
		super(f,p,at,d,k)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.12,f.torso.global_position):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and not discharged and not f is Creature:
		var rear := at-d.normalized()*0.69
		if base.is_finite():
			rear = base+UP*0.93
		elif is_instance_valid(gate):
			rear = gate.global_position+UP*0.58
		var worn := _fitting(f)
		worn.merge({"f":f,"p":p,"rear":rear,"at":at,"until":age+0.23})
		pending[h.get_instance_id()] = worn
	return h


func _fitting(f: Fighter) -> Dictionary:
	for p: VoxelPart in f.parts:
		if not Ferrous.live(f,p):
			continue
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if ad.mat in Ferrous.Iron.METAL and not Fighter._cosmetic(ad.id) and 1 in ad.on and is_instance_valid(ad.node) and not ad.node.is_queued_for_deletion():
				return {"part":p,"fitting":ad}
	if Ferrous.Iron.iron(self,f):
		var wiz: Wizard = home.room.hand(f.slot).wizard
		var w := wiz.held_wand()
		if is_instance_valid(w) and w.holder==f and not w.freeze:
			var grip: VoxelPart = f.arm[wiz.wand_side()].fore
			if Ferrous.live(f,grip):
				return {"part":grip,"fitting":w}
	return {}


func _same_fitting(q: Dictionary) -> bool:
	var actual := _fitting(q.f)
	return not actual.is_empty() and q.part==actual.part and is_same(q.fitting,actual.fitting)


func _ready_body(f: Fighter) -> bool:
	return eligible(f) and not f.torso.freeze and not f.has_meta(&"floor_door_cast") and not Knockback.guarded(f) and not RuneTrap.has_status(f,"rooted") and not is_instance_valid(f.holding) and not is_instance_valid(f.grabbed_by)


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	var id := h.get_instance_id()
	if not pending.has(id):
		return
	var q: Dictionary = pending[id]
	pending.erase(id)
	if discharged or result.is_empty() or result.get("blocked",false) or result.get("clot",false) or result.get("cocoon",false) or result.get("stopped",false):
		return
	if h.caster_id!=source.slot or q.p!=p or q.f!=f or not _ready_body(f) or not Ferrous.live(f,p):
		return
	if not q.has("fitting"):
		# The ordinary bench strike consumes this receipt synchronously.
		# The glancing shoulder and a magnetic pull are mutually exclusive.
		if Ferrous.accepted(self,h,f,p,result) and _fitting(f).is_empty():
			glances[f.get_instance_id()] = {"part":p,"at":result.get("contact_point",h.point),"frame":Engine.get_physics_frames()}
		return
	if not _same_fitting(q) or (q.fitting is Weapon and not Ferrous.accepted(self,h,f,p,result)):
		return
	var part: VoxelPart = q.part
	if not sees(part.global_position,q.rear):
		return
	var span := float(cfg.grip_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.055 or not RuneTrap.claim_control(f,span):
		return
	q["part"] = part
	q["end"] = age+span
	q["left"] = minf(Tuning.f("combo.max_push"),minf(float(home.room.limits().dv_mps),float(cfg.pull_mps)))
	gloves[f.get_instance_id()] = q
	note("magnet",part)
	cue("brand_clang",q.at)


# Redirect a single paid recoil. The contacted side determines which way
# the empty gauntlet shoulders a rival. No second blow or extra impulse.
func pay_off_at(f: Fighter,way: Vector3,dv: float,look: Dictionary,school: String,limb: VoxelPart,point: Vector3) -> Payoff:
	var key := f.get_instance_id()
	var q: Dictionary = glances.get(key,{})
	glances.erase(key)
	if not discharged and not f is Creature and _ready_body(f):
		var edge := Tuning.f("knockback.hit_down_dv")*Tuning.f("knockback.tier_edge_k")
		dv = minf(dv,edge/maxf(1.0,Tuning.f("knockback.gain_hit")))
		if not q.is_empty() and q.frame==Engine.get_physics_frames() and q.part==limb and point.is_equal_approx(q.at):
			var side := way.cross(UP).normalized()
			var offset := (point-f.torso.global_position).dot(side)
			var shoulder := (way-side*(0.66 if offset>=0.0 else -0.66)).normalized()
			if not side.is_zero_approx() and sees(f.torso.global_position,f.torso.global_position+shoulder*0.38):
				note("shoulder",limb.get_instance_id())
				note("redirect",[way,shoulder,point])
				way = shoulder
				Ferrous.spray(self,point,way,false)
	return super(f,way,dv,look,school,limb,point)


func _tug(q: Dictionary,dt: float) -> bool:
	if age>=q.end or not _ready_body(q.f) or not is_instance_valid(q.part) or not _same_fitting(q) or not sees(q.part.global_position,q.rear):
		return false
	var p: VoxelPart = q.part
	var d: Vector3 = (q.rear-p.global_position).slide(UP)
	if d.length()<0.09:
		return false
	var k := clampf(sqrt(spec.power*Tuning.f("combo.payload_share")),0.27,1.0)
	var dv := (d*4.6-p.linear_velocity.slide(UP)).limit_length(float(cfg.grip_a)*dt*k).limit_length(maxf(0.0,float(q.left)))
	p.apply_central_impulse(p.mass*dv*clampf(home.room.yields(q.f),0.0,1.0))
	q.left = maxf(0.0,float(q.left)-dv.length())
	return true


func tick_extra(dt: float) -> void:
	glances.clear()
	for id: int in pending.keys():
		if age>=pending[id].until:
			pending.erase(id)
	for id: int in gloves.keys():
		if not _tug(gloves[id],dt):
			gloves.erase(id)


func spark(at: Vector3,r: float) -> void:
	if retired or discharged:
		return
	var points := _points()
	for q: Dictionary in gloves.values()+pending.values():
		points.append(q.rear)
		points.append(q.at)
		if is_instance_valid(q.get("part")):
			points.append(q.part.global_position)
	for a: Vector3 in points:
		if a.distance_to(at)<r+0.37 and sees(at,a):
			discharged = true
			pending.clear()
			gloves.clear()
			note("discharged",a)
			cue("brand_clang",a)
			return


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or energy<=0.0:
		return
	if school=="lightning":
		spark(at,r)
	elif school=="necromancy":
		for q: Dictionary in gloves.values():
			if at.distance_to(q.rear)<r+0.35 and sees(at,q.rear):
				note("seized",q.rear)
				retire()
				return
		for a: Vector3 in _points():
			if at.distance_to(a)<r+0.34 and sees(at,a):
				super(school,at,r,energy,origin)
				return


func ongoing() -> bool:
	return not pending.is_empty() or not gloves.is_empty()


func finish_extra() -> void:
	glances.clear()
	gloves.clear()
	pending.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_paid):
		court.hits.landed.disconnect(_paid)


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	var helmet := a+UP*0.31*k
	var visor := STEEL if discharged else RED
	Ink.line(out,helmet-s*0.17*k,helmet+s*0.17*k,0.153*k,STEEL)
	Ink.line(out,helmet-s*0.125*k+UP*0.041,helmet+s*0.125*k+UP*0.041,0.051*k,visor,1.08)
	for i in 2:
		var side := s*(i-0.5)*k
		var fist := a+side*0.85+UP*0.12*sin(t*6.8+i*PI)*k
		Ink.line(out,a+UP*0.134*k+side*0.46,fist,0.134*k,STEEL,0.58)
		Ink.line(out,a+side*0.34,a+side*0.45-UP*0.24*k,0.126*k,INK)
		for j in 3:
			out.append(VoxelShape.cube(fist+side*(j-1)*0.155,0.093*k,EDGE,0.92))
	for i in 3:
		Ink.line(out,a-s*0.18*k+UP*i*0.093*k,a+s*0.18*k+UP*i*0.093*k,0.093*k,BRASS if i==1 else STEEL)


func detail(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,1,Color("62738e"),Color("c3fcff"))
	for q: Dictionary in gloves.values():
		if is_instance_valid(q.part):
			var a: Vector3 = q.rear
			Ink.line(out,a,q.part.global_position,0.049,EDGE,1.12)
			for i in 4:
				out.append(VoxelShape.cube(a+UP*(i-1.5)*0.086,0.11,RED if i==3 else STEEL,1.03))
