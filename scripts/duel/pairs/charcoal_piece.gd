extends RefCounted
## The original plate and its local cells stay attached to the struck
## part. Bare cloth and creature hide carry a light surface layer.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const KEY := &"ord_charcoal"
const COAL := [Color("17151c"),Color("282432"),Color("393643"),Color("524953")]
const HOT := Color("e76b37")
const BRASS := Color("d89a62")
const UP := Vector3.UP


static func live(c: Node,q: Dictionary) -> bool:
	if not is_instance_valid(q.p) or q.p.missing or q.p.severed or not is_instance_valid(q.f) or not q.f.alive or q.p.fighter != q.f:
		return false
	if not q.p.has_meta(KEY) or q.p.get_meta(KEY) != c:
		return false
	return q.gear.is_empty() or Forge.live(c,q.gear)


static func bind_piece(c: Node,f: Fighter,p: VoxelPart,at: Vector3,whole: bool,first: Dictionary) -> void:
	if c.retired or not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or p.severed or p.missing or p.fighter != f:
		return
	if p.has_meta(KEY) or p.has_meta(&"kiln_skin") or p.has_meta(&"ord_glass_plate") or p.has_meta(&"ord_steel_stitch"):
		return
	var gear := Forge.pick(f,p,at,float(c.cfg.plate_m)*f.S,false)
	# The queued hit can knock off a cell. A replacement or a newly
	# exposed bare limb must never inherit the old plate's stamp.
	if first.is_empty()!=gear.is_empty() or (not first.is_empty() and (not Forge.attached(first) or not is_same(first.ad,gear.ad))):
		c.note("changed_plate",p)
		return
	var cells := {}
	var lp := p.to_local(at).clamp(-p.half_ext,p.half_ext)
	if not gear.is_empty():
		if not Forge.take(c,gear,whole):
			return
		lp = gear.lp
		for i: int in gear.ad.on.size():
			if gear.ad.on[i] and (whole or lp.distance_to(gear.ad.pts[i]) <= Tuning.f("combo.charcoal.patch_m")*f.S):
				cells[i] = true
		gear.ad["charcoal_cells"] = cells
	var light := minf(p.mass,p.nominal_mass)*(0.091 if whole else 0.043)
	light = minf(light,maxf(0.0,p.mass-0.001))
	if p.freeze or (f is Creature and f.boss):
		light = 0.0
	p.mass = maxf(0.001,p.mass-light)
	p.set_meta(KEY,c)
	var q := {"f":f,"p":p,"lp":lp,"gear":gear,"cells":cells,"whole":whole,"light":light,"born":c.age,
		"end":float(c.age)+float(c.cfg.wear_s),"hot":false,"last":{},"id":f.get_instance_id()}
	c.coals.append(q)
	c.note("charred",p)
	c.note("whole" if whole else "patch",f.get_instance_id())


static func drop(c: Node,q: Dictionary,crumble := false) -> void:
	c.coals.erase(q)
	var p: VoxelPart = q.p if is_instance_valid(q.p) else null
	var a: Dictionary = q.gear
	if not a.is_empty() and a.ad.get("forge_owner",0) == c.get_instance_id():
		a.ad.erase("charcoal_cells")
		if crumble and Forge.attached(a):
			for i: int in q.cells:
				if a.ad.on[i]:
					q.f._knock_plate(p,a.ad,i,Vector3.DOWN,1.0,false)
		Forge.release(c,a)
	if p != null and p.has_meta(KEY) and p.get_meta(KEY) == c:
		p.remove_meta(KEY)
		p.mass += float(q.light)
		if crumble:
			c.splash(p.to_global(q.lp),UP,11,1.63,0.051,COAL,0.09)
			c.note("crumbled",p)


static func near_piece(c: Node,q: Dictionary,at: Vector3,r: float) -> bool:
	if not live(c,q):
		return false
	var p: VoxelPart = q.p
	var face := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext)) if q.whole else p.to_global(q.lp)
	return face.distance_to(at) <= r+Tuning.f("combo.charcoal.patch_m") and c.sees(at,face)


static func revert(c: Node,at: Vector3,r: float) -> void:
	for q: Dictionary in c.coals.duplicate():
		if near_piece(c,q,at,r):
			drop(c,q)
			c.note("undone",at)


static func hit(c: Node,h: HitEvent,f: Fighter,p: VoxelPart) -> void:
	if c.retired or h.get_meta(&"pair","") == c.spec.subject+"+"+c.spec.payload and h.caster_id == c.source.slot:
		return
	for q: Dictionary in c.coals.duplicate():
		if not live(c,q) or q.f!=f or q.p!=p or not near_piece(c,q,h.point,0.035):
			continue
		if h.kind=="blunt" and h.momentum()>=Tuning.f("combo.charcoal.crack_J"):
			drop(c,q,true)
		elif h.school=="fire" or h.kind=="burn":
			ember(c,q)


static func ember(c: Node,q: Dictionary) -> void:
	if q.hot or q.whole or not live(c,q) or c.home.soaked(q.p.to_global(q.lp)):
		return
	q.hot = true
	q.end = minf(float(q.end),float(c.age)+0.71)
	var at: Vector3 = q.p.to_global(q.lp)
	Fire.add_spot(q.p,"fire",float(c.cfg.ember_k)*clampf(c.spec.power,0.5,1.0),at)
	c.cue("stone_burst",at)
	c.note("ember",q.p)


static func tick(c: Node) -> void:
	for q: Dictionary in c.coals.duplicate():
		if not live(c,q):
			drop(c,q)
		elif c.age>=float(q.end):
			drop(c,q,q.hot)
		elif not q.whole and not q.hot:
			for spot: Dictionary in q.p.spots:
				if spot.kind=="fire" and spot.t>0.0:
					ember(c,q)
					break


static func clear(c: Node) -> void:
	for q: Dictionary in c.coals.duplicate():
		drop(c,q)


static func paint(c: Node,out: Array) -> void:
	for q: Dictionary in c.coals:
		if not live(c,q):
			continue
		var p: VoxelPart = q.p
		if not q.gear.is_empty():
			var skip := maxi(1,ceili(q.cells.size()/156.0))
			var n := 0
			for i: int in q.cells:
				n += 1
				if not q.gear.ad.on[i] or n%skip!=0:
					continue
				var at: Vector3 = q.gear.ad.pts[i]
				var point := p.to_global(at+at.normalized()*0.023)
				out.append(VoxelShape.cube(point,0.065*float(q.f.S),HOT if q.hot and i%3==0 else COAL[i%4],0.66 if q.hot else 0.04))
		else:
			var center: Vector3 = q.lp
			for i in 33:
				var a := i*2.4
				var d := Vector3(cos(a),sin(i*1.579),sin(a)).normalized()
				var at := center+d*0.123
				if q.whole:
					at = d*p.half_ext*1.62
				at = at.clamp(-p.half_ext,p.half_ext)
				var point := p.to_global(at+at.normalized()*0.025)
				out.append(VoxelShape.cube(point,0.059,HOT if q.hot and i%3==0 else COAL[i%4],0.71 if q.hot else 0.055))
