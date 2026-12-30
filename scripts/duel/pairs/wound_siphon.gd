extends "res://scripts/duel/pairs/door_cast.gd"
## Only blood actually lost can emerge through the entry. A closed
## or interrupted wound never feeds the wet floor network.
const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
const Pool := preload("res://scripts/duel/pairs/redwater_pool.gd")
const Vein := preload("res://scripts/duel/pairs/vein_door_art.gd")
const FINGER := &"blood_finger"
var ledger: Node
var pool: Pool
var outlet := Vector3.INF
var links := {}
var pending := {}
var sent := 0.0
var poured := 0
var last_drop := -1.0
var slide_once := {}


func start() -> void:
	pool = Pool.new(self,float(cfg.spread_mps))
	ledger = Ledger.ensure(home)
	var spot := ground(ev.tip+flat_aim()*float(cfg.entry_m))
	if spot.is_finite() and sees(ev.tip,spot+UP*0.29):
		outlet = spot
	court.hits.landed.connect(_landed_cut)
	super()


func release_look() -> Dictionary:
	return {"chunks":Vein.RED,"sparks":[Lip.JADE,Vein.RED[3]],"light":Lip.JADE,"n":13}


func exit_vector(_at: Vector3) -> Vector3:
	var high := 0.39 if spec.form=="rune" else float(cfg.height_m)
	return -flat_aim().rotated(UP,-float(cfg.angle_rad))*float(cfg.offset_m)+UP*high


func unfold(q: Dictionary) -> void:
	q.end = age+(float(cfg.post_s) if spec.form in ["wall","raise"] else float(cfg.span_s))
	note("opened",q.exit)


func _reachable(q: Dictionary,p: VoxelPart) -> bool:
	if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
		return false
	var d: Vector3 = p.global_position-q.exit
	return d.length()<=float(cfg.range_m) and d.normalized().dot(q.dir)>0.14 and sees(q.exit,p.global_position)


func _available(p: VoxelPart) -> bool:
	if not Suture._open(p) or p.stone or SpellHits.cauterized(p):
		return false
	for key: StringName in [&"chilblain_hold",&"deep_bruise",&"scented_cut",&"cocoon_dry",&"rime_stump",&"ord_blood_paint"]:
		if p.has_meta(key):
			return false
	return float(p.get_meta(&"razor_wet_until",-1.0))<=VoxelPart.clock()


func _link(q: Dictionary,f: Fighter,p: VoxelPart,own_hit: HitEvent=null) -> void:
	if not outlet.is_finite() or not _available(p) or p.has_meta(FINGER) or not _reachable(q,p) or p.fighter!=f:
		return
	var span := Tuning.f("combo.space_blood.draw_s")*Tuning.f("combo.payload_share")
	links[p.get_instance_id()] = {"p":p,"f":f,"gate":q,"end":minf(age+span,q.end),"cap":p.bleed+p.artery,
		"order":int(p.get_meta(&"life_cut_order",0)),"serial":int(f.get_meta(&"life_cut_serial",0)),"own_hit":own_hit}
	p.set_meta(FINGER,self)
	note("drain",p.get_instance_id())


func _press(q: Dictionary,f: Fighter) -> void:
	if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
		return
	var exit: Vector3 = q.exit
	var wounds := []
	var shins := RuneTrap.shins_of(f) if spec.form=="rune" and not f is Creature else []
	for part: VoxelPart in Suture.wounds(f):
		if (shins.is_empty() or part in shins) and _reachable(q,part) and _available(part) and not part.has_meta(FINGER):
			wounds.append(part)
	var p: VoxelPart
	if not wounds.is_empty():
		p = wounds.front()
	elif f is Creature:
		p = brushes(f,exit,float(cfg.range_m))
	else:
		p = leg(f) if spec.form=="rune" else f.torso
	if not _reachable(q,p) or p.fighter!=f:
		return
	var at := skin_at(f,exit) if f is Creature else p.global_position
	var d := exit.direction_to(at)
	if not sees(exit,at) or Mouth.guarded(self,f,q.gate,at,"space"):
		return
	var impulse := budget*float(cfg.hit_k)*float(q.k)
	# Concentrate the first Ray edge on intact cloth. Existing wounds still use the lighter pull.
	if spec.form=="beam" and wounds.is_empty() and not f is Creature:
		impulse = minf(budget*0.70,impulse*1.62)
	var h := blow(f,p,at,d,impulse,"space","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"exit_point",exit)
	h.set_meta(&"depth_k",float(Tuning.arr("blades.cut_depth_cm")[0])*0.1)
	h.set_meta(&"siphon_id",get_instance_id())
	SpellHits.set_edge(h,d.cross(UP).normalized()*0.13)
	var scale := clampf(sqrt(spec.power*float(q.k)),0.61,1.12)
	pay_off(f,d.slide(UP).normalized(),float(cfg.push_mps)*scale,Vein.Ink.pay(false),"space")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if f is Creature and (f.boss or f.reactor().guarded()):
		return
	if wounds.is_empty():
		pending[f.get_instance_id()] = {"h":h,"gate":q,"p":p,"end":age+0.22}
	else:
		var limit := 3 if spec.form=="burst" else 1
		for i: int in mini(limit,wounds.size()):
			_link(q,f,wounds[i],h if wounds[i]==p else null)


func _landed_cut(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or h.get_meta(&"siphon_id",0)!=get_instance_id() or not is_instance_valid(f):
		return
	# The paid strike can itself open the next cut. Only that precise
	# event may advance the stamp on a pre-existing wound.
	if is_instance_valid(p):
		var a: Dictionary = links.get(p.get_instance_id(),{})
		if not a.is_empty() and a.own_hit==h and a.f==f:
			var stamp := int(p.get_meta(&"life_cut_order",0))
			if stamp==int(a.serial)+1 and Tissue.tissue(res,p):
				a.order = stamp
			a.own_hit = null
	var request: Dictionary = pending.get(f.get_instance_id(),{})
	if request.is_empty() or request.h!=h or request.p!=p:
		return
	pending.erase(f.get_instance_id())
	if not eligible(f) or not is_instance_valid(p) or not Tissue.tissue(res,p) or SpellHits.cauterized(p) or request.gate not in fields:
		return
	if not f is Creature and not Suture._open(p):
		p.bleed += float(cfg.nick)*minf(1.0,spec.power)
		p.add_drip(p.to_local(h.point))
	note("nick",p.get_instance_id())
	_link(request.gate,f,p)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read:
		for f: Fighter in others():
			_press(q,f)


func drain_open() -> bool:
	return not retired and not is_queued_for_deletion() and is_instance_valid(source) and source.alive and outlet.is_finite() and sent<float(cfg.store_cap)


func _open_cut(a: Dictionary) -> bool:
	if not drain_open() or not is_instance_valid(a.f) or not eligible(a.f) or not is_instance_valid(a.p) or not _available(a.p):
		return false
	if int(a.p.get_meta(&"life_cut_order",0))!=int(a.order):
		return false
	if not a.p.has_meta(FINGER) or a.p.get_meta(FINGER)!=self or a.p.fighter!=a.f or age>=float(a.end) or a.gate not in fields:
		return false
	return flat_gap(a.f,a.gate.at)<=float(a.gate.r)+0.21 and _reachable(a.gate,a.p)


func _release(id: int) -> void:
	var a: Dictionary = links[id]
	if is_instance_valid(a.p) and a.p.has_meta(FINGER) and a.p.get_meta(FINGER)==self:
		a.p.remove_meta(FINGER)
	links.erase(id)


## Same mutually exclusive limb hook and claim settlement as Blood Bank.
## Payment is limited by observed net loss after all the usual modifiers.
func vein_flow(p: VoxelPart,pb: float,pa: float,dt: float) -> float:
	var a: Dictionary = links.get(p.get_instance_id(),{})
	if a.is_empty() or not _open_cut(a):
		return 0.0
	var base := minf(pb+pa,float(a.cap))
	var gain := maxf(0.0,minf(Tuning.f("blades.wound_bleed_cap")-pb-pa,base*(Tuning.f("blades.serrated_bleed_mult")-1.0)))
	var f: Fighter = a.f
	ledger.claim(self,f,f.blood_lost(base+gain,dt))
	return gain


func deposit(drop: float) -> float:
	if drop<=0.0 or not drain_open() or pool.cells.size()>=pool.cap or pool._blocked(Pool.key_of(outlet)):
		return 0.0
	var floor_here := ground(outlet+UP*0.06,0.35)
	if not floor_here.is_finite() or floor_here.distance_to(outlet)>0.14:
		return 0.0
	var accepted := minf(drop,float(cfg.store_cap)-sent)
	sent += accepted
	var stage := clampi(1+floori(sqrt(sent)*float(cfg.flow_scale)),1,7)
	if stage>poured:
		pool.splash(outlet,float(cfg.pool_m)*float(stage)/7.0)
		poured = stage
		note("poured",sent)
	last_drop = age
	return accepted


func after(dt: float) -> void:
	for id: int in pending.keys():
		if age>=float(pending[id].end):
			pending.erase(id)
	for id: int in links.keys():
		if not _open_cut(links[id]):
			_release(id)
	pool.advance(dt)


func closed(q: Dictionary) -> void:
	for id: int in links.keys():
		if links[id].gate==q:
			_release(id)
	for id: int in pending.keys():
		if pending[id].gate==q:
			pending.erase(id)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="life" or retired:
		return
	for id: int in links.keys():
		var p: VoxelPart = links[id].p
		if is_instance_valid(p) and p.global_position.distance_to(at)<=r+0.34 and sees(at,p.global_position):
			_release(id)
			note("sealed_wound",id)


func wet_boots(f: Fighter) -> void:
	var p := leg(f)
	if is_instance_valid(p) and not p.missing and not p.severed:
		ClothLayer.soak(f,p,p.global_position,float(cfg.soak))
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(p,maxf(0.0,float(cfg.soak)-float(Matter.current.read(p).wet)))
	var id := f.get_instance_id()
	if slide_once.has(id) or not eligible(f) or not mobile(f):
		return
	var v := f.torso.linear_velocity.slide(UP)
	if v.length()<float(cfg.skid_mps) or control(f,float(cfg.slip_s))<=0.0:
		return
	slide_once[id] = true
	var speed := minf(float(cfg.skate_mps),v.length()*0.38)
	Knockback.push_only(f,speed*Knockback.body_mass(f),v.normalized(),p.global_position if is_instance_valid(p) else f.torso.global_position,"water")
	note("skid",id)


func wet_at(at: Vector3) -> bool:
	return not retired and pool!=null and pool.has(at)


func conduct(at: Vector3,r: float,seat: int) -> void:
	if not retired:
		pool.charge(at,r,seat)


func flame(at: Vector3,r: float) -> void:
	if not retired:
		pool.dry(at,r)


func cold(at: Vector3,r: float) -> void:
	if not retired:
		pool.freeze(at,r)


func busy() -> bool:
	return super() or not links.is_empty() or not pending.is_empty() or (pool!=null and not pool.empty())


func retire() -> void:
	for id: int in links.keys():
		_release(id)
	pending.clear()
	if pool!=null:
		pool.clear()
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("ffb4a8"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	for q: Dictionary in fields:
		Lip.lip(out,q.exit,q.dir,0.35,t,0.84)
	for a: Dictionary in links.values():
		if is_instance_valid(a.p):
			Vein.drops(out,a.p.global_position,a.gate.exit,t,0.078)
	if outlet.is_finite() and (not fields.is_empty() or not marks.is_empty()):
		Lip.lip(out,outlet+UP*0.93,-UP,0.31,t,0.98)
	if age<last_drop+0.27:
		Vein.drops(out,outlet+UP*0.92,outlet,t,0.126)
	for k: Vector2i in pool.cells:
		Vein.stain(out,pool.place(k),pool.arc.has(k),t)
