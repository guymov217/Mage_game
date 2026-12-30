extends "res://scripts/duel/pairs/gravity_cast.gd"
## Only the warning is locked. A fallen hat, a raised wand, a crouch or a
## taller iron object can change the winning point right up to the fall.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Wire := preload("res://scripts/duel/pairs/arc_path.gd")
const Ground := preload("res://scripts/duel/pairs/ground_arc.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("ffd63d")
const HOT := Color("fffad6")
var remaining := 0
var next_check := 0.0
var quiet := false


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	remaining = Tuning.i("lightning.chain_links")
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[GOLD,Chart.RIFT],"sparks":[HOT,GOLD],"light":GOLD,"n":11}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _in_disc(q: Dictionary,a: Vector3) -> bool:
	return a.y>=q.at.y and a.y<q.at.y+float(cfg.drop_m) and (a-q.at).slide(UP).length()<=float(q.r)


func _consider(q: Dictionary,best: Dictionary,f: Fighter,p: VoxelPart,a: Vector3,kind: String) -> void:
	if a.y<=float(best.y) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or not _in_disc(q,a):
		return
	if not sees(q.at+UP*0.14,p.global_position) or not sees(a,Vector3(a.x,q.at.y+float(cfg.drop_m),a.z)):
		return
	best.merge({"at":a,"y":a.y,"kind":kind,"f":f,"p":p},true)


func _body(q: Dictionary,best: Dictionary,f: Fighter,forecast: bool) -> void:
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.alive_count<=0:
			continue
		var basis_y := p.global_transform.basis.transposed()*UP
		var top := p.global_position.y+p.half_ext.dot(basis_y.abs())
		if top<=float(best.y):
			continue
		# Use surviving body voxels rather than a static head height.
		if forecast:
			_consider(q,best,f,p,p.global_position+UP*(top-p.global_position.y),"body")
			continue
		var base := p.global_transform
		var local := p.local_positions()
		var highest := Vector3(0,-INF,0)
		for i: int in p.alive.size():
			if not p.alive[i]:
				continue
			var pos := base*local[i]
			if pos.y>highest.y and _in_disc(q,pos):
				highest = pos
		_consider(q,best,f,p,highest,"body")
	if f is Creature:
		return
	for w: Wizard in court.wizards:
		if not is_instance_valid(w) or w.f!=f:
			continue
		var wand := w.held_wand()
		if is_instance_valid(wand):
			var hand: VoxelPart = f.arm[w.wand_side()].fore
			_consider(q,best,f,hand,wand.tip_world(),"wand")
		var hat := w.hat
		if not is_instance_valid(hat) or hat.flown or not is_instance_valid(hat.mi) or not is_instance_valid(f.head) or hat.ad.get("alive",0)<=0:
			break
		# Use the same live head frame as the scorch receiver. The visual
		# MultiMesh can be interpolated or a frame behind the rigid body.
		if hat.head!=f.head or not (f.head.get_meta("armor",[]) as Array).any(func(ad):return is_same(hat.ad,ad)):
			continue
		var skin := ClothLayer.hat_surface(f,false)
		var crown := f.head.to_global(Vector3(0.0,hat.top_local,0.0))
		if skin!=null:
			crown = Vector3(0,-INF,0)
			var basis_ := f.head.global_transform
			for i: int in skin.lay.n:
				if skin.opened(i):
					continue
				var a: Vector3 = basis_*skin.lay.pos[i]
				if a.y>crown.y and _in_disc(q,a):
					crown = a
		_consider(q,best,f,f.head,crown,"hat")
		break


func _highest(q: Dictionary,forecast := false) -> Dictionary:
	var best := {"y":-INF,"at":q.at,"kind":"floor","f":null,"p":null}
	for f: Fighter in others():
		if eligible(f,q.single) and flat_gap(f,q.at)<=float(q.r)+1.14:
			_body(q,best,f,forecast)
	for prop: Breakable in Breakable.all:
		if not is_instance_valid(prop) or prop.broken or prop.collision_layer==0 or prop.is_queued_for_deletion() or not prop.is_inside_tree() or prop.get_world_3d()!=get_world_3d() or prop.kind not in Wire.Pulse.METALS:
			continue
		var box := Growth.box_of(prop)
		var top := box.get_center()
		top.y = box.end.y
		if top.y<=float(best.y) or not _in_disc(q,top):
			continue
		var air := top+UP*0.04
		# A tall conductor can hide its own crown. Ignore only its body on approach.
		var approach := PhysicsRayQueryParameters3D.create(q.at+UP*0.13,air,MASK,[prop.get_rid()])
		if sees(air,Vector3(air.x,q.at.y+float(cfg.drop_m),air.z)) and get_world_3d().direct_space_state.intersect_ray(approach).is_empty():
			best = {"y":top.y,"at":top,"kind":"rod","f":null,"p":null}
	return best


func _burn(q: Dictionary,f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,link: bool) -> bool:
	if not eligible(f,q.single) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f or p.has_meta(&"ord_rubber_carom"):
		return false
	var h := blow(f,p,a,d,budget*float(cfg.hit_k)*k,"lightning","burn")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"current_link",link)
	h.charge_e = float(cfg.charge)*k
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power),0.47,1.0))
	var way := d.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	var look := {"kind":"plaster","colors":[HOT,GOLD,Chart.GEM],"emit":0.71,"size":0.062,"fill":0.12,"climb_s":0.088,"burn_s":0.16,"linger_s":0.31}
	var speed := float(cfg.push_mps)*clampf(sqrt(spec.power*k),0.42,1.04)
	pay_off(f,way,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"lightning")
	var span := control(f,float(cfg.limp_s)*clampf(k,0.62,1.0))
	if span>0.0:
		f.stagger = maxf(f.stagger,span)
		note("limp",f.get_instance_id())
	if not link:
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
	else:
		note("linked",f.get_instance_id())
	return true


func _links(q: Dictionary,pick: Dictionary) -> void:
	if q.single!=0 or remaining<=0:
		return
	var current := {"at":pick.p.global_position,"f":pick.f}
	var pool := Wire.conductors(self,current.at)
	while remaining>0:
		var choices := []
		for site: Dictionary in pool:
			if site.has("f") and (not eligible(site.f) or struck.has(site.f.get_instance_id())):
				continue
			if site.has("prop") and site.prop==current.get("prop"):
				continue
			choices.append(site)
		var target := Wire.nearest(self,choices,current.at,Tuning.f("lightning.chain_range_m"),Vector3.ZERO,current)
		if target.is_empty():
			return
		pool.erase(target)
		remaining -= 1
		var hit := Wire.segment(self,current.at,target.at,current,target,true)
		q.strokes.append([current.at,hit.at])
		if hit.kind not in ["wet","body","pool","metal"]:
			return
		if is_instance_valid(hit.f) and not _burn(q,hit.f,hit.part,hit.at,(hit.at-current.at).normalized(),Tuning.f("combo.chain_link_share"),true):
			return
		current = hit


func _open(q: Dictionary) -> void:
	if q.lifted:
		return
	var at: Vector3 = q.at
	var floor_at := ground(at)
	if not floor_at.is_finite() or absf(floor_at.y-at.y)>0.16 or not sees(at+UP*0.08,at+UP*float(cfg.drop_m)):
		note("roof",at)
		return
	var pick := _highest(q)
	var point: Vector3 = pick.at
	var high := Vector3(point.x,at.y+float(cfg.drop_m),point.z)
	var stop := Ground.stop(court,high,point)
	if stop.is_finite():
		note("grounded",stop)
		return
	q["end"] = age+float(cfg.span_s)
	q["strokes"] = [[high,point],[point,Vector3(point.x,at.y+0.05,point.z)]]
	fields.append(q)
	note("landed",at)
	note("peak",pick.kind)
	cue("fuse_spit",point)
	splash(point,UP,12,2.64,0.055,[GOLD,HOT,Chart.GEM],0.55)
	if pick.kind=="rod":
		note("earthed",point)
		return
	if pick.kind=="floor":
		return
	var p: VoxelPart = pick.p
	var f: Fighter = pick.f
	var a := p.global_position if pick.kind!="body" else point
	if not _burn(q,f,p,a,Vector3.DOWN,q.k,false):
		return
	if pick.kind=="hat" and ClothLayer.on():
		var surface := ClothLayer.hat_surface(f)
		if surface!=null:
			var local := f.head.to_local(point)
			ClothLayer.current._op(f,surface,"scorch",{"c":ClothLayer._q3(local),"r":0.088})
			note("singed",point)
	_links(q,pick)


func after(_dt: float) -> void:
	if age<next_check:
		return
	next_check = age+float(cfg.read_s)
	for q: Dictionary in marks:
		if not q.lifted:
			q["preview"] = _highest(q,true).at


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="earth":
		return
	for q: Dictionary in marks.duplicate():
		if (q.at-at).slide(UP).length()<=r+0.31 and absf(q.at.y-at.y)<=float(cfg.drop_m):
			marks.erase(q)
			note("grounded",at)


func _zig(out: Array,a: Vector3,b: Vector3) -> void:
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.RIGHT if absf(axis.y)>0.88 else UP).normalized()
	var prev := a
	for j in 9:
		var u := (j+1.0)/9.0
		var next := a.lerp(b,u)+side*((0.12 if j%2 else -0.14)*sin(PI*u))
		Ink.line(out,prev,next,0.082,GOLD,1.18)
		if j%3==1:
			Ink.line(out,next,next+side*0.23+UP*0.15,0.048,HOT,1.42)
		prev = next


func paint(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("f7a440"),Color("fffbda"),1)
	if retired:
		return
	for q: Dictionary in marks:
		var u := clampf((age-float(q.born))/Tuning.f("combo.gravity_drop_delay_s"),0.0,1.0)
		Chart._sign(out,q.at,q.r,u,Chart.GEM if q.lifted else GOLD,true)
		if q.lifted:
			continue
		var peak: Vector3 = q.get("preview",q.at+UP*0.3)
		for i in 5:
			var axis := Vector3.RIGHT.rotated(UP,TAU*i/5.0)
			var foot: Vector3 = q.at+axis*q.r*0.74+UP*0.04
			var pulse := u if quiet else fposmod(u*1.84+0.2*i,1.0)
			var a := foot.lerp(peak,pulse)
			Ink.line(out,a,a.lerp(peak,0.23),0.051,GOLD,0.85)
			Ink.line(out,peak+axis*0.18,peak+UP*(0.14+u*0.36),0.054,HOT,0.91)
	for q: Dictionary in fields:
		for stroke: Array in q.strokes:
			_zig(out,stroke[0],stroke[1])
	var rest := marks
	marks = []
	Chart.paint(self,out)
	marks = rest
