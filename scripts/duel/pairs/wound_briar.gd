extends "res://scripts/duel/pairs/scar_dart.gd"
## Only a confirmed cut can host a shoot. The physical stem follows
## that part's local surface, so the defender can cut it after moving.
const Rim := preload("res://scripts/duel/pairs/wing_etch.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const GREEN := Color("438143")
const LIME := Color("b8e457")
const STEM := &"ord_wound_briar"
var shoots := {}
var planted := 0
var jet_due := 0.0


func eligible(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func release_look() -> Dictionary:
	return {"chunks":[INK[1],INK[2]],"light":LIME,"sparks":[GREEN,INK[3]],"n":14}


func _arrow(t: float,v: float) -> Array:
	var out := super(t,v)
	for i in 5:
		var d := UP.rotated(Vector3.BACK,TAU*i/5.0+(0.0 if calm else 2.16*t))
		var a := Vector3.BACK*0.22+d*0.056
		Rim.line(out,a,a+d*0.16-Vector3.BACK*0.18,0.083,GREEN)
		out.append(VoxelShape.cube(a+d*0.18-Vector3.BACK*0.23,0.053,LIME,0.84))
	return out


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	if not is_instance_valid(f) or not eligible(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return
	if spec.form=="imbue" and not f is Creature:
		var best := float(cfg.reply_m)
		for side: String in ["L","R"]:
			if not f.arm.has(side):
				continue
			var hand: VoxelPart = f.arm[side].fore
			if not is_instance_valid(hand) or hand.missing or hand.severed:
				continue
			var d := source.torso.global_position.distance_to(hand.global_position)
			if d<best and sees(source.torso.global_position,hand.global_position):
				best = d
				p = hand
				at = hand.global_position
	if spec.form!="beam" or not struck.has(f.get_instance_id()):
		super(f,p,at,dir)
		jet_due = age+float(cfg.jet_s)
		return
	if age<jet_due or f is Creature or p.has_meta(STEM) or warded(f,dir,at,"blood"):
		return
	jet_due = age+float(cfg.jet_s)
	var h := blow(f,p,at,dir,budget*0.115,"blood","cut")
	if h==null:
		return
	h.wet = float(Grammar.element("blood").wet)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"red_eye",get_instance_id())
	h.set_meta(&"depth_k",by_size("depth")*Tuning.f("blood.power")*0.38)
	SpellHits.set_edge(h,dir.cross(UP).normalized()*0.087)


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if h.get_meta(&"red_eye",0)!=get_instance_id() or not is_instance_valid(f) or not eligible(f):
		return
	if result.get("armor",false) or int(result.get("armor_hit",0))>0:
		note("plate",f.get_instance_id())
		return
	super(h,f,p,result)


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if retired or planted>=int(cfg.seed_n) or not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.has_meta(STEM):
		return
	if not f is Creature and (SpellHits.cauterized(p) or p.has_meta(&"ord_steel_stitch")):
		return
	var lp := p.to_local(at).clamp(-p.half_ext,p.half_ext)
	var normal := lp.normalized()
	if normal.is_zero_approx():
		normal = p.global_basis.inverse()*(-flat_aim())
	var a := p.to_global(lp)
	var b := a+(p.global_basis*normal).normalized()*float(cfg.length_m)
	if not sees(a,b):
		return
	if not f is Creature:
		var room_left := maxf(0.0,Tuning.f("blades.wound_bleed_cap")-p.bleed)
		p.bleed += minf(room_left,float(cfg.nick)*minf(1.0,spec.power))
		p.open_wound(lp,normal,false)
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p,0.19)
	var shape := CylinderShape3D.new()
	shape.height = 0.094
	shape.radius = float(cfg.width_m)
	var wood := Breakable.make(self,"","wood",a,0.0,shape,UP*0.047,[],{},false,float(cfg.wood_hp_k))
	wood.has_chunk_model = false
	wood.pid = 1000000+posmod(int(cast_id),1000000)*64+planted
	# The twig catches projectiles. Walking into it cannot pin its
	# wearer to an invisible wall or shove a nearby teammate.
	for body: Fighter in Growth.bodies():
		for part: VoxelPart in body.parts:
			if is_instance_valid(part):
				wood.add_collision_exception_with(part)
	var q := {"f":f,"p":p,"wood":wood,"pid":wood.pid,"lp":lp,"axis":normal,"a":a,"b":b,"born":age,"next":age+1.0,
		"end":age+Tuning.f("combo.blood_nature.s"),"walk":0.0,"last":f.torso.global_position}
	shoots[p.get_instance_id()] = q
	p.set_meta(STEM,self)
	planted += 1
	_pose(q)
	note("sprout",p)
	cue("root_creep",a)


func pins_cut(p: VoxelPart) -> bool:
	if retired or not is_instance_valid(p) or not p.has_meta(STEM) or p.get_meta(STEM)!=self:
		return false
	var q: Dictionary = shoots.get(p.get_instance_id(),{})
	if q.is_empty() or not Garden.opponent(self,q.f) or SpellHits.cauterized(p):
		return false
	return age<float(q.end) and p.fighter==q.f and not p.severed and not p.missing and p.bleed>0.0 and not p.has_meta(&"ord_steel_stitch") and is_instance_valid(q.wood) and not q.wood.broken


func _pose(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	var a := p.to_global(q.lp)
	var d: Vector3 = (p.global_basis*q.axis).normalized()
	var height := lerpf(0.094,float(cfg.length_m),clampf((age-float(q.born))*2.78,0.0,1.0))
	var wood: Breakable = q.wood
	wood.global_transform = Transform3D(Basis(Quaternion(UP,d)),a)
	(wood.whole_shape.shape as CylinderShape3D).height = height
	wood.whole_shape.position = UP*height*0.5
	q.a = a
	q.b = a+d*height


func _remove(id: int,why: String) -> void:
	var q: Dictionary = shoots[id]
	shoots.erase(id)
	if is_instance_valid(q.p) and q.p.has_meta(STEM) and q.p.get_meta(STEM)==self:
		q.p.remove_meta(STEM)
	if is_instance_valid(Matter.current) and Matter.current.props.has(q.pid):
		if Matter.current.surface.fires.has(q.pid):
			Matter.current.surface._out(q.pid)
		Matter.current.props.erase(q.pid)
	if is_instance_valid(q.wood) and not q.wood.broken and q.wood.is_inside_tree():
		q.wood.away()
	note(why,id)


func _widen(q: Dictionary) -> void:
	q.next += 1.0
	var p: VoxelPart = q.p
	var k := Tuning.f("combo.payload_share")*clampf(float(spec.power),0.51,1.15)
	if float(q.walk)>=float(cfg.scratch_m):
		k *= 1.0+float(cfg.scrape_k)
		note("scratched",q.walk)
	q.walk = 0.0
	if q.f is Creature:
		var at := p.to_global(q.lp)
		var way := (p.global_position-at).normalized()
		var h := blow(q.f,p,at,way if not way.is_zero_approx() else flat_aim(),budget*float(cfg.chip_k)*k,"nature","cut")
		if h==null:
			return
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.pit_m)*k)
	else:
		var extra := Tuning.f("combo.blood_nature.widen")*k
		p.bleed += minf(extra,maxf(0.0,Tuning.f("blades.wound_bleed_cap")-p.bleed))
	note("widened",p)
	splash(q.b,UP,5,0.94,0.048,[INK[2],INK[3],GREEN],0.57)


func work(dt: float) -> void:
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	super(dt)
	for id: int in shoots.keys():
		var q: Dictionary = shoots[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not Garden.opponent(self,q.f) or not is_instance_valid(q.p) or q.p.severed or q.p.missing or q.p.fighter!=q.f or not is_instance_valid(q.wood) or q.wood.broken:
			_remove(id,"gone")
			continue
		if not q.f is Creature and (not pins_cut(q.p) or SpellHits.cauterized(q.p)):
			_remove(id,"sealed")
			continue
		var step: float = q.f.torso.global_position.distance_to(q.last)
		if step>float(cfg.leash_m):
			_remove(id,"lost")
			continue
		q.last = q.f.torso.global_position
		q.walk += step
		_pose(q)
		if age>=float(q.next) and not q.p.has_meta(&"cocoon_dry") and not q.p.has_meta(&"rime_stump"):
			_widen(q)


func _cut_stem(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for id: int in shoots.keys():
		var q: Dictionary = shoots[id]
		if not is_instance_valid(q.wood) or q.wood.broken:
			continue
		var hit := Geometry3D.get_closest_points_between_segments(a,b,q.a,q.b)
		if hit[0].distance_to(hit[1])>r+float(cfg.width_m):
			continue
		var skip: Array[RID] = [q.wood.get_rid()]
		var query := PhysicsRayQueryParameters3D.create(hit[0],hit[1],MASK,skip)
		query.hit_from_inside = true
		if hit[0].distance_to(hit[1])>0.001 and not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		_remove(id,why)
		cue("root_snap",hit[1])
		splash(hit[1],UP,9,1.51,0.062,[GREEN,INK[1],LIME],0.63)


func flame(at: Vector3,r: float) -> void:
	_cut_stem(at,at+UP*0.06,r,"burnt")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_cut_stem(a,b,r,"excised")


func busy() -> bool:
	return super() or not shoots.is_empty()


func retire() -> void:
	for id: int in shoots.keys():
		_remove(id,"released")
	super()


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,LIME if filament%3==1 else Color("ffeba5"),1.09)
		_paint_wound_briar_contacts(out)
		return
	if spec.form=="wall" and not retired and not line.is_empty():
		var gate_axis := flat_aim().cross(UP)
		var elevation := clampf(age/maxf(0.01,float(cfg.arm_s)),0.13,1.0)
		for site: Dictionary in line:
			var root_point: Vector3 = site.at+UP*0.07
			var wing := gate_axis*clampf(float(site.r),0.69,1.0)
			var sway := 0.0 if calm else sin(age*4.6+root_point.dot(gate_axis)*2.0)
			var joint_point := root_point
			for whorl: int in 7:
				var twist := 0.11*sin(1.14*whorl+sway*0.31)
				var node_point := root_point+UP*elevation*(whorl+1)*0.238+wing*twist
				var leaf_dir := wing*(1.0 if whorl%2 else -1.0)
				var barb_end := node_point+leaf_dir*(0.34-0.023*whorl)+UP*elevation*0.12
				Ink.line(out,joint_point,node_point,0.11,GREEN,0.39)
				Ink.line(out,node_point,barb_end,0.075,LIME,0.58)
				Ink.line(out,barb_end,barb_end-UP*elevation*0.16,0.057,INK[2],0.95)
				joint_point = node_point
			out.append(VoxelShape.cube(joint_point,0.15,INK[2],0.68))
		_paint_wound_briar_contacts(out)
		return
	super(out)
	_paint_wound_briar_contacts(out)


func _paint_wound_briar_contacts(out: Array) -> void:
	var t := 0.0 if calm else age
	for q: Dictionary in shoots.values():
		var a: Vector3 = q.a
		var b: Vector3 = q.b
		var d := a.direction_to(b)
		if d.is_zero_approx():
			continue
		var x := d.cross(UP if absf(d.y)<0.91 else Vector3.RIGHT).normalized()
		Rim.line(out,a,b,float(cfg.width_m)*1.41,GREEN)
		for j in 6:
			var side := x.rotated(d,2.39*j+sin(3.6*t)*0.16)
			var joint := a.lerp(b,0.12+0.154*j)
			var end := joint+side*0.129-d*0.047
			Rim.line(out,joint,end,0.065,INK[2])
			out.append(VoxelShape.cube(end,0.05,LIME,0.64))
		Rim.line(out,b,b+d*0.096+x*0.093,0.064,GREEN)
		Rim.line(out,b+d*0.096+x*0.093,b+d*0.031+x*0.18,0.053,LIME,0.64)
