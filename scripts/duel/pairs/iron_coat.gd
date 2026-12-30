extends "res://scripts/duel/pairs/bench_drive.gd"
## One patch per wearer. A torn patch does not migrate to a replacement
## plate, the linen underneath it or the next sleeve the wearer puts on.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LABEL := &"ord_iron_coat"
const EDGE := Color("d4f4ff")
const PLATE := Color("687e9f")
var panels := {}
var await_hit := {}


func _fire() -> void:
	var n := thrown.size()
	super()
	if thrown.size()>n:
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if _owns_prop(p):
		super(p,hit,k,native)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if Garden.opponent(self,f):
		super(f,p,at,d,k)


func imbue() -> void:
	super()
	if is_instance_valid(source.torso):
		var p := source.torso
		_wrap(source,p,p.global_position,1.0,true)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,J,school,kind,heat)
	if h==null or f is Creature or spec.form=="imbue":
		return h
	await_hit[h] = {"f":f,"p":p,"lp":p.to_local(h.point),"until":age+0.26,"k":clampf(J/maxf(0.1,budget),0.21,1.0)}
	if not court.hits.landed.is_connected(_land):
		court.hits.landed.connect(_land)
	return h


func _land(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not await_hit.has(h):
		return
	var q: Dictionary = await_hit[h]
	await_hit.erase(h)
	if retired or not home.live() or not is_instance_valid(f) or not is_instance_valid(p) or f!=q.f or p!=q.p or not Garden.opponent(self,f):
		return
	if res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("cocoon",false) or res.get("stone",false):
		return
	_wrap(f,p,p.to_global(q.lp),q.k,false)


func _wrap(f: Fighter,p: VoxelPart,at: Vector3,k: float,self_mail: bool) -> void:
	if not f.alive or p.fighter!=f or p.severed or p.missing or f.has_meta(LABEL) or f is Creature:
		return
	var radius := float(cfg.patch_m)*float(f.S)*(1.24 if self_mail else 0.82+0.18*k)
	var cap := int(cfg.mail_cells)
	var cloth: ClothSurface
	var cell := Plate.pick(f,p,at,radius,false)
	var live := {}
	var lp := p.to_local(at)
	if not cell.is_empty():
		if not Plate.take(self,cell,false):
			return
		for pick: Array in f._armor_near(p,lp,radius):
			if is_same(pick[0],cell.ad) and not cell.ad.get("anvil",{}).has(pick[1]):
				live[int(pick[1])] = cell.ad.pts[pick[1]]
				if live.size()>=cap:
					break
		cell.ad["iron_cells"] = live
	else:
		cloth = ClothLayer.surface(p)
		if not is_instance_valid(cloth) or not cloth.live():
			return
		# Spatial buckets start at the outside sleeve. Centre self-mail
		# on the torso before applying the unchanged cloth eligibility and cap.
		var nearby: Array[int] = []
		for index: int in cloth.lay.near(lp,radius):
			nearby.append(index)
		if self_mail and spec.form=="imbue":
			nearby.sort_custom(func(a: int,b: int) -> bool:
				var da: float = cloth.lay.pos[a].distance_squared_to(lp)
				var db: float = cloth.lay.pos[b].distance_squared_to(lp)
				return a<b if da==db else da<db)
		for i: int in nearby:
			if cloth.is_cloth(i) and not cloth.opened(i) and cloth.over_live(i):
				live[i] = cloth.lay.pos[i]
				if live.size()>=cap:
					break
	if live.is_empty():
		if not cell.is_empty():
			cell.ad.erase("iron_cells")
			Plate.release(self,cell)
		return
	var kg := minf(float(cfg.max_kg),p.mass*0.63)*clampf((0.64+0.36*k)*spec.power,0.21,1.0)
	var q := {"f":f,"p":p,"lp":lp,"cell":cell,"cloth":cloth,"live":live,"kg":kg,"each":kg/float(live.size()),
		"born":age,"end":age+float(cfg.mail_s),"own":self_mail}
	panels[f.get_instance_id()] = q
	f.set_meta(LABEL,self)
	p.mass += kg
	cue("brand_clang",at)
	note("mail",f.get_instance_id())
	note("added",kg)


func _valid(q: Dictionary) -> bool:
	if retired or age>=float(q.end) or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not q.f.alive or q.p.fighter!=q.f or q.p.severed or q.p.missing:
		return false
	if not q.f.has_meta(LABEL) or q.f.get_meta(LABEL)!=self or not is_instance_valid(source) or not source.alive or (not q.own and not Garden.still_opposed(source,q.f)):
		return false
	if not q.cell.is_empty():
		return Plate.attached(q.cell) and q.cell.ad.get("forge_owner",0)==get_instance_id() and is_same(q.cell.ad.get("iron_cells",{}),q.live)
	return is_instance_valid(q.cloth) and q.cloth.live() and ClothLayer.surface(q.p,false)==q.cloth


func _solid(q: Dictionary,i: int) -> bool:
	if not q.cell.is_empty():
		return bool(q.cell.ad.on[i])
	return not q.cloth.opened(i) and q.cloth.over_live(i)


func iron_part(f: Fighter) -> VoxelPart:
	if not is_instance_valid(f) or not panels.has(f.get_instance_id()):
		return null
	var q: Dictionary = panels[f.get_instance_id()]
	if _valid(q):
		for i: int in q.live:
			if _solid(q,i):
				return q.p
	return null


func iron_wet(f: Fighter) -> bool:
	return iron_part(f)!=null


func mail_load(f: Fighter) -> float:
	if not iron_wet(f):
		return 0.0
	var q: Dictionary = panels[f.get_instance_id()]
	var count := 0
	for i: int in q.live:
		if _solid(q,i):
			count += 1
	return float(q.each)*count


func turn_edge(f: Fighter,p: VoxelPart,lp: Vector3,j: float) -> bool:
	if j>float(cfg.soft_J) or not is_instance_valid(p) or iron_part(f)!=p:
		return false
	var q: Dictionary = panels[f.get_instance_id()]
	for i: int in q.live:
		if _solid(q,i) and q.live[i].distance_to(lp)<0.095*f.S:
			note("glance",p)
			return true
	return false


func _off(id: int) -> void:
	var q: Dictionary = panels[id]
	panels.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(LABEL) and q.f.get_meta(LABEL)==self:
		q.f.remove_meta(LABEL)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.01,q.p.mass-float(q.kg))
	if not q.cell.is_empty() and q.cell.ad.get("forge_owner",0)==get_instance_id():
		q.cell.ad.erase("iron_cells")
		Plate.release(self,q.cell)
	note("loose_patch",id)


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	for h: HitEvent in await_hit.keys():
		var q: Dictionary = await_hit[h]
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp))<=r:
			await_hit.erase(h)
	for id: int in panels.keys():
		var q: Dictionary = panels[id]
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp))<=r and sees(at,q.p.to_global(q.lp)):
			_off(id)


func tick_extra(_dt: float) -> void:
	for h: HitEvent in await_hit.keys():
		if age>float(await_hit[h].until):
			await_hit.erase(h)
	for id: int in panels.keys():
		var q: Dictionary = panels[id]
		if not _valid(q):
			_off(id)
			continue
		for i: int in q.live.keys():
			if not _solid(q,i):
				q.live.erase(i)
		if q.live.is_empty():
			_off(id)
		else:
			var kg: float = float(q.each)*q.live.size()
			q.p.mass = maxf(0.01,q.p.mass+kg-float(q.kg))
			q.kg = kg


func ongoing() -> bool:
	return not panels.is_empty() or not await_hit.is_empty()


func finish_extra() -> void:
	for id: int in panels.keys():
		_off(id)
	await_hit.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_land):
		court.hits.landed.disconnect(_land)


func detail(out: Array) -> void:
	if spec.form=="wall" and is_instance_valid(gate) and not gate.broken:
		var beam_axis := flat_aim().cross(UP)
		var ridge := gate.global_position+UP*(float(cfg.wall_height_m)+0.086)
		for plate_i in range(-5,6):
			var clamp_at := ridge+beam_axis*float(plate_i)*float(cfg.wall_half_m)/5.35
			var jaw := clamp_at+UP*(0.15 if plate_i%2 else 0.64)
			Ink.line(out,clamp_at,jaw,0.225,PLATE,0.25)
			Ink.line(out,jaw-beam_axis*0.14,jaw+beam_axis*0.14,0.126,EDGE,0.88)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_prop(p):
			var d := p.vel.normalized()
			for j: int in [-1,1]:
				var a := p.pos+d.cross(UP)*0.147*j
				Ink.line(out,a-d*0.38,a+d*0.126,0.071,EDGE,1.17)
				Ink.line(out,a+d*0.126,p.pos+d*0.277,0.081,PLATE,0.86)
	for q: Dictionary in panels.values():
		if not _valid(q):
			continue
		var t := 1.0 if rest else smoothstep(0.0,0.23,age-float(q.born))
		var n := 0
		for i: int in q.live:
			if not _solid(q,i):
				continue
			var off: Vector3 = q.live[i]
			var a: Vector3 = q.p.to_global(q.lp.lerp(off,t)+off.normalized()*0.016)
			var flash := (i+n)%5==0
			out.append(VoxelShape.cube(a,0.043 if flash else 0.056,EDGE if flash else PLATE,0.76 if flash else 0.29))
			n += 1
