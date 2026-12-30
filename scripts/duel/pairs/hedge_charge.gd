extends "res://scripts/duel/pairs/bench_drive.gd"
## Keep one real piece from uprooting to landing. Once planted
## the same little hedge is physical destructible cover.
const Timber := preload("res://scripts/duel/pairs/iron_stock.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MOSS := Color("427d39")
const BUD := Color("d3eb5b")
const BERRY := Color("ff8661")
var await_hit := {}
var grip := {}
var planted := false
var living := false
var rooted_at := Vector3.INF
var origin := Vector3.INF


static func supply(yard: Courtyard,at: Vector3) -> Dictionary:
	var wood := Timber.loose_roots(yard,at)
	for item: Dictionary in wood:
		var id := String(item.model)
		if item.body.has_meta(&"ord_live_hedge") or id.contains("hedge") or id.contains("planter") or id.contains("potted") or id.contains("sapling") or id.contains("shrub"):
			item["living"] = true
			return item
	return wood.front() if not wood.is_empty() else {}


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	super()


func wake_stock() -> Dictionary:
	if spec.form=="raise" and not Slots.enough(self):
		note("full")
		return {}
	var item := supply(court,source.torso.global_position)
	living = item.get("living",false)
	if not item.is_empty():
		note("timber",item.body.get_instance_id())
		note("plant",living)
	return item


func _remove_wall() -> void:
	# Bolt and Burst end on release. The rooted plant starts a separate
	# cover timer only once its physical charge has reached a surface.
	if planted and not retired and is_instance_valid(source) and source.alive and is_instance_valid(gate) and not gate.broken and age<cover_until:
		return
	super()


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not Garden.opponent(self,f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.14,f.torso.global_position):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


func _fire() -> void:
	if planted:
		planted = false
		_remove_wall()
		note("uprooted",rooted_at)
	origin = wake.from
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
	if not _owns_prop(p) or not hit.get("first",false) or hit.get("curtain",false):
		return
	super(p,hit,k,native)
	if not retired and not p.ward_hit and not hit.get("ward",false):
		_plant(hit.at,hit.dir)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if Garden.opponent(self,f):
		super(f,p,at,d,k)


func _scatter(cone: bool) -> void:
	super(cone)
	_plant(source.torso.global_position+flat_aim()*1.51,flat_aim())


func on_arrival(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if spec.form in ["rune","imbue"]:
		_plant(at,d)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,J,school,kind,heat)
	if h==null:
		return h
	await_hit[h] = {"before":before,"f":f,"p":p,"lp":p.to_local(h.point),"until":age+0.26,"k":clampf(J/maxf(0.1,budget),0.21,1.0)}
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
	if age>=q.until or h.caster_id!=source.slot or res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("cocoon",false) or res.get("stone",false) or res.get("stopped",false):
		return
	if f is Creature and (f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	if res.get("deflected",false) or (not f is Creature and not res.has("dmg")):
		return
	# The first hit is still in HitQueue while landed is emitted.
	# Its thorn would merge into an already applied blow. Leave
	# this paid contact for the next tick on this very same limb.
	q["confirmed"] = true
	await_hit[h] = q


func _hook(f: Fighter,p: VoxelPart,at: Vector3,k: float) -> void:
	if not Garden.opponent(self,f) or p.fighter!=f or p.missing or p.severed or p.stone or p.freeze or grip.has(f.get_instance_id()):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var share := clampf(k,0.18,1.0)*Tuning.f("combo.payload_share")
	var cut := super.blow(f,p,at,(flat_aim()+UP*0.27).normalized(),budget*float(cfg.thorn_k)*share,"nature","cut")
	if cut==null:
		return
	cut.set_meta(&"bone_safe",true)
	cut.set_meta(&"school_trial",true)
	eats(cut,float(cfg.pit_m)*sqrt(share))
	note("scratch",f)
	if Tuning.i("combo.zone_control_hits")<1 or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return
	var span := minf(float(cfg.grip_s),Tuning.f("rune.control_max_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<=0.055 or not RuneTrap.claim_control(f,span):
		return
	grip[f.get_instance_id()] = {"f":f,"p":p,"end":age+span}
	if spec.form=="bolt":
		var root := ground(at)
		if root.is_finite() and root.distance_to(at)>0.10 and root.distance_to(at)<2.5:
			root += UP*0.045
			if sees(root,at):
				var tied: Dictionary = grip[f.get_instance_id()]
				tied.root = root
				tied.link = p.to_local(at)
				tied.show_stem = true
	note("snag",f)


func _plant(at: Vector3,d: Vector3) -> void:
	if not at.is_finite() or planted or is_instance_valid(gate) or retired or not is_instance_valid(source) or not source.alive:
		return
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	var yaw := atan2(axis.x,axis.z)
	var high := float(cfg.leaf_m)*(1.0 if living else 0.83)
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(cfg.plant_m),high,float(cfg.wall_depth_m))
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = shape
	probe.collision_mask = MASK|VoxelPart.LAYER_BODY
	for step: float in [0.0,0.34,0.67,0.93,1.19]:
		var a := at-axis*step
		var floor_at := ground(a+UP*0.14)
		if not floor_at.is_finite() or not sees(at-axis*0.067,floor_at+UP*high*0.55):
			continue
		probe.transform = Transform3D(Basis(UP,yaw),floor_at+UP*(0.5*high+0.043))
		if not get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty():
			continue
		gate = Breakable.make(court,"ac_low_wall","wood",floor_at,yaw,shape,UP*high*0.5,[],{},false,0.31)
		gate.has_chunk_model = false
		gate.pid = 225000000+posmod(cast_id,1000000)
		gate.set_meta(&"awake_wall",true)
		rooted_at = floor_at
		cover_until = age+float(cfg.leaf_s)
		planted = true
		if spec.form=="raise" and base.is_finite():
			base = floor_at
		note("hedge",floor_at)
		splash(floor_at+UP*0.26,UP,11,1.59,0.078,[OAK,MOSS,BUD],0.33)
		cue("root_snap",floor_at)
		return
	note("crowded",at)


func _repeat() -> void:
	if not planted:
		super()
		return
	if age<_next or not wake.is_empty() or not is_instance_valid(gate):
		return
	_next = age+0.11
	var nearest := float(cfg.raise_m)
	var direction := Vector3.ZERO
	var a := base+UP*0.78
	var ignore: Array[RID] = [gate.get_rid()]
	for f: Fighter in others():
		if not Garden.opponent(self,f) or struck.has(f.get_instance_id()):
			continue
		var target := f.torso.global_position
		var ray := PhysicsRayQueryParameters3D.create(a,target,MASK,ignore)
		if a.distance_to(target)<nearest and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			direction = a.direction_to(target)
			nearest = a.distance_to(target)
	if direction.is_zero_approx():
		return
	_turns += 1
	_charge(a,direction,1.0/float(cfg.raise_max))
	_next = age+float(Tuning.value("combo.animation").charge_interval)
	if _turns>=int(cfg.raise_max):
		base = Vector3.INF


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for id: int in grip.keys():
		var p: VoxelPart = grip[id].p
		if is_instance_valid(p) and p.global_position.distance_to(at)<=r+0.19 and sees(at,p.global_position):
			grip.erase(id)
	if is_instance_valid(gate):
		var point := gate.global_position+UP*0.53
		var ignore: Array[RID] = [gate.get_rid()]
		if at.distance_to(point)<=r+0.74 and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,point,MASK,ignore)).is_empty():
			note("burned",point)
			retire()
			return
	for p: SolidPieces.Piece in thrown:
		if _owns_prop(p) and p.in_flight() and at.distance_to(p.pos)<=r+0.19 and sees(at,p.pos):
			note("burned",p.pos)
			retire()
			return


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="fire":
		flame(at,r)




# A short, visible counter on the Bolt. A cut frees only the linked
# limb. Neither the planted cover nor the original debit is consumed.
const STEM_R := 0.048
var loose_buds := []


func _stem_end(q: Dictionary) -> Vector3:
	var limb: VoxelPart = q.p
	if not is_instance_valid(limb) or limb.missing or limb.severed or not is_instance_valid(q.f) or limb.fighter!=q.f:
		return Vector3.INF
	return limb.to_global(q.link)


func _prune(id: int,point: Vector3) -> void:
	grip.erase(id)
	note("pruned",point)
	cue("root_snap",point)
	if not rest and not (is_instance_valid(court.hud) and court.hud.reduce_motion):
		# A little spring of petals. Pure debris with no collision or damage.
		loose_buds.append({"at":point,"born":age})


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if retired or spec.form!="bolt" or not a.is_finite() or not b.is_finite() or r<0.0 or not is_finite(r):
		return
	for id: int in grip.keys():
		var q: Dictionary = grip[id]
		if not q.has("root") or age>=float(q.end):
			continue
		var end := _stem_end(q)
		var start: Vector3 = q.root
		if not end.is_finite() or start.distance_squared_to(end)<0.001 or not sees(start,end):
			continue
		var foot: Vector3
		var edge: Vector3
		if a.distance_squared_to(b)<0.000001:
			edge = b
			foot = Geometry3D.get_closest_point_to_segment(b,start,end)
		else:
			var nearest := Geometry3D.get_closest_points_between_segments(start,end,a,b)
			foot = nearest[0]
			edge = nearest[1]
		if foot.distance_to(edge)<=r+STEM_R and sees(edge,foot):
			_prune(id,foot)


func _stem_paint(out: Array) -> void:
	for q: Dictionary in grip.values():
		if not q.has("root"):
			continue
		var end := _stem_end(q)
		if not end.is_finite() or not q.get("show_stem",false):
			continue
		var start: Vector3 = q.root
		Ink.line(out,start,end,STEM_R*2.0,MOSS,0.35)
		# A pale, notched bud shows the cuttable strand even without colour.
		var knot := start.lerp(end,0.45)
		var side := (end-start).cross(Vector3.RIGHT).normalized()
		if side.is_zero_approx():
			side = Vector3.FORWARD
		for sign_: float in [-1.0,1.0]:
			var wing := knot+side*sign_*0.112+UP*0.053
			Ink.line(out,knot,wing,0.064,BUD,0.46)
			out.append(VoxelShape.cube(wing,0.081,Color("fff1af"),0.62))
	for q: Dictionary in loose_buds:
		var dt := age-float(q.born)
		if dt<0.0 or dt>=0.32 or rest:
			continue
		for i in 5:
			var dir := Vector3.RIGHT.rotated(UP,i*TAU/5.0)
			var pos: Vector3 = q.at+dir*dt*(1.45 if i%2 else 0.86)+UP*dt*(2.7-dt*9.8)
			out.append(VoxelShape.cube(pos,0.108*(1.0-dt/0.32),BERRY if i%2 else BUD,0.28))


func tick_extra(dt: float) -> void:
	while not loose_buds.is_empty() and age-float(loose_buds[0].born)>=0.32:
		loose_buds.pop_front()
	if planted and (not is_instance_valid(gate) or gate.broken):
		planted = false
		base = Vector3.INF
		wake.clear()
		note("uprooted",rooted_at)
	for h: HitEvent in await_hit.keys():
		var row: Dictionary = await_hit[h]
		if retired or not home.live() or age>=float(row.until) or not is_instance_valid(row.f) or not Garden.opponent(self,row.f) or not is_instance_valid(row.p) or row.p.fighter!=row.f or h.caster_id!=source.slot:
			await_hit.erase(h)
		elif row.get("confirmed",false):
			await_hit.erase(h)
			_hook(row.f,row.p,row.p.to_global(row.lp),row.k)
		elif row.f is Creature and trial_id>0 and row.f.last_spell_id==trial_id and row.f.visual.cell_count()<int(row.before):
			# Story resolves the paid event in its own director. A real
			# crater in the same creature is required before a second cut.
			await_hit.erase(h)
			_hook(row.f,row.p,row.p.to_global(row.lp),row.k)
	for id: int in grip.keys():
		var q: Dictionary = grip[id]
		if age>=float(q.end) or not is_instance_valid(q.p) or q.p.severed or q.p.missing or q.p.fighter!=q.f or not Garden.opponent(self,q.f) or Knockback.guarded(q.f):
			grip.erase(id)
			continue
		if q.has("root"):
			var tip := _stem_end(q)
			if not tip.is_finite() or not sees(q.root,tip) or tip.distance_to(q.root)>2.7:
				grip.erase(id)
				continue
		if q.f is Creature:
			q.f.stagger = maxf(float(q.f.stagger),dt*1.6)
		else:
			q.f.slow(dt*1.6,float(cfg.hold_k))
	for p: SolidPieces.Piece in thrown:
		if _owns_prop(p) and p.in_flight() and origin.is_finite() and origin.distance_to(p.pos)>=float(cfg.reach_m):
			p.state = SolidPieces.GONE
			_plant(p.pos,p.vel)
			break


func ongoing() -> bool:
	return not grip.is_empty() or not await_hit.is_empty()


func finish_extra() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_land):
		court.hits.landed.disconnect(_land)
	await_hit.clear()
	grip.clear()
	loose_buds.clear()
	planted = false


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	var trunk := a+UP*0.19*k
	var sweep := 0.12*sin(13.0*t) if not rest else 0.0
	Ink.line(out,a-UP*0.14*k,trunk,0.097*k,OAK)
	for i in 6:
		var axis := s.rotated(UP,TAU*i/6.0)
		var toe := a+axis*0.29*k-UP*0.16*k
		var twig := trunk+axis*0.24*k+UP*k*(0.051*(i%3)+sweep)
		Ink.line(out,a,toe,0.064*k,OAK)
		Ink.line(out,trunk,twig,0.07*k,GRAIN)
		out.append(VoxelShape.cube(twig,0.175*k,MOSS if i%2 else BUD,0.19))
		out.append(VoxelShape.cube(twig+UP*0.094*k,0.063*k,BERRY,0.44))


func detail(out: Array) -> void:
	_stem_paint(out)
	BlossomArt.bloom(self,out,_bloom_contacts,5,Color("db4566"),Color("b1ea72"))
	for q: Dictionary in grip.values():
		if not is_instance_valid(q.p):
			continue
		var at: Vector3 = q.p.global_position
		for i in 5:
			var axis := flat_aim().rotated(UP,TAU*i/5.0)
			Ink.line(out,at+axis*0.18-UP*0.22,at+UP*0.16,0.059,MOSS,0.27)
			out.append(VoxelShape.cube(at+axis*0.18,0.065,BERRY,0.48))
	if not is_instance_valid(gate) or gate.broken:
		return
	var side := gate.global_basis.x
	var width := float(cfg.plant_m) if planted else float(cfg.wall_half_m)*2.0
	var tall := float(cfg.leaf_m)*(1.0 if living else 0.83) if planted else float(cfg.wall_height_m)
	for i in 6:
		var root := gate.global_position+side*width*(i/5.0-0.5)
		var tip := root+UP*tall
		Ink.line(out,root,tip,0.104,OAK)
		for j in range(1,5):
			var leaf := root.lerp(tip,j/4.0)+side*(0.091 if j%2 else -0.091)
			out.append(VoxelShape.cube(leaf,0.29,MOSS if (i+j)%2 else BUD,0.22))
			Ink.line(out,leaf,leaf+gate.global_basis.z*(0.26 if i%2 else -0.25)+UP*0.08,0.057,GRAIN)
