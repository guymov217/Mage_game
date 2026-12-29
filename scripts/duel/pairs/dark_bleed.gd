extends "res://scripts/duel/pairs/loom_wisp.gd"
## A contact cut owns a temporary light-sensitive mark on the wearer.
## Never edit the bleed scalar. The regular wound step consults the mark
## after dressings, freeze and clot rules. No mark can stack with another.
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const KEY := &"ord_dark_bleed"
const RED := Color("c73a5e")
const WINE := Color("642643")
var soaked_marks := {}
var _wait := -1.0


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Night.INK[0],Night.INK[1],WINE,RED],"sparks":[],"light":Color.BLACK,"n":12}


func bolt() -> void:
	var p := throw_body("shadow",budget,_arrived.bind(1.0),_wisp,ev.tip,ev.aim_dir,by_size("wisp_mps"))
	if p!=null:
		Wisp.launch(self,p)


func _wisp(t: float,speed: float) -> Array:
	var out := Night.wisp(t,speed,look,spec.payload,_quiet)
	for i in 6:
		var a := i*2.31+(0.0 if _quiet else t*4.2)
		var pos := Vector3(cos(a)*0.14,sin(a)*0.108,i*0.095-0.12)
		out.append(VoxelShape.cube(pos,0.082-i*0.007,RED if i%2==0 else WINE,0.0))
	return out


func touch_body(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float) -> void:
	if retired or not targetable(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.stone or p.freeze:
		return
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,way,at,"shadow"):
		return
	var h := blow(f,p,at,way,budget*float(cfg.impact)*minf(k,1.0),"shadow","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"dusk_nick",get_instance_id())
	var bite := 0.01*float(Tuning.arr("blades.cut_depth_cm")[0])
	h.set_meta(&"depth_k",clampf(8.0*bite,0.09,0.23))
	SpellHits.set_edge(h,way.cross(UP).normalized()*minf(0.099,float(cfg.pit_m)*2.0))
	_wait = age+0.2
	# Keep the physical cut, its edge and flesh rule. Let LoomWisp
	# settle the pressure and coat reply only after the actual wound.
	_watch_wisp(h,f,p,{"at":h.point,"dir":way,"k":k})


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not is_instance_valid(source) or not is_instance_valid(f) or not is_instance_valid(p) or f==source or p.fighter!=f:
		return
	var own: bool = h.get_meta(&"dusk_nick",0)==get_instance_id()
	if own:
		var receipt: Dictionary = _wisp_hits.waiting.get(h,{})
		if receipt.get("f")!=f or receipt.get("p")!=p or not eligible(f) or h.caster_id!=source.slot or not robe_contact(result):
			return
	if not own and (spec.form!="imbue" or coat<=0.0 or h.caster_id!=source.slot or h.kind!="cut" or not targetable(f)):
		return
	if not home.can_hit(f) or f is Creature or result.get("cocoon",false) or not Tissue.tissue(result,p):
		return
	var id := f.get_instance_id()
	if soaked_marks.has(id) or (f.has_meta(KEY) and is_instance_valid(f.get_meta(KEY))):
		return
	f.set_meta(KEY,self)
	soaked_marks[id] = {"f":f,"id":id,"end":age+float(cfg.mark_s)*Tuning.f("combo.payload_share"),
		"lit":-1.0,"tick":-1,"dark":false}
	note("nick",id)


func _dark(q: Dictionary) -> bool:
	var f: Fighter = q.f
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or age>=float(q.end) or age<float(q.lit) or Reveal.marked(f):
		return false
	var frame := Engine.get_physics_frames()
	if frame!=int(q.tick):
		q.tick = frame
		var pos := f.torso.global_position
		q.dark = Plot.lux(self,pos)<Tuning.f("combo.dark_bleed.lux")
		if not q.dark:
			for plume_: Dictionary in mounts:
				if plume_.alive and age>=float(plume_.armed) and plume_.kind in ["wall","raise","burst","nova"]:
					if pos.distance_to(plume_.at)<=float(plume_.r) and sees(plume_.at,pos):
						q.dark = true
						break
	return q.dark


func in_shade(p: VoxelPart) -> bool:
	if retired or p.missing or p.severed or p.stone or not is_instance_valid(p.fighter):
		return false
	var id := p.fighter.get_instance_id()
	return soaked_marks.has(id) and _dark(soaked_marks[id])


func _free_mark(q: Dictionary) -> void:
	soaked_marks.erase(q.id)
	if is_instance_valid(q.f) and q.f.has_meta(KEY) and q.f.get_meta(KEY)==self:
		q.f.remove_meta(KEY)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	for q: Dictionary in soaked_marks.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var pos: Vector3 = q.f.torso.global_position
		var near_ := Geometry3D.get_closest_point_to_segment(pos,a,b)
		if skin==q.f or (near_.distance_to(pos)<=width+0.55 and sees(near_,pos)):
			q.lit = age+float(cfg.light_s)
			note("lit",q.id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="light":
		lit_segment(at,at+UP*0.93,r,null)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in soaked_marks.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not q.f.has_meta(KEY) or q.f.get_meta(KEY)!=self:
			_free_mark(q)


func busy() -> bool:
	return super() or not soaked_marks.is_empty() or age<_wait


func retire() -> void:
	for q: Dictionary in soaked_marks.values():
		_free_mark(q)
	super()


func _exit_tree() -> void:
	# A room can quit the cast directly between ticks. A surviving
	# fighter must not keep a dead reference or lose a newer mark.
	for q: Dictionary in soaked_marks.values():
		_free_mark(q)
	super()


func paint(out: Array) -> void:
	super(out)
	var phase := 0.0 if _quiet else age*1.23
	for q: Dictionary in mounts:
		var k := clampf((age-float(q.start))*4.1,0.16,1.0)
		var height := 2.61 if q.kind=="raise" else (1.75 if q.kind=="wall" else 0.84)
		var r := minf(float(q.r),1.54)
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/5.0)
			for j in 7:
				var u := float(j)/6.0
				var stem := d.rotated(UP,u*0.89)*r*(0.27+0.51*absf(sin(phase+u*3.4)))
				var a: Vector3 = q.foot+UP*(0.08+u*height*k)+stem
				out.append(VoxelShape.cube(a,k*(0.11+0.102*sin(PI*u)),WINE if j==5 else Night.INK[(j+i)%2],0.0))
				if j==4:
					out.append(VoxelShape.cube(a-d*0.156,0.087,RED,0.0))
	for q: Dictionary in soaked_marks.values():
		if not is_instance_valid(q.f) or not q.f.alive:
			continue
		var heavy := _dark(q)
		for p: VoxelPart in q.f.parts:
			if not is_instance_valid(p) or p.bleed+p.artery<=0.0 or p.missing or p.severed:
				continue
			var lip := p.to_global(Vector3(p.half_ext.x,0,0))
			for n: int in (4 if heavy else 1):
				var step := fposmod(phase*1.7+float(n)/4.0,1.0)
				var at := lip-UP*step*(0.48 if heavy else 0.09)
				out.append(VoxelShape.cube(at,0.069 if heavy else 0.042,RED if n==0 else WINE,0.0))
