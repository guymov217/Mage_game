extends "res://scripts/duel/pairs/fire_front.gd"
## The wave takes a real loose object only as it crosses the front.
## Each chair is a jumping obstacle in a single capped, stationary zone.
const Stool := preload("res://scripts/duel/pairs/dance_foot.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var dancers := []
var spent := {}
var tripped := {}
var shook_at := -1.0
var arrivals := {}


func start() -> void:
	hot_voice = false
	lasting = true
	court.hits.landed.connect(_landed_hop)
	super()


func release_look() -> Dictionary:
	return {"chunks":[SKY,MINT],"light":MINT,"sparks":[MINT,Stool.COPPER],"n":14}


func water(_at: Vector3,_r: float) -> void: pass


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _within(q: Dictionary,old: float,now: float,item: Dictionary) -> bool:
	if not Stool.free_item(item) or spent.has(item.body.get_instance_id()) or item.body.get_meta(&"shed_by",-1)==cast_id:
		return false
	var delta: Vector3 = item.at-q.from
	var reach := delta.slide(UP).length() if q.ring else delta.dot(q.dir)
	if reach<old-float(cfg.sweep_m) or reach>now+0.32:
		return false
	if absf(float(q.at.y)-float(item.at.y))>1.88 or (not q.ring and delta.slide(q.dir).slide(UP).length()>float(cfg.front_m)):
		return false
	var ray := PhysicsRayQueryParameters3D.create(q.from,item.at,MASK,[item.body.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _feed(q: Dictionary,old: float,now: float) -> void:
	if retired or muted or spec.form=="imbue":
		return
	var cap := 1 if spec.form=="raise" else int(cfg.prop_n)
	if spent.size()>=cap:
		return
	var where: Vector3 = q.from if q.ring else q.at
	for index: int in mini(3,cap-spent.size()):
		var check := func(item: Dictionary) -> bool: return _within(q,old,now,item)
		var item := Stock.nearest(court,where,false,false,0.0,check)
		if item.is_empty():
			return
		var stool := Stool.new()
		if not stool.join(self,item):
			stool.free()
			return
		spent[item.id] = true
		dancers.append(stool)


func hop(stool: Stool) -> void:
	if retired or stool.dead:
		return
	var at := stool.global_position
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or tripped.has(f.get_instance_id()):
			continue
		var p := brushes(f,at,float(cfg.bump_m))
		if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
			continue
		var contact := stool.kick(f,p,float(cfg.bump_m))
		if contact.is_empty():
			continue
		p = contact.p
		var point: Vector3 = contact.at
		var d := (point-at).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		if warded(f,d,point,"animation"):
			continue
		var id := f.get_instance_id()
		var first := not struck.has(id)
		var k := float(stool.piece.k)*Tuning.f("combo.payload_share")
		var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
		var h := blow(f,p,point,(d+UP*0.36).normalized(),budget*float(cfg.hop_k)*k,"animation")
		if h==null:
			continue
		tripped[id] = true
		h.set_meta(&"origin_piece",stool.piece.id)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.pit_m)*sqrt(k))
		arrivals[h] = {"f":f,"p":p,"at":point,"d":d,"k":k,"before":before,"first":first,"until":age+0.2}
		break


func _landed_hop(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not arrivals.has(h):
		return
	var q: Dictionary = arrivals[h]
	arrivals.erase(h)
	if q.f!=f or q.p!=p or res.is_empty() or res.get("blocked",false) or res.get("cocoon",false) or res.get("stone",false) or res.get("stopped",false) or res.get("clot",false):
		return
	_confirm_hop(h,q)


func _confirm_hop(h: HitEvent,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if retired or age>=q.until or not is_instance_valid(f) or not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.stone or p.freeze or h.caster_id!=source.slot:
		return
	if f is Creature and (f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	if q.first:
		pay_off_at(f,q.d,float(cfg.push_mps)*float(q.k),{"kind":"plaster","colors":[MINT,Stool.COPPER],"fill":0.18,"emit":0.56,"climb_s":0.14,"burn_s":0.18,"linger_s":0.38},"animation",p,h.point)
	_control(f,0.86)
	note("pressure",f.get_instance_id())
	note("tripped",f.get_instance_id())
	note("dance_contact",{"at":h.point,"limb":h.part,"piece":h.get_meta(&"origin_piece")})
	cue("rock_knock",q.at)


func _answer() -> void:
	if coat>0.0:
		for g: Node in get_tree().get_nodes_in_group(&"pair_grips"):
			if g is Grip and not g.done and g.f==source and is_instance_valid(g.pair) and eligible(g.pair.source):
				_reply = coat_grab(g.pair.source,source.torso.global_position)
				g.release("dance")
				coat = 0.0
				note("shed",source)
				break
	super()
	if shook_at<0.0 and told.has("shed"):
		shook_at = age
		cue("hand_out",source.torso.global_position)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for h: HitEvent in arrivals.keys():
		var q: Dictionary = arrivals[h]
		if age>=q.until or not is_instance_valid(q.f):
			arrivals.erase(h)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<q.before:
			arrivals.erase(h)
			_confirm_hop(h,q)
	for tool: Variant in dancers.duplicate():
		if not is_instance_valid(tool) or tool.dead:
			dancers.erase(tool)
		else:
			tool.tick()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="necromancy":
		return
	for stool: Variant in dancers:
		if is_instance_valid(stool) and not stool.dead and stool.global_position.distance_to(at)<r+0.32 and stool.sees(at):
			note("stilled",stool.piece.id)
			stool.retire()


func active() -> bool:
	return super() or not arrivals.is_empty() or not dancers.is_empty() or (shook_at>=0.0 and age-shook_at<0.39)


func retire() -> void:
	arrivals.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_landed_hop):
		court.hits.landed.disconnect(_landed_hop)
	for stool: Variant in dancers:
		if is_instance_valid(stool):
			stool.retire()
	dancers.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func _details(out: Array,t: float) -> void:
	super(out,t)
	for tool: Variant in dancers:
		if is_instance_valid(tool):
			tool.paint(out)
	if shook_at>=0.0 and age-shook_at<0.39 and is_instance_valid(source) and is_instance_valid(source.head):
		var at := source.head.global_position+UP*0.33
		for i in 7:
			var d := flat_aim().rotated(UP,TAU*i/7.0)
			var end := at+d*0.29+UP*(0.08 if quiet else sin(t*13.0+i)*0.14)
			Ink.line(out,end,end+UP*0.17,0.069,MINT,0.66)
			out.append(VoxelShape.cube(end,0.108,Stool.COPPER,0.63))
