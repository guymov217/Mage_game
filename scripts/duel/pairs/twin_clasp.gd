extends "res://scripts/duel/pairs/transmute_cast.gd"
## Two opposed impulses, never a teleport or a locked input. The same
## two physical fittings must survive for the full life of the clasp.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ferrous := preload("res://scripts/duel/pairs/ferrous_load.gd")
const MAGENTA := Color("ed6a9b")
const TEAL := Color("33ddcf")
var pending := {}
var pairs := {}
var pin_pairs := {}
var paired := {}
var wand_spent := false


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	court.hits.landed.connect(_fit)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _send(goal: Vector3,fraction: float) -> void:
	Bead.cast(self,goal,_arrive,fraction,MAGENTA)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null:
		var cell := Plate.pick(f,p,h.point,float(cfg.plate_m)*f.S,false)
		if not cell.is_empty():
			pending[h.get_instance_id()] = {"cell":cell,"until":age+0.21}
		elif not f is Creature and not paired.has(f.get_instance_id()) and Ferrous.mass(f)<=0.0:
			court.hits.on_strike(h,f,p,cast_id,_hook.bind(p.to_local(h.point),p.global_basis.inverse()*h.velocity.normalized()))
	return h


func _match(first: Dictionary) -> Dictionary:
	var f: Fighter = first.f
	var at: Vector3 = first.p.to_global(first.lp)
	var reach := Tuning.f("combo.clasp.body_m")*f.S
	var nearest := {}
	for p: VoxelPart in f.parts:
		if p==first.p or not Ferrous.live(f,p):
			continue
		for item: Array in f._armor_near(p,p.to_local(at),reach):
			var ad: Dictionary = item[0]
			var i := int(item[1])
			if ad.mat not in Ferrous.Iron.METAL or Fighter._cosmetic(ad.id) or not ad.on[i] or not is_instance_valid(ad.node):
				continue
			var point := p.to_global(ad.pts[i])
			if at.distance_to(point)>=reach or not sees(at,point):
				continue
			# Do not reach through a claimed neighbour for a farther one.
			reach = at.distance_to(point)
			nearest = {"f":f,"p":p,"ad":ad,"ci":i,"lp":ad.pts[i]}
			break
	return nearest


func _fit(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	var id := h.get_instance_id()
	if retired or not pending.has(id):
		return
	var a: Dictionary = pending[id].cell
	pending.erase(id)
	if not eligible(f) or a.f!=f or a.p!=p or not mobile(f) or result.is_empty() or result.get("blocked",false) or result.get("clot",false) or result.get("cocoon",false):
		return
	if f.torso.freeze or f.has_meta(&"floor_door_cast"):
		return
	if not Plate.attached(a) or not Ferrous.live(f,p) or is_instance_valid(f.holding) or RuneTrap.has_status(f,"rooted"):
		return
	if not a.ad.on[a.ci]:
		var other := Plate.pick(f,p,p.to_global(a.lp),float(cfg.plate_m)*f.S,false)
		if other.is_empty() or not is_same(a.ad,other.ad):
			return
		a = other
	if not Plate.take(self,a,true):
		return
	var b := _match(a)
	var gate := {}
	if b.is_empty():
		gate = Ferrous.fitting(self,p.to_global(a.lp),float(cfg.weak_m),float(cfg.min_kg))
		if gate.is_empty():
			Plate.release(self,a)
			note("alone")
			return
	elif not Plate.take(self,b,true):
		Plate.release(self,a)
		return
	var span := control(f,Tuning.f("combo.clasp.hold_s"))
	if span<=0.0:
		Plate.release(self,a)
		Plate.release(self,b)
		return
	var row := {"a":a,"b":b,"gate":gate,"end":age+span,"impulse":0.0}
	pairs[f.get_instance_id()] = row
	cue("brand_clang",p.to_global(a.lp))
	note("coupled" if not b.is_empty() else "fixture",f.get_instance_id())


func _undo(id: int) -> void:
	var q: Dictionary = pairs[id]
	pairs.erase(id)
	Plate.release(self,q.a)
	Plate.release(self,q.b)
	note("loose",id)


func _pull(q: Dictionary,dt: float) -> bool:
	if age>=q.end or not Plate.live(self,q.a) or not eligible(q.a.f) or not mobile(q.a.f):
		return false
	var f: Fighter = q.a.f
	var p: VoxelPart = q.a.p
	if f.torso.freeze or f.has_meta(&"floor_door_cast"):
		return false
	if not Ferrous.live(f,p) or is_instance_valid(f.holding) or RuneTrap.has_status(f,"rooted"):
		return false
	var at := p.to_global(q.a.lp)
	var amount := float(cfg.pull_a)*dt*clampf(sqrt(spec.power*Tuning.f("combo.payload_share")),0.25,1.0)
	if q.b.is_empty():
		var gate := Ferrous.fitting(self,at,float(cfg.weak_m),float(cfg.min_kg))
		if gate.is_empty() or gate.id!=q.gate.id:
			return false
		q.gate = gate
		var cap := minf(Tuning.f("combo.max_push"),minf(float(home.room.limits().dv_mps),float(cfg.weak_mps)))
		var dv := ((gate.at as Vector3)-at).slide(UP).limit_length(minf(amount*0.27,maxf(0.0,cap-float(q.impulse))))
		Ferrous.move(self,f,dv)
		q.impulse += dv.length()
		return true
	if not Plate.live(self,q.b) or not Ferrous.live(f,q.b.p):
		return false
	var other: VoxelPart = q.b.p
	var to := other.to_global(q.b.lp)
	if not sees(at,to) or at.distance_to(to)>Tuning.f("combo.clasp.body_m")*f.S+0.18:
		return false
	var want := ((to-at)*float(cfg.snap_s)).limit_length(float(cfg.close_mps))
	var rel := p.linear_velocity-other.linear_velocity
	var reduced := p.mass*other.mass/maxf(0.001,p.mass+other.mass)
	var impulse := (want-rel).limit_length(amount)*reduced
	p.apply_central_impulse(impulse)
	other.apply_central_impulse(-impulse)
	q.impulse += impulse.length()
	return true


func travel(dt: float) -> void:
	for id: int in pin_pairs.keys():
		var row: Dictionary = pin_pairs[id]
		var ends := _ends(row)
		if ends.is_empty():
			_unhook(id)
		elif age>=row.due:
			_snap(row,ends)
			_unhook(id)
	for id: int in pending.keys():
		if age>=pending[id].until:
			pending.erase(id)
	for id: int in pairs.keys():
		if not _pull(pairs[id],dt):
			_undo(id)


func _near_plate(gear: Dictionary,at: Vector3,r: float) -> bool:
	if not Plate.attached(gear):
		return false
	var here: Vector3 = gear.p.to_global(gear.lp)
	return at.distance_to(here)<=r+0.24 and sees(at,here)


func counter(at: Vector3,r: float) -> void:
	for id: int in pin_pairs.keys():
		var ends := _ends(pin_pairs[id])
		for point: Vector3 in ends:
			if at.distance_to(point)<=r+0.24 and sees(at,point):
				_unhook(id)
				note("undone",at)
				break
	for id: int in pending.keys():
		if _near_plate(pending[id].cell,at,r):
			pending.erase(id)
	for id: int in pairs.keys():
		var q: Dictionary = pairs[id]
		if _near_plate(q.a,at,r) or _near_plate(q.b,at,r):
			_undo(id)
			note("undone",at)


func spark(at: Vector3,r: float) -> void:
	if not retired:
		counter(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,_origin: Vector3) -> void:
	if school=="lightning" and energy>0.0:
		spark(at,r)


func extra() -> bool:
	return not pin_pairs.is_empty() or not pending.is_empty() or not pairs.is_empty()


func clear_all() -> void:
	pending.clear()
	for id: int in pin_pairs.keys():
		_unhook(id)
	paired.clear()
	for id: int in pairs.keys():
		_undo(id)
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_fit):
		court.hits.landed.disconnect(_fit)


func details(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("df72b0"),Color("9afff0"),11)
	for row: Dictionary in pin_pairs.values():
		var ends := _ends(row)
		if ends.is_empty():
			continue
		var u := clampf(1.0-(row.due-age)/0.18,0.0,1.0)
		for i in 2:
			var start_at: Vector3 = ends[i]
			var ink := MAGENTA if i==0 else TEAL
			var tip := start_at.lerp(ends[1-i],0.14+u*0.36)
			Etch.line(out,start_at,tip,0.038,ink,1.18)
			out.append(VoxelShape.cube(tip,0.113,Etch.GOLD,1.28))
	for q: Dictionary in pairs.values():
		if not Plate.live(self,q.a) or (not q.b.is_empty() and not Plate.live(self,q.b)):
			continue
		var a: Vector3 = q.a.p.to_global(q.a.lp)
		var b: Vector3 = q.gate.at if q.b.is_empty() else q.b.p.to_global(q.b.lp)
		var axis := a.direction_to(b)
		var normal := axis.cross(UP).normalized()
		if normal.is_zero_approx():
			normal = Vector3.RIGHT
		var t := 0.0 if quiet else age*6.2
		for i in 2:
			var from := a if i==0 else b
			var ink := MAGENTA if i==0 else TEAL
			var bend := normal*0.13*(i-0.5)
			var tip := from.lerp(a.lerp(b,0.5),0.85)+bend
			Etch.line(out,from,tip,0.062,ink,1.23)
			Etch.line(out,tip,tip-bend*1.6,0.069,Etch.GOLD,1.04)
			out.append(VoxelShape.cube(from,0.17+0.024*sin(t),ink,1.17))


func warded(f: Fighter,way: Vector3,at: Vector3,school: String) -> bool:
	var fresh := not blocked.has(f.get_instance_id()) and not f.has_meta(&"frost_cocoon") and DuelWard.covers(f,way)
	var intercepted := super(f,way,at,school)
	if fresh and intercepted and told.has("ward") and blocked.has(f.get_instance_id()):
		Ferrous.spray(self,at,way,true)
	return intercepted


# The first pole is the paid dart itself. The second is either a
# different real pin or this caster's held wand. Never retarget a link.
func _hook(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary,lp: Vector3,local_way: Vector3) -> void:
	if not Ferrous.accepted(self,h,f,p,res) or not eligible(f) or not mobile(f) or Ferrous.mass(f)>0.0:
		return
	var id := f.get_instance_id()
	if paired.has(id) or used.has(id) or pairs.has(id) or local_way.is_zero_approx():
		return
	var point := p.to_global(lp)
	var way := (p.global_basis*local_way).normalized()
	var cubes := []
	for i in 4:
		cubes.append(VoxelShape.cube(Vector3.BACK*(i-1.5)*0.045,0.048,Etch.GOLD if i<2 else MAGENTA,0.85))
	var dart := {"mat":"metal_needle","school":"metal","form":spec.form,"kind":"blunt","cast":cast_id,
		"caster":source,"owner_id":get_instance_id(),"size_m":0.18,"thick_m":0.048,"mass_kg":minf(h.mass_kg,0.19),"cubes":cubes}
	var tip := court.solid.embed_spent(dart,p,point,way)
	if tip==null:
		return
	paired[id] = true
	var row := {"f":f,"p":p,"tip":tip,"other":null,"limb":null,"wand":null,"due":age+0.18}
	pin_pairs[id] = row
	var reach := Tuning.f("combo.clasp.body_m")*f.S
	var a := court.solid.world_xform(tip).origin
	for other: SolidPieces.Piece in court.solid.lodged_on(f):
		if other.part==p or other.owner_id==get_instance_id() or not other.mat.begins_with("metal") or not Ferrous.pin_live(self,f,other.part,other):
			continue
		var b := court.solid.world_xform(other).origin
		if a.distance_to(b)<reach and sees(a,b):
			reach = a.distance_to(b)
			row.other = other
			row.limb = other.part
	if row.other==null and not wand_spent:
		row.wand = _held_pole()
	if _ends(row).is_empty():
		_unhook(id)
		return
	if row.wand!=null:
		wand_spent = true
	Ferrous.spray(self,point,way,false)
	note("pin_pair",id)


func _held_pole() -> Weapon:
	if not is_instance_valid(source) or not source.alive or source is Creature or not mobile(source) or source.torso.freeze or DuelDodge.passing(source) or RuneTrap.has_status(source,"rooted") or source.has_meta(&"floor_door_cast") or is_instance_valid(source.holding):
		return null
	var hand: Caster = home.room.hand(source.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.wizard) or hand.wizard.f!=source:
		return null
	var wand := hand.wizard.held_wand()
	if not is_instance_valid(wand) or wand.holder!=source or wand.freeze or wand.is_queued_for_deletion():
		return null
	return wand


func _ends(q: Dictionary) -> Array:
	if retired or not Ferrous.ours(self,q.f,q.p,q.tip) or not eligible(q.f) or not mobile(q.f):
		return []
	var f: Fighter = q.f
	if f.torso.freeze or f.has_meta(&"floor_door_cast") or is_instance_valid(f.holding) or RuneTrap.has_status(f,"rooted") or DuelDodge.passing(f):
		return []
	var a := court.solid.world_xform(q.tip).origin
	var b: Vector3
	if q.other!=null:
		if not Ferrous.pin_live(self,f,q.limb,q.other):
			return []
		b = court.solid.world_xform(q.other).origin
		if a.distance_to(b)>Tuning.f("combo.clasp.body_m")*f.S:
			return []
	else:
		if not is_instance_valid(q.wand) or _held_pole()!=q.wand:
			return []
		b = q.wand.tip_world()
		if a.distance_to(b)>float(cfg.beam_m) or (b-a).slide(UP).length()<0.59:
			return []
	return [a,b] if sees(a,b) else []


func _unhook(id: int) -> void:
	var tip: SolidPieces.Piece = pin_pairs[id].tip
	pin_pairs.erase(id)
	if is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree() and tip.state==SolidPieces.LODGED and tip.owner_id==get_instance_id() and tip in court.solid.pieces:
		court.solid._fall_out(tip,true)


func _mass_of(f: Fighter) -> float:
	var kg := 0.0
	for part: VoxelPart in f.parts:
		if Ferrous.live(f,part):
			kg += part.mass
	return kg


func _tow(f: Fighter,dv: Vector3) -> void:
	for part: VoxelPart in f.parts:
		if Ferrous.live(f,part):
			part.apply_central_impulse(part.mass*dv)


func _snap(q: Dictionary,ends: Array) -> void:
	var f: Fighter = q.f
	var a: Vector3 = ends[0]
	var b: Vector3 = ends[1]
	var dir := b-a
	var same_body: bool = q.other!=null
	var yield_k := clampf(home.room.yields(f),0.0,1.0)
	var limit := float(cfg.close_mps)
	var m1: float = q.p.mass
	var m2: float
	var relative: Vector3
	if same_body:
		m2 = q.limb.mass
		relative = q.p.linear_velocity-q.limb.linear_velocity
	else:
		m1 = _mass_of(f)
		m2 = _mass_of(source)
		dir = dir.slide(UP)
		yield_k = minf(yield_k,clampf(home.room.yields(source),0.0,1.0))
		limit = float(cfg.weak_mps)
		relative = f.torso.linear_velocity-source.torso.linear_velocity
		if not sees(f.torso.global_position,f.torso.global_position+dir.normalized()*0.32) or not sees(source.torso.global_position,source.torso.global_position-dir.normalized()*0.32):
			return
	if m1<=0.0 or m2<=0.0 or dir.is_zero_approx():
		return
	var cap := minf(limit,minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps)))
	var gain := minf(dir.length()*float(cfg.snap_s),cap)-maxf(0.0,relative.dot(dir.normalized()))
	gain *= yield_k*clampf(sqrt(spec.power*Tuning.f("combo.payload_share")),0.25,1.0)
	if gain<0.05 or control(f,Tuning.f("combo.clasp.hold_s"))<=0.0:
		return
	var impulse := dir.normalized()*gain*m1*m2/(m1+m2)
	if same_body:
		q.p.apply_central_impulse(impulse)
		q.limb.apply_central_impulse(-impulse)
	else:
		_tow(f,impulse/m1)
		_tow(source,-impulse/m2)
	note("clasp_snap",f.get_instance_id())
	cue("brand_clang",a)
	splash(a,dir.normalized(),7,2.3,0.053,[MAGENTA,Etch.GOLD],1.21)
	splash(b,-dir.normalized(),7,2.3,0.053,[TEAL,Etch.GOLD],1.21)
