extends "res://scripts/duel/pairs/door_cast.gd"
## A real conductor can move the exit to the side. It must still be
## there when the charge arrives. A vanished anchor gives a single spark.
const Wire := preload("res://scripts/duel/pairs/arc_path.gd")
const Pulse := preload("res://scripts/duel/pairs/plate_arc.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("ffda4c")
const WHITE := Color("fffada")
var relay := {}
var used_sites := []
var links_left := 0
var traces := []
var angle := 0.0


func start() -> void:
	links_left = Tuning.i("lightning.chain_links")
	super()


func release_look() -> Dictionary:
	return {"chunks":[Lip.JADE,GOLD],"sparks":[WHITE,GOLD],"light":GOLD,"n":13}


func _metal_here(b: Variant) -> bool:
	return is_instance_valid(b) and not b.is_queued_for_deletion() and b.is_inside_tree() and court.is_ancestor_of(b) and not b.broken and (b.collision_layer & MASK)!=0 and b.kind in Wire.Pulse.METALS


func _pool_here(at: Vector3) -> bool:
	for patch: Dictionary in home.water_floor.pools:
		if patch.at.distance_to(at)<0.15 and float(patch.chill)<=0.0 and float(patch.left)>0.0:
			return true
	return false


func _site(at: Vector3) -> Dictionary:
	var best := {}
	var reach := Tuning.f("combo.space_arc.seek_m")
	var from := at+UP*0.84
	for row: Dictionary in Wire.conductors(self,from):
		# The mouth never follows a moving opponent.
		if row.has("f") or not row.at.is_finite():
			continue
		# ArcPath also returns discharge sinks and moving drops. Neither
		# can sponsor this stationary mouth in place of a real conductor.
		if row.has("prop"):
			if not _metal_here(row.prop):
				continue
		elif not row.has("piece") and (row.get("kind","")!="pool" or not _pool_here(row.at)):
			continue
		var pos: Vector3 = row.at
		var off := (pos-at).slide(UP)
		var dist := off.length()
		if dist<0.39 or dist>reach:
			continue
		var h := 0.28 if row.kind=="pool" else clampf(pos.y-at.y,0.4,1.86)
		var target := at+off.normalized()*clampf(dist,2.04,2.93)+UP*h
		if row.has("prop"):
			var body: Breakable = row.prop
			var ray := PhysicsRayQueryParameters3D.create(from,pos,MASK)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or SolidPieces.breakable_of(hit.collider)!=body:
				continue
			pos = hit.position+hit.normal*0.043
			# Leave room for the mouth's 0.53 m clearance probe on the iron side.
			var far := clampf((pos-at).slide(UP).length()-0.59,2.04,2.93)
			target = at+off.normalized()*far+UP*clampf(pos.y-at.y,0.46,1.76)
		if target.distance_to(pos)>float(cfg.tether_m) or not sees(target,pos) or not Mouth.clear(self,at,target,0.31):
			continue
		if spec.form=="burst" and used_sites.any(func(v):return v.distance_to(pos)<0.52):
			continue
		best = {"key":row,"exit":target,"at":pos}
		reach = dist
	return best


func exit_vector(at: Vector3) -> Vector3:
	if not relay.is_empty():
		return relay.exit-at
	return -flat_aim().rotated(UP,angle+float(cfg.angle_rad))*float(cfg.offset_m)+UP*float(cfg.height_m)


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	if retired or not at.is_finite() or _count>=int(cfg.damage_n):
		return
	relay = _site(at)
	var n := marks.size()
	super(at,r,k,wait,single)
	if marks.size()>n:
		var q: Dictionary = marks.back()
		q["supply"] = relay
		if not relay.is_empty():
			used_sites.append(relay.at)
			note("conductor",relay.at)
	relay = {}


func burst() -> void:
	var foot := ground(ev.lock_point)
	var from := feet_point()
	if not foot.is_finite() or not from.is_finite():
		return
	var at := ground(from+(foot-from).slide(UP).limit_length(float(cfg.blast_m))+UP*0.33)
	if not at.is_finite() or not sees(ev.tip,at+UP*0.47):
		return
	for i: int in [0,-1,1]:
		angle = i*TAU/3.0
		_point(at,float(cfg.burst_m),0.69)
	angle = 0.0


func _live_wire(q: Dictionary) -> bool:
	var s: Dictionary = q.supply
	if s.is_empty() or not sees(q.exit,s.at):
		return false
	var row: Dictionary = s.key
	if row.has("prop"):
		return _metal_here(row.prop) and Growth.box_of(row.prop).grow(0.15).has_point(s.at)
	if row.kind=="pool":
		return _pool_here(row.at)
	if row.has("piece"):
		return row.piece in court.solid.live() and row.piece.pos.distance_to(s.at)<0.31
	return false


func unfold(q: Dictionary) -> void:
	q.end = age+(float(cfg.post_s) if spec.form in ["wall","raise"] else float(cfg.puff_s))
	note("opened",q.exit)


func _arc(a: Vector3,row: Dictionary,previous: Dictionary,k: float,linked: bool,fed := false) -> Dictionary:
	var hit := Wire.segment(self,a,row.at,previous,row,true)
	traces.append({"a":a,"b":hit.at,"end":age+float(cfg.arc_s)})
	if hit.kind=="grounded" or not is_instance_valid(hit.f):
		return {}
	var f: Fighter = hit.f
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(hit.part) or hit.part.fighter!=f:
		return {}
	var d := a.direction_to(hit.at)
	var h := blow(f,hit.part,hit.at,d,budget*float(cfg.hit_k)*k,"lightning","burn")
	if h==null:
		return {}
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"exit_point",a)
	h.set_meta(&"current_link",linked)
	h.charge_e = float(cfg.charge)*k
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power),0.57,1.07))
	var flat := d.slide(UP).normalized()
	var speed := float(cfg.push_mps)*clampf(sqrt(k*spec.power),0.52,1.08)
	if fed and not linked and not f is Creature:
		# The primary jolt must leave room for its limp. A full knockdown guards against it.
		var edge := Tuning.f("knockback.hit_down_dv")*Tuning.f("knockback.tier_edge_k")
		speed = minf(speed,edge/Tuning.f("knockback.gain_hit"))
	pay_off(f,flat_aim() if flat.is_zero_approx() else flat,speed,Lip.mark(false),"lightning")
	cue("fuse_spit",hit.at)
	note("linked" if linked else "pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return hit


func _fork(first: Dictionary) -> void:
	var prev := first
	while links_left>0:
		var options := []
		for row: Dictionary in Wire.conductors(self,prev.at):
			if row.has("f") and eligible(row.f) and not struck.has(row.f.get_instance_id()):
				options.append(row)
		var row := Wire.nearest(self,options,prev.at,Tuning.f("lightning.chain_range_m"),Vector3.ZERO,prev)
		if row.is_empty():
			return
		links_left -= 1
		prev = _arc(prev.at,row,prev,Tuning.f("combo.chain_link_share"),true)
		if prev.is_empty():
			return


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not read:
		return
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		var at := skin_at(f,q.exit)
		if f is Creature:
			# A posed creature has gaps between collision slabs. Aim at living matter,
			# then let the normal arc sweep decide the first body or obstruction.
			var creature := f as Creature
			var cell := creature._nearest(q.exit)
			if not creature.visual.cells.has(cell):
				continue
			at = creature.cell_world(cell)
		if at.distance_to(q.exit)>float(cfg.range_m) or not sees(q.exit,at):
			continue
		var fed := _live_wire(q)
		var scale := float(q.k)*(1.0 if fed else float(cfg.dry_k))
		var hit := _arc(q.exit,{"at":at,"f":f},{},scale,false,fed)
		if hit.is_empty():
			continue
		note("fed" if fed else "dry",f.get_instance_id())
		if fed:
			Pulse.limp(self,f,scale)
			if spec.form!="imbue":
				_fork(hit)
		# A single mouth makes a single jump. Burst has three mouths.
		finish(q)
		break


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="earth":
		return
	for q: Dictionary in marks+fields:
		if near_door(q,at,r) or (not q.supply.is_empty() and at.distance_to(q.supply.at)<r+0.36):
			if q in fields:
				finish(q)
			else:
				marks.erase(q)
			note("grounded",at)


func after(_dt: float) -> void:
	traces = traces.filter(func(a):return age<float(a.end))


func busy() -> bool:
	return super() or not traces.is_empty()


func retire() -> void:
	traces.clear()
	super()


func _fork_art(out: Array,a: Vector3,b: Vector3,t: float) -> void:
	var d := a.direction_to(b)
	var x := d.cross(UP).normalized() if absf(d.y)<0.92 else Vector3.RIGHT
	var p := a
	for i in range(1,9):
		var q := a.lerp(b,i/8.0)
		if i<8:
			q += x.rotated(d,i*2.51+t)*0.145
		Ink.line(out,p,q,0.066,GOLD if i%3 else WHITE,1.14)
		if i%3==0:
			Ink.line(out,q,q+x.rotated(d,i)*0.19,0.045,Lip.JADE,1.05)
		p = q


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("ffe080"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age*4.14
	for q: Dictionary in marks+fields:
		if not q.supply.is_empty():
			_fork_art(out,q.supply.at,q.exit,t)
		if q in fields:
			Lip.lip(out,q.exit,q.dir,0.41,t*0.19,1.0)
	for a: Dictionary in traces:
		_fork_art(out,a.a,a.b,t)
