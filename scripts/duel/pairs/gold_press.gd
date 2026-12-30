extends "res://scripts/duel/pairs/transmute_cast.gd"
## The bead and the press have separate contact receipts and one budget.
## Squeezing a gold fitting can crack a bone, never advance a stage.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Leaf := preload("res://scripts/duel/pairs/gold_inlay.gd")
const AMBER := Color("ffaf2f")
const HOT := Color("fff3b3")
var receipts := {}
var presses := {}
var closures := {}


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(p) or not eligible(f):
		return false
	if spec.form=="beam" and presses.has(f.get_instance_id()):
		var worn: Dictionary = presses[f.get_instance_id()]
		if _through(worn,p,at) and age>=float(worn.ready):
			worn["pulse"] = p.to_local(at)
		return false
	var cell := Plate.pick(f,p,at,float(cfg.plate_m)*f.S,false)
	if not super(f,p,at,d,k,frozen):
		return false
	if not stamps.is_empty() and stamps.back().p==p:
		var q: Dictionary = stamps.back()
		q.cell = cell
		q["settled"] = f is Creature
		if not f is Creature:
			q.due = age+0.24
			receipts[f.get_instance_id()] = q
		if not court.hits.landed.is_connected(_receipt):
			court.hits.landed.connect(_receipt)
	return true


func _received(res: Dictionary) -> bool:
	return not res.is_empty() and not res.get("clot",false) and not res.get("stone",false) and not res.get("cocoon",false) and (not res.get("blocked",false) or res.get("armor",false))


func _receipt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not home.live() or not is_instance_valid(f) or not is_instance_valid(p) or not Garden.still_opposed(source,f):
		return
	var id := f.get_instance_id()
	if h.get_meta(&"transmute_owner",0)==get_instance_id():
		var q: Dictionary = receipts.get(id,{})
		if not q.is_empty() and q.f==f and q.p==p:
			receipts.erase(id)
			q.settled = _received(res)
			q.due = age
		return
	if closures.has(h):
		var done: Dictionary = closures[h]
		closures.erase(h)
		if done.f==f and done.p==p and presses.has(id) and _live(presses[id]) and not presses[id].grounded and _received(res) and not res.get("blocked",false) and not res.get("stopped",false) and not res.get("cloth_only",false) and float(res.get("dmg",0.0))>0.0:
			_crack_once(f,p,done)
		return
	# Only an independently landed arc can squeeze an existing fitting.
	# No reaction to a nearby floor touch or our own follow-up blow.
	if h.has_meta(&"gold_under") or h.school!="lightning" or h.kind!="burn" or h.caster_id<0 or h.caster_id==f.slot or SpellHits.teammate(h.caster_id,f) or not _received(res):
		return
	var worn: Dictionary = presses.get(id,{})
	if not worn.is_empty() and age>=float(worn.ready) and _through(worn,p,h.point):
		worn["pulse"] = p.to_local(h.point)


func _crack_once(f: Fighter,p: VoxelPart,done: Dictionary) -> void:
	if spec.form=="rune" or f is Creature or not f.alive or p.missing or p.severed or p.fighter!=f or p.fracture>0:
		return
	if p==f.head:
		if f.skull_cracked or f.skull_fracture>0:
			return
		f.skull_cracked = true
		f.skull_fracture = 1
	f._fracture(p,done.lp,done.j,{},1)
	note("crack",p)


func _live(q: Dictionary) -> bool:
	return not retired and age<float(q.end) and Leaf.valid(self,q) and Garden.still_opposed(source,q.f) and Leaf.spot(q).is_finite()


func inside_gold(f: Fighter,p: VoxelPart,ad: Dictionary) -> bool:
	if retired or not is_instance_valid(f) or not presses.has(f.get_instance_id()):
		return false
	var q: Dictionary = presses[f.get_instance_id()]
	return _live(q) and not q.grounded and q.p==p and not q.cell.is_empty() and is_same(ad,q.cell.ad)


# The crushing fitting can only pass through itself. Every other
# covering layer and all foreign mounts retain their normal armour.
func outside_gold(f: Fighter,p: VoxelPart,near: Array) -> Array:
	if near.is_empty() or not inside_gold(f,p,near[0][0]):
		return near
	var fitted: Dictionary = near[0][0]
	return near.filter(func(row: Array):return not is_same(row[0],fitted))


func _through(q: Dictionary,p: VoxelPart,at: Vector3) -> bool:
	return _live(q) and not q.grounded and Leaf.covers(q,p,at,float(cfg.follow_m)*q.f.S)


func gilt_fitting(f: Fighter,p: VoxelPart,at: Vector3) -> bool:
	var q: Dictionary = presses.get(f.get_instance_id(),{})
	return not q.is_empty() and q.f==f and _through(q,p,at)


func dress(stamp: Dictionary) -> void:
	var f: Fighter = stamp.f
	var p: VoxelPart = stamp.p
	if not stamp.settled or not Garden.still_opposed(source,f) or presses.has(f.get_instance_id()):
		return
	var at := p.to_global(stamp.lp)
	var radius := float(cfg.plate_m)*f.S
	var q := Leaf.bind(self,f,p,at,stamp.cell,true,radius)
	var worn := not q.is_empty()
	if not worn:
		# No foreign lease, replacement gear or invented bracelet on a
		# bare creature. Its actual entry still takes the short charge.
		q = {"f":f,"p":p,"lp":stamp.lp}
	q["born"] = age
	q["end"] = age+float(cfg.wear_s)
	q["k"] = stamp.k
	q["ready"] = age
	q["grounded"] = bool(stamp.get("grounded",false))
	q["depth"] = 0
	q["closing"] = -1.0
	if worn:
		presses[f.get_instance_id()] = q
		note("fitting",p)
	if q.grounded:
		return
	var span := control(f,float(cfg.limp_s)*clampf(float(stamp.k),0.6,1.0))
	if span>0.0:
		f.stagger = maxf(f.stagger,span)
		note("limp",f.get_instance_id())
	if worn:
		_pinch(q,at,false)
	else:
		splash(at,UP,8,2.61,0.052,[HOT,AMBER],0.51)
		note("bare",p)


func _pinch(q: Dictionary,at: Vector3,later: bool) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not _live(q) or not eligible(f) or q.grounded or age<float(q.ready):
		return
	var share := float(cfg.press_k)*Tuning.f("combo.payload_share")*float(q.k)
	if later:
		share *= Tuning.f("combo.gilding.repinch_share")
	var d := at.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	var h := blow(f,p,at,d,minf(left_for(f),budget*share),"alchemy","blunt")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"gold_under",get_instance_id())
	h.charge_e = 0.33*share
	eats(h,float(cfg.pit_m)*sqrt(share))
	closures[h] = {"f":f,"p":p,"lp":p.to_local(h.point),"j":h.momentum(),"end":age+0.34}
	q.depth += 1
	q.ready = age+float(cfg.cool_s)
	q.closing = age
	cue("brand_clang",at)
	splash(at,-d,11,2.94,0.056,[AMBER,HOT,Etch.GOLD],0.59)
	note("repinch" if later else "pinch",p)


func _off(id: int) -> void:
	var q: Dictionary = presses[id]
	presses.erase(id)
	Leaf.release(self,q)
	note("released",id)


func travel(_dt: float) -> void:
	for h: HitEvent in closures.keys():
		if age>float(closures[h].end):
			closures.erase(h)
	for id: int in receipts.keys():
		if receipts[id] not in stamps:
			receipts.erase(id)
	for id: int in presses.keys():
		var q: Dictionary = presses[id]
		if not _live(q):
			_off(id)
		elif q.has("pulse"):
			# The same mounted point follows the limb between contact and the next physics step.
			var at: Vector3 = q.p.to_global(q.pulse)
			q.erase("pulse")
			if _through(q,q.p,at):
				_pinch(q,at,true)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="earth":
		return
	for q: Dictionary in stamps+presses.values():
		if is_instance_valid(q.p) and at.distance_to(q.p.global_position)<=r+0.32 and sees(at,q.p.global_position):
			q["grounded"] = true
			q.erase("pulse")
			note("grounded",at)


func counter(at: Vector3,r: float) -> void:
	for id: int in presses.keys():
		var q: Dictionary = presses[id]
		if not _live(q) or at.distance_to(q.p.global_position)<=r+0.31:
			_off(id)


func extra() -> bool:
	return not presses.is_empty() or not closures.is_empty()


func clear_all() -> void:
	for id: int in presses.keys():
		_off(id)
	receipts.clear()
	closures.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_receipt):
		court.hits.landed.disconnect(_receipt)


func details(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("e78142"),Color("ffffa7"),3)
	for q: Dictionary in presses.values():
		if not _live(q):
			continue
		var p: VoxelPart = q.p
		var t := clampf((age-float(q.closing))/float(cfg.charge_s),0.0,1.0)
		var closing_factor := 1.0-0.046*minf(4.0,float(q.depth))
		var radius := lerpf(1.17,closing_factor,smoothstep(0.0,0.61,t))
		var stride := maxi(1,ceili(q.live.size()/89.0))
		var n := 0
		for i: int in q.live:
			n += 1
			if n%stride!=0 or not Leaf.attached(q,i):
				continue
			var lp: Vector3 = q.live[i]
			var at := p.to_global(lp*radius+lp.normalized()*0.033)
			out.append(VoxelShape.cube(at,0.063,HOT if t<0.43 else AMBER,0.34 if q.grounded else 0.71))
		var centre := p.global_position
		for i in 6:
			var side := p.global_basis*Vector3.RIGHT.rotated(UP,TAU*i/6.0)
			var tip := centre+side*(p.half_ext.length()*0.71*radius)
			var edge := (p.global_basis*UP)*(0.09+0.05*(1.0-t))
			Etch.line(out,tip-edge,tip+edge,0.059,Etch.GOLD,0.8)
			if not q.grounded:
				Etch.line(out,tip+edge,tip+edge*1.67-side*0.061,0.041,HOT,1.14)
