extends "res://scripts/duel/pairs/felled_tree.gd"
## Lightning first. A dead link costs exactly as much of the chain as
## an ordinary conductor. No dry jump to an unconnected enemy.
const Charge := preload("res://scripts/duel/pairs/galvanic_limb.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
var limbs := []
var raised_n := 0
var visited := {}


func charged_dead() -> Array:
	return Charge.nodes(self)


func extra() -> bool:
	return not limbs.is_empty()


func stop_all() -> void:
	Charge.clear(self)


func _exit_tree() -> void:
	Charge.clear(self)
	super()


func _pool(at: Vector3,reach: float) -> Array:
	var options := []
	for q: Dictionary in PathArc.conductors(self,at)+Charge.stock(self,at,reach):
		if q.has("f") and (not eligible(q.f) or struck.has(q.f.get_instance_id())):
			continue
		if q.has("remnant") and visited.has(q.remnant.get_instance_id()):
			continue
		options.append(q)
	return options


func _revive(link: Dictionary) -> void:
	var p := link.get("remnant") as VoxelPart
	if not is_instance_valid(p):
		return
	visited[p.get_instance_id()] = true
	note("dead_link",p.get_instance_id())
	if not p.has_meta(&"ord_charged_remnant"):
		Charge.awaken(self,p)


func _cast_arc(origin: Vector3,way: Vector3,reach: float,seek: bool) -> void:
	var options := _pool(origin,reach) if seek else Charge.stock(self,origin,reach)
	var pick := PathArc.nearest(self,options,origin,reach,way)
	var to: Vector3 = pick.at if not pick.is_empty() else origin+way*reach
	var hit := PathArc.segment(self,origin,to,{},pick)
	_line(origin,hit.at,false,1.17)
	if is_instance_valid(hit.f):
		_impact(hit.f,hit.part,hit.at,origin.direction_to(hit.at),0.83 if spec.form=="burst" else 1.0,false)
	elif hit.has("remnant") or hit.kind in ["pool","metal"]:
		_revive(hit)
		_fork(hit,1.0)


func _fork(root: Dictionary,k: float,used_props := []) -> void:
	if spec.form=="imbue":
		return
	var r := Tuning.f("lightning.chain_range_m")
	var choices := _pool(root.at,r*(link_slots+1))
	var current := root
	while link_slots>0:
		var available := []
		for q: Dictionary in choices:
			if q.has("f") and (not eligible(q.f) or struck.has(q.f.get_instance_id())):
				continue
			if q.has("remnant") and visited.has(q.remnant.get_instance_id()):
				continue
			if q.get("prop")!=null and (q.prop==current.get("prop") or q.prop in used_props):
				continue
			if q.at.distance_squared_to(current.at)>0.018:
				available.append(q)
		var pick := PathArc.nearest(self,available,current.at,r,Vector3.ZERO,current)
		if pick.is_empty():
			break
		choices.erase(pick)
		link_slots -= 1
		var hit := PathArc.segment(self,current.at,pick.at,current,pick,true)
		_line(current.at,hit.at,true,0.87)
		if hit.kind not in ["wet","body","metal","pool"]:
			break
		if current.get("prop")!=null:
			used_props.append(current.prop)
		if hit.has("remnant"):
			_revive(hit)
		elif is_instance_valid(hit.f):
			_shock(hit.f,hit.part,hit.at,(current.at as Vector3).direction_to(hit.at),Tuning.f("combo.chain_link_share"),true,k,used_props)
			return
		note("links",Tuning.i("lightning.chain_links")-link_slots)
		current = hit


func react_to_arc(f: Fighter,_p: VoxelPart,_flat: Vector3,_linked: bool,_k: float) -> void:
	if spec.form!="imbue" or not is_instance_valid(source):
		return
	for item: Dictionary in Charge.stock(self,source.torso.global_position,float(cfg.coat_m),true):
		if Charge.awaken(self,item.remnant,f.get_instance_id()):
			_line(source.torso.global_position,item.at,true,0.91)
			return


func setup_site(q: Dictionary) -> void:
	if spec.form not in ["wall","raise","nova","rune"]:
		return
	q["check"] = age+0.17
	_rod(q)


func _rod(q: Dictionary) -> void:
	if raised_n>=2 or link_slots<=0:
		return
	var origin: Vector3 = q.at+UP*0.68
	for item: Dictionary in Charge.stock(self,origin,float(q.r)+0.37):
		if raised_n>=2 or link_slots<=0:
			break
		if visited.has(item.remnant.get_instance_id()):
			continue
		var hit := PathArc.segment(self,origin,item.at,{},item,true)
		_line(origin,hit.at,true,0.82)
		link_slots -= 1
		_revive(hit)


func update_site(q: Dictionary,_dt: float) -> void:
	if spec.form=="raise" and age>=float(q.check):
		q.check = age+0.17
		_rod(q)


func upkeep(dt: float) -> void:
	super(dt)
	Charge.update(self,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="life":
		Charge.clear(self,at,r,"dust")
	if school=="earth":
		Charge.clear(self,at,r,"grounded")
		super(school,at,r,energy,from)


func paint(out: Array) -> void:
	var across := flat_aim().cross(UP)
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		var base: Vector3 = q.at
		var h := 1.66 if spec.form=="raise" else 0.98
		if trap.is_empty() and spec.form=="wall":
			h = 0.76+(0.68 if (marks+fields).find(q)%2==1 else 0.0)
		if not q.has("peak"):
			h *= 0.35
		var pole := base+UP*h
		Rib.bone(out,base,pole,0.127,Rib.GREEN)
		for i in range(-1,2):
			var tine := pole+across*0.29*i+UP*(0.31 if i==0 else 0.12)
			Rib.bone(out,pole,tine,0.084)
			out.append(VoxelShape.cube(tine,0.114,Charge.GOLD,0.49))
		if spec.form=="wall":
			Gauge.Ink.line(out,pole-across*0.53,pole+across*0.53,0.071,Charge.GOLD,0.31)
	for line: Dictionary in arcs:
		var color := Charge.MINT if line.link else Charge.GOLD
		var a: Vector3 = line.a
		var old := a
		for j in range(1,9):
			var tip := a.lerp(line.b,j/8.0)+UP*(0.09 if j%2 else 0.0)
			Gauge.Ink.line(out,old,tip,0.064*float(line.k),color,0.44)
			old = tip
	if coat>0.0 and is_instance_valid(source):
		for s: float in [-1.0,1.0]:
			Rib.Hands.hand(out,source.torso.global_position+across*s*0.27,UP,flat_aim(),0.59,0.31,s)
	for actor: Charge in limbs:
		if is_instance_valid(actor):
			actor.paint(out)
