extends "res://scripts/duel/pairs/root_gate.gd"
## A hedge grows from the blood that actually flowed. A new shin
## scratch cannot count as a pre-existing wound on this same contact.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Wood := preload("res://scripts/duel/pairs/grove_wood.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
const DRINK := &"ord_red_hedge"
const ROSE := Color("bf173c")
const RUST := Color("761c2c")
const TIP := Color("ff966a")
var stand: Wood
var sips := {}
var consumed := 0
var scars := {}
var full_height := 0.0
var next_scan := 0.0
var fence_at := INF
var underfoot := false


func start() -> void:
	stand = Wood.new(self)
	full_height = float(cfg.height_m)
	court.hits.landed.connect(_scratch)
	super()


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[ROSE,TIP],"light":ROSE,"n":16}


func valid(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _scratch(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not scars.has(h.get_instance_id()):
		return
	var contact: Dictionary = scars[h.get_instance_id()]
	scars.erase(h.get_instance_id())
	if contact.h!=h or not Garden.opponent(self,f) or f is Creature or not is_instance_valid(p) or p.fighter!=f or contact.p!=p or contact.f!=f:
		return
	if result.is_empty() or result.get("blocked",false) or result.get("stopped",false) or result.get("cocoon",false) or result.get("clot",false) or result.get("deflected",false) or p.stone or p.severed or p.missing:
		return
	# Only cuts already open before this particular accepted hit can feed it.
	_drink(f,contact.cuts)
	if not Tissue.tissue(result,p) or result.get("armor",false) or SpellHits.cauterized(p):
		return
	p.bleed += minf(0.3*Tuning.f("combo.payload_share"),maxf(0.0,Tuning.f("blades.wound_bleed_cap")-p.bleed))
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p,0.18)
	note("scratched",p)


func _drink(f: Fighter,before: Array) -> void:
	var cuts := []
	for p: VoxelPart in before:
		if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.has_meta(DRINK):
			continue
		if p.bleed+p.artery<=0.0 or p.has_meta(&"cocoon_dry") or p.has_meta(&"rime_stump") or SpellHits.cauterized(p):
			continue
		cuts.append(p)
	if cuts.is_empty():
		note("clean",f.get_instance_id())
		return
	var rate := minf(Tuning.f("combo.nature_blood.drink"),Tuning.f("blades.wound_bleed_cap")/cuts.size())
	for p: VoxelPart in cuts:
		p.set_meta(DRINK,self)
		sips[p.get_instance_id()] = {"f":f,"p":p,"until":age+float(cfg.drain_s),"rate":rate,"counted":false}
	note("offered",cuts.size())


func sap_flow(p: VoxelPart,dt: float) -> float:
	if retired or dt<=0.0 or not is_instance_valid(p) or not is_instance_valid(source) or not source.alive:
		return 0.0
	var q: Dictionary = sips.get(p.get_instance_id(),{})
	if q.is_empty() or not p.has_meta(DRINK) or p.get_meta(DRINK)!=self or age>=float(q.until) or p.severed or p.missing or p.fighter!=q.f:
		return 0.0
	if p.bleed+p.artery<=0.0 or not Garden.opponent(self,q.f) or SpellHits.cauterized(p) or p.has_meta(&"cocoon_dry") or p.has_meta(&"rime_stump"):
		_release_sip(p.get_instance_id())
		return 0.0
	if not q.counted:
		consumed += 1
		q.counted = true
		note("drank",consumed)
	return float(q.rate)*minf(1.0,(float(q.until)-age)/dt)


func _release_sip(id: int) -> void:
	var p: VoxelPart = sips[id].p
	sips.erase(id)
	if is_instance_valid(p) and p.has_meta(DRINK) and p.get_meta(DRINK)==self:
		p.remove_meta(DRINK)


func _reserve() -> bool:
	if stand.cover==null:
		stand._wall()
		var host: Node = self
		if has_meta(&"rolled_receipt") and is_instance_valid(get_parent()):
			host = get_parent()
		host.set_meta(&"briar_cover",stand.cover)
	return is_instance_valid(stand.cover) and not stand.cover.done and not stand.cover.is_queued_for_deletion() and not stand._room_full()


func _seed(a: Vector3,wide := 1.0) -> void:
	if not a.is_finite() or stand.planted>=int(cfg.trees_n) or not _reserve():
		return
	var previous := stand.planted
	stand.seed(a,wide)
	if stand.planted==previous:
		return
	var s: Dictionary = stand.trees.back()
	s.tall = full_height
	s["goal"] = full_height
	note("seed",a)


func _clear_to_grow(s: Dictionary,h: float) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(float(s.width)*0.96,h-0.12,float(s.width)*0.96)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY,s.at+UP*(h+0.12)*0.5)
	query.collision_mask = MASK|VoxelPart.LAYER_BODY
	if is_instance_valid(s.body):
		var skip: Array[RID] = [s.body.get_rid()]
		query.exclude = skip
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()


func _feed(dt: float) -> void:
	var cap := minf(float(cfg.top_m),float(cfg.height_m)+consumed*Tuning.f("combo.nature_blood.height_per_wound"))
	if cap>full_height:
		full_height = cap
		note("height",cap)
	for s: Dictionary in stand.trees:
		if float(s.goal)<cap and _clear_to_grow(s,cap):
			s.goal = cap
		if float(s.tall)>=float(s.goal):
			continue
		var h := minf(float(s.goal),float(s.tall)+dt*3.61)
		if not _clear_to_grow(s,h):
			continue
		s.tall = h
		if is_instance_valid(s.body) and not s.body.broken:
			var c: CollisionShape3D = s.body.whole_shape
			var cyl := c.shape as CylinderShape3D
			cyl.height = h*float(s.rise)
			c.position = UP*cyl.height*0.5


func wall() -> void:
	super()
	fence_at = next_post


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.46):
		posts.append(a)
		next_post = age+float(cfg.arm_s)
		fence_at = next_post


func _sites() -> void:
	if not trap.is_empty():
		super()
	if age<fence_at or posts.is_empty():
		return
	for a: Vector3 in posts:
		var before := stand.planted
		_seed(a,1.38 if spec.form=="raise" else 1.0)
		if stand.planted==before:
			_probe(a,{})
	posts.clear()
	fence_at = INF


func _visible(s: Dictionary,a: Vector3,b: Vector3) -> bool:
	if a.distance_squared_to(b)<0.0001:
		return true
	var skip: Array[RID] = []
	if is_instance_valid(s.get("body")):
		skip.append(s.body.get_rid())
	var q := PhysicsRayQueryParameters3D.create(a,b,MASK,skip)
	q.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _probe(a: Vector3,s: Dictionary) -> void:
	for f: Fighter in others():
		var r := float(cfg.post_m if spec.form=="wall" else cfg.tower_m)
		if not valid(f) or struck.has(f.get_instance_id()) or flat_gap(f,a)>r:
			continue
		var p := _shin(f,a)
		if not is_instance_valid(p) or not _visible(s,a+UP*0.26,p.global_position):
			continue
		if not warded(f,flat_aim(),p.global_position,"nature"):
			_thrust(f,p,flat_aim(),0.86)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
	elif spec.form=="beam":
		_race(feet_point(),p.global_position,k,false)
	else:
		super(f,p,from,k)


func _thrust(f: Fighter,p: VoxelPart,d: Vector3,k: float) -> void:
	if not valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or struck.has(f.get_instance_id()):
		return
	var cuts := Suture.wounds(f)
	var way := (d+UP*0.47).normalized()
	var h := blow(f,p,p.global_position,way,budget*0.32*k,"nature","blunt")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*k)
	if not f is Creature:
		scars[h.get_instance_id()] = {"h":h,"f":f,"p":p,"cuts":cuts}
	note("thorn",p)
	var dust := Hand.print_of()
	dust.colors = [Leaf.BARK[1],ROSE,TIP]
	pay_off(f,way,float(cfg.lift_mps)*k/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var a: Vector3 = q.road[-1]
	var r := float(cfg.burst_m if q.full else cfg.tip_m)
	for f: Fighter in others():
		if spec.form=="bolt" and not struck.is_empty():
			break
		if not valid(f) or struck.has(f.get_instance_id()) or flat_gap(f,a)>r:
			continue
		var p := _shin(f,a)
		if is_instance_valid(p) and sees(a+UP*0.12,p.global_position) and not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)
			if spec.form=="bolt":
				break
	if struck.is_empty():
		return
	match spec.form:
		"burst","rune","nova":
			if underfoot:
				return
			underfoot = true
			var mid := feet_point() if spec.form=="nova" else a
			for p: Vector3 in ring(12,float(cfg.ring_r),mid):
				_seed(p)
		"bolt","beam":
			var last: Vector3 = q.road[0]
			for foot: Vector3 in q.road:
				if foot.distance_to(q.road[0])<float(cfg.save_m) or foot.distance_to(a)<0.68 or foot.distance_to(last)<float(cfg.spacing_m):
					continue
				_seed(foot)
				last = foot


func advance(dt: float) -> void:
	super(dt)
	for id: int in sips.keys():
		var q: Dictionary = sips[id]
		if age>=float(q.until) or not is_instance_valid(q.p) or q.p.severed or q.p.missing or not Garden.opponent(self,q.f) or q.p.bleed+q.p.artery<=0.0 or SpellHits.cauterized(q.p) or q.p.has_meta(&"cocoon_dry") or q.p.has_meta(&"rime_stump"):
			_release_sip(id)
	_feed(dt)
	stand.step(dt)
	if age>=next_scan and spec.form in ["wall","raise"]:
		next_scan = age+float(cfg.read_s)
		for s: Dictionary in stand.trees:
			if s.rise>0.19:
				_probe(s.at,s)
	if stand.cover!=null and age>=float(cfg.stand_s)+float(stand.expires)-float(cfg.life_s):
		stand.clear()


func water(at: Vector3,r: float) -> void:
	if not retired:
		stand.water(at,r)


func flame(at: Vector3,r: float) -> void:
	if not retired:
		super(at,r)
		stand.fire(at,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if not retired:
		super(a,b,r)
		stand.cut(a,b,r)


func moving() -> bool:
	return super() or not stand.trees.is_empty() or not sips.is_empty()


func release_all() -> void:
	scars.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_scratch):
		court.hits.landed.disconnect(_scratch)
	for id: int in sips.keys():
		_release_sip(id)
	if stand!=null:
		if is_inside_tree() and is_instance_valid(home) and home.live():
			stand.clear()
		else:
			stand.dispose()
	super()


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,TIP if filament%3==1 else Color("ffeca2"),1.09)
	if retired:
		return
	var t := 0.0 if quiet else age
	for a: Vector3 in posts+([] if trap.is_empty() else [trap.at]):
		for j in 5:
			var d := flat_aim().rotated(UP,TAU*j/5.0)
			var point := a+d*0.32+UP*(0.087+0.04*sin(4.8*t+j))
			Ink.line(out,a+UP*0.063,point,0.105,Leaf.LEAVES[j%4])
			Ink.line(out,point,point+UP*0.19,0.064,ROSE)
	for q: Dictionary in races:
		for i in range(1,q.road.size()):
			var at: Vector3 = q.road[i]+UP*0.05
			Ink.line(out,q.road[i-1]+UP*0.05,at,0.091,Leaf.LEAVES[i%4],0.39)
			if i%3==0:
				var tip: Vector3 = at+q.d.cross(UP)*(0.16 if i%2 else -0.16)+UP*0.11
				Ink.line(out,at,tip,0.064,RUST)
				out.append(VoxelShape.cube(tip,0.079,TIP,0.92))
	for s: Dictionary in stand.trees:
		var at: Vector3 = s.at
		var h := float(s.tall)*float(s.rise)
		var height := UP*h
		var k := clampf((h-float(cfg.height_m))*0.93,0.21,1.0)
		Ink.line(out,at,at+height,float(s.width)*0.8,Leaf.BARK[1].lerp(RUST,k))
		for i in 6:
			var d := flat_aim().rotated(UP,i*2.41)
			var joint := at+height*(0.16+i*0.13)
			var barb := joint+d*float(s.width)*0.69+UP*minf(h*0.24,0.19)
			Ink.line(out,joint,barb,0.113,Leaf.LEAVES[i%4].lerp(ROSE,k))
			Ink.line(out,barb,barb+d*0.082+UP*0.079,0.061,TIP,0.73)
		for i in 3:
			var bud := at+height+flat_aim().rotated(UP,i*TAU/3.0)*0.118
			out.append(VoxelShape.cube(bud,0.142,ROSE,0.56))
	for q: Dictionary in sips.values():
		if q.counted and is_instance_valid(q.p):
			var a: Vector3 = q.p.global_position
			var b := ground(a)
			if b.is_finite():
				for i in 8:
					var u := fposmod(t*2.78+i/8.0,1.0)
					out.append(VoxelShape.cube(a.lerp(b,u),0.064,ROSE,0.82))
