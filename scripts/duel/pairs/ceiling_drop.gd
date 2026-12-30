extends "res://scripts/duel/pairs/hanging_lens.gd"
## The soft lilac contact buys a watch. Only a stationary foe below a
## real woken object is threatened, and a committed fall cannot steer.
const Chair := preload("res://scripts/duel/pairs/air_furniture.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var proof := Proof.new()
var chairs: Array[Chair] = []
var claimed := {}
var spent := {}


func _raise_chair() -> bool:
	if not Slots.enough(self):
		note("full")
		return false
	var item := Stock.nearest(court,source.torso.global_position,false)
	if item.is_empty():
		note("no_prop")
		return false
	var chair := Chair.new()
	var at := chair.fit(self,item.at,[item.body.get_rid()])
	if not at.is_finite() or not Slots.enough(self) or not Stock.take(item):
		chair.free()
		note("jammed")
		return false
	chair.load_prop(self,item,at,true)
	chairs.append(chair)
	note("lifted",item.at)
	return true


func start() -> void:
	if not _raise_chair():
		return
	if spec.form in ["burst","wall","nova"]:
		_raise_chair()
	court.hits.landed.connect(proof.confirm)
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func release_look() -> Dictionary:
	return {"chunks":[Chair.OAK,Prism.LILAC],"sparks":[Chair.GOLD,Prism.LILAC],"light":Prism.LILAC,"n":13}


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not chairs.any(func(chair):return is_instance_valid(chair) and not chair.dead and not chair.releasing):
		return false
	var result := super(f,p,at,d,k,frozen)
	if not result and spec.form=="bolt" and blocked.has(f.get_instance_id()):
		for chair: Chair in chairs:
			if is_instance_valid(chair):
				chair.retire()
	return result


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if school=="levitation":
		proof.record(self,h,f,p,before,{})
	return h


func _follow(f: Fighter,_p: VoxelPart,_site: Dictionary) -> void:
	if not eligible(f) or claimed.has(f.get_instance_id()):
		return
	var best := float(cfg.seek_m)
	var first: Chair
	for chair: Chair in chairs:
		if not is_instance_valid(chair) or chair.dead or chair.releasing or is_instance_valid(chair.foe):
			continue
		var gap := chair.global_position.distance_to(f.torso.global_position)
		if gap<best and chair._clear(f.torso.global_position):
			best = gap
			first = chair
	if is_instance_valid(first):
		first.foe = f
		claimed[f.get_instance_id()] = first.origin_id
		note("watching",f.get_instance_id())


func crash(body: Chair,f: Fighter,p: VoxelPart,at: Vector3,metres: float) -> void:
	var id := f.get_instance_id()
	if retired or body not in chairs or body.dead or not body.releasing or body.harmless or spent.has(id) or not eligible(f) or p.fighter!=f or p.severed or p.missing or metres<0.19 or body.silenced:
		return
	if warded(f,Vector3.DOWN,at,"animation"):
		return
	var k := clampf(sqrt(metres/float(cfg.ceiling_m))*body.weight,0.15,1.0)
	var h := blow(f,p,at,Vector3.DOWN,budget*float(cfg.fall_k)*k,"animation")
	if h==null:
		return
	spent[id] = true
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	pay_off(f,flat_aim(),float(cfg.crash_mps)*k,Prism.pay(),"animation")
	note("crash",body.origin_id)
	cue("impact_floor",at)


func upkeep(dt: float) -> void:
	super(dt)
	proof.step(self,_follow)
	for i in range(chairs.size()-1,-1,-1):
		var body: Chair = chairs[i]
		if not is_instance_valid(body) or body.dead:
			chairs.remove_at(i)
		else:
			body.carry(dt)
	if chairs.is_empty():
		coat = 0.0
		held = -1.0
		jet.clear()
		trap.clear()
		gates.clear()
		marks.clear()


func _clear_watch() -> void:
	for chair: Chair in chairs:
		if is_instance_valid(chair):
			chair.retire()
	chairs.clear()


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or school not in ["gravity","necromancy"]:
		return
	var cut := false
	for q: Dictionary in gates.duplicate():
		if at.distance_to(q.at)<=r+float(q.r) and sees(at,q.at):
			gates.erase(q)
			cut = true
	for chair: Chair in chairs:
		if not is_instance_valid(chair) or chair.dead:
			continue
		if cut or (at.distance_to(chair.global_position)<r+0.44 and chair._clear(at)):
			if school=="gravity":
				chair.release_early(true)
				note("dropped",chair.origin_id)
			else:
				chair.retire()
				note("unbound",chair.origin_id)


func extra() -> bool:
	return super() or not chairs.is_empty()


func stop_all() -> void:
	_clear_watch()
	proof.pending.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(proof.confirm):
		court.hits.landed.disconnect(proof.confirm)
	super()


func glows() -> Array:
	var list := []
	for chair: Chair in chairs:
		if is_instance_valid(chair) and not chair.dead:
			list.append({"at":chair.global_position,"c":Prism.LILAC,"r":1.33,"e":0.87})
	return list


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var gleam_from: Vector3 = jet.from
		var gleam_to: Vector3 = jet.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if quiet else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*4.0-gleam_phase,1.0)<0.21
			var facet_p := gleam_from.lerp(gleam_to,facet_u)
			out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("fff5ca") if facet_lit else Color("cca0ed"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	# A hanging bracket and a retaining hook mark each armed site.
	if spec.form=="wall":
		for hoist: Dictionary in gates:
			if hoist.mode!="park":
				continue
			var hoist_axis := flat_aim().cross(UP)
			var hoist_top: Vector3 = hoist.at+UP*0.713
			Ink.line(out,hoist_top-hoist_axis*0.44,hoist_top+hoist_axis*0.44,0.152,Chair.OAK,0.61)
			for hoist_sign: int in [-1,1]:
				var hoist_join := hoist_top+hoist_axis*(0.384*hoist_sign)
				Ink.line(out,hoist_join,hoist_join-UP*0.488,0.066,Chair.GOLD,1.18)
				Ink.line(out,hoist_join-UP*0.488,hoist_join-UP*0.573-hoist_axis*(0.187*hoist_sign),0.099,Chair.OAK,0.8)
	for hoist_item: Chair in chairs:
		if not is_instance_valid(hoist_item) or hoist_item.dead or not hoist_item.releasing or hoist_item.harmless:
			continue
		var hoist_at := hoist_item.global_position
		for hoist_i: int in 5:
			var hoist_ray := Vector3.RIGHT.rotated(UP,TAU*hoist_i/5.0)
			var hoist_p := hoist_at+hoist_ray*0.22
			Ink.line(out,hoist_p,hoist_p+UP*0.249+hoist_ray*0.044,0.064,Prism.LILAC,1.21)
	var t := 0.0 if quiet else age
	if not trap.is_empty() or not marks.is_empty():
		Prism.paint(self,out)
	if not jet.is_empty():
		Ink.line(out,jet.from,jet.to,0.069,Prism.LILAC,1.08)
	for q: Dictionary in gates:
		Prism._v(out,q.at,0.223,Chair.OAK)
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP,t*3.5+i*TAU/12.0)
			Prism._v(out,q.at+d*0.23+UP*sin(i*0.57+t)*0.094,0.078,Prism.LILAC)
	for chair: Chair in chairs:
		if not is_instance_valid(chair) or chair.dead:
			continue
		chair.paint(out,t)
		if chair.still_s>0.0 and not chair.releasing and is_instance_valid(chair.foe) and is_instance_valid(chair.foe.torso):
			var foot := ground(chair.foe.torso.global_position)
			if not foot.is_finite():
				continue
			for i: int in [-1,1]:
				var side: Vector3 = flat_aim().cross(UP)*0.43*i
				var a := foot+side+UP*0.05
				Ink.line(out,a-flat_aim()*0.39,a+flat_aim()*0.39,0.089,Chair.GOLD,1.31)
