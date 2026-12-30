extends "res://scripts/duel/pairs/root_gate.gd"
## A real wooden object stays where it stood. No furniture or no slot
## still leaves a paid, cuttable root racing over the floor.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Walker := preload("res://scripts/duel/pairs/hinge_guard.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Timber := preload("res://scripts/duel/pairs/iron_stock.gd")
var pile := false
var walkers := []
var taken := {}
var wall_set := false


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	super()


func valid(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _post(at: Vector3) -> void:
	if retired or not at.is_finite() or spec.form=="imbue":
		return
	var cap := int(cfg.max_n) if spec.form=="wall" else 1
	if taken.size()>=cap:
		return
	if not Slots.enough(self):
		note("full")
		return
	var from := at+UP*0.41
	for item: Dictionary in Timber.loose_roots(court,from):
		if taken.has(item.body.get_instance_id()) or float(item.gap)>Tuning.f("combo.nature_animation.reach_m"):
			continue
		var ignore: Array[RID] = [item.body.get_rid()]
		var below := PhysicsRayQueryParameters3D.create(item.at+UP*0.18,item.at-UP*1.42,Stock.MASK,ignore)
		var support := get_world_3d().direct_space_state.intersect_ray(below)
		if support.is_empty() or support.normal.y<0.69:
			continue
		var centre: Vector3 = support.position+UP*float(cfg.seat_m)
		var tool := Walker.new()
		var fitted := tool.fit(self,centre,ignore)
		if not fitted.is_equal_approx(centre) or not Stock.take(item):
			tool.free()
			continue
		tool.base = centre
		tool.length = Tuning.f("combo.nature_animation.reach_m")
		tool.assemble(self,item,centre,flat_aim(),0)
		tool.hp *= Tuning.f("combo.payload_share")
		taken[tool.origin_id] = true
		walkers.append(tool)
		cue("root_snap",centre)
		note("rooted",tool.origin_id)
		return


func nova() -> void:
	var at := feet_point()
	if not at.is_finite():
		return
	_post(at)
	for f: Fighter in others():
		if not valid(f) or flat_gap(f,at)>float(cfg.ring_m):
			continue
		var p := _shin(f,at)
		var d := (f.torso.global_position-at).slide(UP).normalized()
		if p!=null and sees(at+UP*0.15,p.global_position) and not warded(f,d,p.global_position,"nature"):
			_thrust(f,p,d,0.76)


func raise() -> void:
	var a := feet_point()
	_post(a)
	_race(a,ev.lock_point,0.81,false)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		var joint := _shin(f,feet_point())
		_thrust(f,joint if is_instance_valid(joint) else p,flat_aim(),k)
		note("staff",f)
	elif spec.form=="beam":
		_race(feet_point(),p.global_position,k,false)
	else:
		super(f,p,from,k)


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var at: Vector3 = q.road[-1]
	for f: Fighter in others():
		if not valid(f) or struck.has(f.get_instance_id()) or flat_gap(f,at)>float(cfg.burst_m if q.full else cfg.tip_m):
			continue
		var p := _shin(f,at)
		if p!=null and sees(at+UP*0.16,p.global_position) and not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)
	if not told.has("ward"):
		_post(at)


func smash(body: Walker,f: Fighter,p: VoxelPart) -> bool:
	if retired or not is_instance_valid(body.pilot) or not body._enemy(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	if other_gust(f) or fuel_soaked(f) or not is_instance_valid(HitQueue.current):
		return false
	var id := f.get_instance_id()
	var ratio := 1.0
	var j := minf(left_for(f),budget*float(cfg.fight_k)*ratio*body.weight)
	if j<=0.06:
		return false
	var h := HitEvent.new()
	h.caster_id = body.pilot.slot
	h.school = "animation"
	h.spell_name = spec.name
	h.kind = "blunt"
	h.point = p.global_position if f is Creature else _comes_in(p,p.global_position,body.axis)
	h.normal = -body.axis
	h.mass_kg = maxf(0.09,body.kg)
	h.velocity = body.axis*j/h.mass_kg
	h.can_sever = false
	h.set_meta(&"pair",get_meta(&"rolled_receipt",spec.subject+"+"+spec.payload))
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"origin_piece",body.origin_id)
	eats(h,float(cfg.pit_m)*sqrt(ratio*body.weight))
	_given[id] = float(_given.get(id,0.0))+j
	if not home.room.strike(self,f,h,j):
		HitQueue.current.push(h,f,p,j,h.point,cast_id,body.axis)
	if not struck.has(id):
		pay_off(f,body.axis,float(cfg.push_mps)*ratio*body.weight,Hand.print_of(),"animation")
	struck[id] = true
	note("pressure",id)
	note("board",body.origin_id)
	cue("rock_knock",p.global_position)
	return true


func advance(dt: float) -> void:
	for q: Dictionary in races.duplicate():
		_run(q,dt)
	if spec.form=="wall" and not wall_set and age>=float(cfg.arm_s):
		wall_set = true
		for foot: Vector3 in posts:
			_post(foot)
	for tool: Variant in walkers.duplicate():
		if not is_instance_valid(tool) or tool.dead:
			walkers.erase(tool)
		else:
			tool.step(dt)


func moving() -> bool:
	return not walkers.is_empty() or not races.is_empty()


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	for body: Variant in walkers:
		if is_instance_valid(body) and not body.dead and body.global_position.distance_to(at)<=r+0.38 and body._clear(at):
			note("burned",body.origin_id)
			body.retire()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="fire":
		flame(at,r)


func release_all() -> void:
	super()
	for tool: Variant in walkers:
		if is_instance_valid(tool) and not tool.dead:
			tool.retire()
	walkers.clear()


func paint(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,4,Color("c98535"),Color("bcf87c"))
	super(out)
	for tool: Variant in walkers:
		if is_instance_valid(tool) and not tool.dead:
			tool.paint(out,0.0 if quiet else age)
	if spec.form=="imbue" and coat>0.0 and is_instance_valid(ev.caster):
		var at := ev.caster.tip()
		for j in 4:
			var d := Vector3.RIGHT.rotated(UP,TAU*j/4.0)
			Ink.line(out,at,at+d*0.14-UP*0.22,0.053,Leaf.BARK[j])
			Ink.line(out,at+d*0.14-UP*0.22,at+d*0.25-UP*0.19,0.038,Leaf.LEAVES[j],0.45)


# Every surviving post carries a hinged wooden arm. A real
# animated guardian still draws its own swept striking board below.
func _paint_posts(out: Array) -> void:
	if spec.form!="wall":
		super(out)
		return
	var side := flat_aim().cross(UP)
	var phase := 0.0 if quiet else age*4.6
	for foot: Vector3 in posts:
		var pivot := foot+UP*1.42
		var tilt := 0.29+0.12*sin(phase+foot.dot(side))
		var lever := (side+UP*tilt).normalized()
		Ink.line(out,foot+UP*0.76,pivot,0.12,Leaf.BARK[1])
		Ink.line(out,pivot-lever*0.42,pivot+lever*0.42,0.119,Leaf.BARK[3])
		out.append(VoxelShape.cube(pivot-flat_aim()*0.084,0.154,Leaf.LEAVES[3],0.91))
		for i: int in 3:
			var joint := pivot+lever*(0.17+0.095*i)
			Ink.line(out,joint,joint+UP*(0.23+0.069*i),0.088,Leaf.LEAVES[1+i],0.54)
