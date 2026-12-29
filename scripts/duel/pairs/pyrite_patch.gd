extends RefCounted
## A transmutation owns the original part or plate. Its mirror neighbours
## are drawing points only, never additional surfaces or conductors.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const KEY := &"ord_fools_gold"
const BRASS := Color("c6b14a")
const EDGE := Color("fff09b")
const ORE := Color("a0963c")
const GLASS := Color("e5b0fa")
const FIRE := [Color("ff9c35"), Color("ffd766"), Color("fff7ca")]
const UP := Vector3.UP
var actor: Node
var claims := []


func bind(c: Node) -> void:
	actor = c
	c.court.hits.landed.connect(_strike)


func _live(q: Dictionary) -> bool:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f:
		return false
	if not q.p.has_meta(KEY) or q.p.get_meta(KEY)!=actor:
		return false
	return q.gear.is_empty() or Forge.live(actor,q.gear)


func attach(f: Fighter,p: VoxelPart,at: Vector3,whole: bool,first: Dictionary) -> void:
	if actor.retired or not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	for key: StringName in [KEY,&"ord_charcoal",&"kiln_skin",&"ord_glass_plate",&"ord_steel_stitch",&"ord_calcified"]:
		if p.has_meta(key):
			return
	var lease := Forge.pick(f,p,at,float(actor.cfg.plate_m)*f.S,false)
	if first.is_empty()!=lease.is_empty() or not first.is_empty() and (not Forge.attached(first) or not is_same(first.ad,lease.ad)):
		actor.note("replaced",p)
		return
	var cells := {}
	var lp := p.to_local(at).clamp(-p.half_ext,p.half_ext)
	var radius := float(actor.cfg.plate_m)*f.S*Tuning.f("combo.payload_share")
	if not lease.is_empty():
		if not Forge.take(actor,lease,whole):
			return
		lp = lease.lp
		for i: int in lease.ad.on.size():
			if lease.ad.on[i] and (whole or lp.distance_squared_to(lease.ad.pts[i])<=radius*radius):
				cells[i] = true
		lease.ad["pyrite_cells"] = cells
	var q := {"p":p,"f":f,"gear":lease,"lp":lp,"cells":cells,"whole":whole,"r":radius,
		"until":float(actor.age)+(float(actor.cfg.wear_s) if whole else Tuning.f("combo.fools_gold.s")),"decoys":[]}
	p.set_meta(KEY,actor)
	claims.append(q)
	if not whole:
		_sheens(q)
	actor.note("pyrite",p)


func _sheens(q: Dictionary) -> void:
	if actor.opened:
		return
	var choices := []
	for p: VoxelPart in q.f.parts:
		if not is_instance_valid(p) or p==q.p or p.severed or p.missing or p.has_meta(KEY):
			continue
		var lp: Vector3 = p.to_local(actor.ev.tip).clamp(-p.half_ext,p.half_ext)
		var a := Forge.pick(q.f,p,p.to_global(lp),float(actor.cfg.plate_m)*float(q.f.S),false)
		var item := {"p":p,"gear":a,"lp":a.get("lp",lp)}
		if a.is_empty():
			choices.append(item)
		else:
			choices.push_front(item)
	for i: int in mini(3,choices.size()):
		q.decoys.append(choices[i])


func _drop(q: Dictionary,breaks := false) -> void:
	claims.erase(q)
	var gear: Dictionary = q.gear
	if not gear.is_empty() and gear.ad.get("forge_owner",0)==actor.get_instance_id():
		gear.ad.erase("pyrite_cells")
		if breaks and Forge.attached(gear):
			var left := int(actor.cfg.chips)
			for i: int in q.cells:
				if gear.ad.on[i]:
					q.f._knock_plate(q.p,gear.ad,i,Vector3.DOWN,1.0,false)
					left -= 1
					if left<=0:
						break
		Forge.release(actor,gear)
	if is_instance_valid(q.p) and q.p.has_meta(KEY) and q.p.get_meta(KEY)==actor:
		q.p.remove_meta(KEY)


func _near(q: Dictionary,at: Vector3,r: float) -> bool:
	var p: VoxelPart = q.p
	var lp: Vector3 = p.to_local(at).clamp(-p.half_ext,p.half_ext) if q.whole else q.lp
	var place := p.to_global(lp)
	return place.distance_to(at)<=float(q.r)+r and actor.sees(at,place)


func revert(at: Vector3,r: float) -> void:
	for q: Dictionary in claims.duplicate():
		if _live(q) and _near(q,at,r):
			_drop(q)
			actor.note("undone",at)


func flash(at: Vector3) -> void:
	actor.splash(at,UP,14,3.44,0.037,FIRE,1.35)
	actor.cue("impact_stone",at)


func ignite(f: Fighter,p: VoxelPart,at: Vector3,chance: float) -> void:
	if Arc.wet(actor,f) or actor.home.soaked(at):
		actor.note("damp",p)
		return
	if chance<1.0 and actor.rng.randf()>=chance:
		return
	var span := float(actor.cfg.ember_s)*clampf(actor.spec.power,0.64,1.0)
	if not Fire.add_spot(p,"fire",span,at).is_empty():
		actor.note("ember",p)


func _strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if actor.retired or res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("cocoon",false):
		return
	if h.get_meta(&"force_order",0)==actor.get_instance_id() or h.get_meta(&"transmute_owner",0)==actor.get_instance_id():
		return
	if h.kind not in ["blunt","cut","stab"] or h.momentum()<=0.0:
		return
	for q: Dictionary in claims.duplicate():
		if q.f!=f or q.p!=p or not _live(q) or not _near(q,h.point,0.057):
			continue
		if not q.whole and h.school not in ["metal","earth","blades"]:
			continue
		if not q.gear.is_empty() and not res.get("pyrite_hit",false):
			continue
		flash(h.point)
		ignite(f,p,h.point,float(actor.cfg.spark_chance) if q.whole else 1.0)
		if h.momentum()>=float(actor.cfg.crack_J):
			_drop(q,true)
			actor.note("shattered",p)


func tick() -> void:
	for q: Dictionary in claims.duplicate():
		if not _live(q) or actor.age>=float(q.until):
			_drop(q)


func clear() -> void:
	for q: Dictionary in claims.duplicate():
		_drop(q)
	if is_instance_valid(actor.court) and is_instance_valid(actor.court.hits) and actor.court.hits.landed.is_connected(_strike):
		actor.court.hits.landed.disconnect(_strike)


func paint(out: Array) -> void:
	for q: Dictionary in claims:
		if not _live(q):
			continue
		var p: VoxelPart = q.p
		if not q.gear.is_empty():
			var skip := maxi(1,ceili(q.cells.size()/115.0))
			var n := 0
			for i: int in q.cells:
				n += 1
				if not q.gear.ad.on[i] or n%skip!=0:
					continue
				var lp: Vector3 = q.gear.ad.pts[i]
				out.append(VoxelShape.cube(p.to_global(lp+lp.normalized()*0.023),0.072*float(q.f.S),BRASS if i%3 else EDGE,0.42))
		else:
			_facet(out,p,q.lp,float(q.r),q.whole)
		if q.whole or actor.opened:
			continue
		for item: Dictionary in q.decoys:
			if not is_instance_valid(item.p) or item.p.fighter!=q.f or item.p.missing or item.p.severed:
				continue
			if not item.gear.is_empty() and (not Forge.attached(item.gear) or not item.gear.ad.on[item.gear.ci]):
				continue
			_facet(out,item.p,item.lp,float(q.r),false)


func _facet(out: Array,p: VoxelPart,lp: Vector3,r: float,whole: bool) -> void:
	for n: int in (38 if whole else 19):
		var phi := n*2.4
		var d := Vector3(cos(phi),sin(1.69*n),sin(phi)).normalized()
		var pos := d*p.half_ext*1.59 if whole else lp+d*r*0.83
		pos = pos.clamp(-p.half_ext,p.half_ext)
		var a := p.to_global(pos+pos.normalized()*0.031)
		out.append(VoxelShape.cube(a,0.065,EDGE if n%4==0 else BRASS,0.62))
