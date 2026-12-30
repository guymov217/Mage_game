extends RefCounted
## A patch and a whole fitting cannot own the same metal, cloth or
## surviving cells twice. All local points remain attached to that mesh.
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const LEAF := &"ord_leaf_gold"


static func bind(c: Node,f: Fighter,p: VoxelPart,at: Vector3,cell: Dictionary,whole: bool,r: float) -> Dictionary:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return {}
	var q := {"f":f,"p":p,"lp":p.to_local(at),"whole":whole,"cell":cell,"cloth":null,"live":{},"base":"","kg":0.0}
	if not cell.is_empty():
		if cell.f!=f or cell.p!=p or not Plate.take(c,cell,whole):
			return {}
		var ad: Dictionary = cell.ad
		q.base = ad.mat
		if whole:
			for i: int in ad.on.size():
				if ad.on[i]:
					q.live[i] = ad.pts[i]
			ad.mat = "gold"
			f._armor_dirty = true
			f.armor_changed()
		else:
			for row: Array in f._armor_near(p,q.lp,r):
				if is_same(row[0],ad) and not ad.get("anvil",{}).has(row[1]):
					q.live[int(row[1])] = ad.pts[row[1]]
			ad["leaf_gold_lease"] = q.live
		q.lp = cell.lp
	else:
		var cloth := ClothLayer.surface(p) if not f is Creature else null
		if is_instance_valid(cloth) and cloth.live() and not cloth.has_meta(LEAF):
			var near := cloth.lay.near(q.lp,r)
			var closest := r
			for i: int in near:
				if not cloth.is_cloth(i) or cloth.opened(i) or not cloth.over_live(i):
					continue
				var gap := p.to_local(at).distance_to(cloth.lay.pos[i])
				if gap<=closest:
					closest = gap
					q.lp = cloth.lay.pos[i]
				q.live[i] = cloth.lay.pos[i]
			if whole and not q.live.is_empty():
				for i: int in cloth.lay.n:
					if cloth.is_cloth(i) and not cloth.opened(i) and cloth.over_live(i):
						q.live[i] = cloth.lay.pos[i]
			if not q.live.is_empty():
				q.cloth = cloth
				cloth.set_meta(LEAF,c.get_instance_id())
	if q.live.is_empty():
		release(c,q)
		return {}
	if whole:
		q.kg = minf(p.mass*0.43,float(c.cfg.max_kg))
		p.mass += float(q.kg)
	return q


static func valid(c: Node,q: Dictionary) -> bool:
	if q.is_empty() or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not q.f.alive or q.p.fighter!=q.f or q.p.missing or q.p.severed:
		return false
	if not q.cell.is_empty():
		return Plate.attached(q.cell) and q.cell.ad.get("forge_owner",0)==c.get_instance_id() and (q.cell.ad.mat=="gold" if q.whole else is_same(q.cell.ad.get("leaf_gold_lease",{}),q.live))
	return is_instance_valid(q.cloth) and q.cloth.live() and q.cloth.get_meta(LEAF,0)==c.get_instance_id() and ClothLayer.surface(q.p,false)==q.cloth


static func attached(q: Dictionary,i: int) -> bool:
	if not q.cell.is_empty():
		return bool(q.cell.ad.on[i])
	return not q.cloth.opened(i) and q.cloth.over_live(i)


static func spot(q: Dictionary) -> Vector3:
	for i: int in q.live:
		if attached(q,i):
			return q.p.to_global(q.live[i])
	return Vector3.INF


static func covers(q: Dictionary,p: VoxelPart,at: Vector3,tolerance: float) -> bool:
	if p!=q.p:
		return false
	var lp := p.to_local(at)
	for i: int in q.live:
		if lp.distance_squared_to(q.live[i])<=tolerance*tolerance and attached(q,i):
			return true
	return false


static func release(c: Node,q: Dictionary) -> void:
	if not q.cell.is_empty() and q.cell.ad.get("forge_owner",0)==c.get_instance_id():
		var ad: Dictionary = q.cell.ad
		if q.whole and ad.mat=="gold":
			ad.mat = q.base
			if is_instance_valid(q.f):
				q.f._armor_dirty = true
				q.f.armor_changed()
		if not q.whole and is_same(ad.get("leaf_gold_lease",{}),q.live):
			ad.erase("leaf_gold_lease")
			ad.erase("leaf_gold")
		Plate.release(c,q.cell)
	if is_instance_valid(q.cloth) and q.cloth.get_meta(LEAF,0)==c.get_instance_id():
		q.cloth.remove_meta(LEAF)
	if float(q.kg)>0.0 and is_instance_valid(q.p):
		q.p.mass = maxf(0.01,q.p.mass-float(q.kg))
		q.kg = 0.0


## Hold the stream on its traced segments. A hand, turn, impact or missed
## endpoint always comes from the spell's own physics sample.
static func _thread(out: Array,a: Vector3,b: Vector3,ink: Color,edge: Color,phase: float,kind: int) -> void:
	if not a.is_finite() or not b.is_finite() or a.distance_squared_to(b)<0.0001:
		return
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.UP if absf(axis.y)<0.94 else Vector3.RIGHT).normalized()
	var n := clampi(ceili(a.distance_to(b)/0.086),1,244)
	for i: int in n:
		var u := (float(i)+0.5)/n
		var bright := fposmod(u*float(5+kind%4)-phase,1.0)<0.19
		var at := a.lerp(b,u)
		out.append(VoxelShape.cube(at,0.108 if bright else 0.093,edge if bright else ink,1.22 if bright else 0.88))
		if i%7==3 and u<0.94 and u>0.06:
			var sign_ := -1.0 if (i/7)%2 else 1.0
			var cut := side*sign_*0.073
			if kind%3==1:
				cut = side.rotated(axis,u*TAU*2.0+phase)*0.085
			elif kind%3==2:
				out.append(VoxelShape.cube(at-cut,0.041,edge,0.73))
			out.append(VoxelShape.cube(at+cut,0.052,edge,0.92))


static func filigree(c: Node,out: Array,marks: Array,channel: Dictionary,ink: Color,edge: Color,kind: int) -> void:
	if c.retired or c.has_meta(&"rolled_receipt"):
		return
	var quiet: bool = is_instance_valid(c.court.hud) and c.court.hud.reduce_motion
	var phase := 0.0 if quiet else float(c.age)*(1.32+0.08*kind)
	if not channel.is_empty() and channel.get("from") is Vector3 and channel.get("to") is Vector3:
		var origin: Vector3 = channel.from
		var tip: Vector3 = channel.to
		var last: Vector3 = channel.get("turn",origin)
		if last.is_finite():
			_thread(out,origin,last,ink,edge,phase,kind)
			_thread(out,last,tip,ink,edge,phase,kind)
			if channel.get("hit",{}).get("ward",false) and tip.distance_to(last)>0.24:
				var axis := last.direction_to(tip)
				var flank := axis.cross(Vector3.UP if absf(axis.y)<0.94 else Vector3.RIGHT).normalized()
				for sign_: int in [-1,1]:
					for step in 4:
						var arm := tip-axis*(0.043+step*0.041)+flank*sign_*(0.065+step*0.039)
						out.append(VoxelShape.cube(arm,0.073,Color("93e8ff"),1.1))
	for k in range(marks.size()-1,-1,-1):
		var q: Dictionary = marks[k]
		var u := (float(c.age)-float(q.time))/0.29
		if u>=1.0 or not is_instance_valid(q.p) or q.p.fighter!=q.target or q.p.severed or q.p.missing:
			marks.remove_at(k)
			continue
		var point: Vector3 = q.p.to_global(q.lp)
		var normal: Vector3 = (q.p.global_basis*q.nn).normalized()
		var side := normal.cross(Vector3.UP if absf(normal.y)<0.94 else Vector3.RIGHT).normalized()
		var count := 3 if quiet else 4+kind%4
		var lift := 0.04 if quiet else 0.065+0.22*sin(u*PI)
		for j: int in count:
			var radial := side.rotated(normal,TAU*j/count+float(kind)*0.82+(0.0 if quiet else u*1.36))
			var tip := point+normal*lift+radial*(0.08 if quiet else 0.065+0.22*u)
			match kind:
				0,8: tip = point+normal*lift+radial*(0.19-0.14*u)
				1,9: tip.y -= 0.025 if quiet else 0.31*u
				2,3: tip = point+normal*lift+side*(j-count*0.5)*0.075
				4,5: tip += Vector3.UP*(0.0 if quiet else 0.18*u)
				6,7: tip += normal*(0.07 if j%2 else -0.01)
				10,11: tip = point+normal*lift+side*(-1 if j%2 else 1)*(0.18-0.12*u)+Vector3.UP*0.056*(j-count*0.5)
			out.append(VoxelShape.cube(tip,0.099-0.056*u,edge if j%2 else ink,1.13-0.54*u))
			if not quiet:
				out.append(VoxelShape.cube(tip.lerp(point,0.45),0.053-0.025*u,ink,0.72))


## Observe the exact event while HitQueue is draining. A rejected or
## reflected hit, or a different spell hitting the same body, cannot flash.
static func inlay_contact(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary,c: Node,marks: Array) -> void:
	if not is_instance_valid(c) or c.retired or not is_instance_valid(c.source) or not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	if h.caster_id!=c.source.slot or h.get_meta(&"pair","")!=c.spec.subject+"+"+c.spec.payload or res.is_empty():
		return
	for flag: String in ["blocked","cocoon","clot","stone","stopped","deflected","armor"]:
		if res.get(flag,false):
			return
	var point: Vector3 = res.get("contact_point",h.point)
	if h.normal.is_zero_approx() or not point.is_finite() or not h.normal.is_finite():
		return
	for row: Dictionary in c.court.hits._q:
		if row.ev==h and row.get("cast",-1)==c.cast_id and row.f==f and row.part==p and row.J>0.0:
			if marks.size()>=4:
				marks.pop_front()
			marks.append({"target":f,"p":p,"lp":p.to_local(point),"nn":p.global_basis.inverse()*h.normal,"time":c.age})
			return
