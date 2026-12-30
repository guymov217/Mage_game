extends "res://scripts/duel/pairs/buried_iron.gd"
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ferrous := preload("res://scripts/duel/pairs/ferrous_load.gd")
const Stray := preload("res://scripts/duel/pairs/weld_joint.gd")
var stones := []
var hooks := {}
var tugged := {}
var catches := {}
var next_read := 0.0


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	accents = Color("fadc6b")
	outer = Color("635095")
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func armoured(gear: Dictionary,at: Vector3,_dir: Vector3) -> void:
	if gear.ad.mat not in Iron.METAL or not Ferrous.live(gear.f,gear.p):
		return
	# A crater may remove the exact cell. Only surviving neighbours on
	# the same piece can carry the mark. A replacement is never selected.
	if not gear.ad.on[gear.ci]:
		var recovered := false
		for cell: Array in gear.f._armor_near(gear.p,gear.p.to_local(at),float(cfg.plate_m)*gear.f.S):
			if is_same(cell[0],gear.ad) and gear.ad.on[cell[1]]:
				gear.ci = int(cell[1])
				gear.lp = gear.ad.pts[gear.ci]
				recovered = true
				break
		if not recovered:
			return
	if not Forge.take(self,gear,true):
		return
	stones.append({"gear":gear,"touch":0})
	note("stone",gear.p.get_instance_id())
	cue("brand_clang",at)


func _drop_stone(q: Dictionary) -> void:
	stones.erase(q)
	Forge.release(self,q.gear)
	for id: int in catches.keys():
		if is_same(catches[id].stone,q):
			catches.erase(id)
	note("off")


func _nearest(at: Vector3) -> Dictionary:
	var reach := Tuning.f("combo.lodestone_plate.reach_m")
	var mass := Tuning.f("combo.lodestone_plate.min_mass")
	var found := Ferrous.fitting(self,at,reach,mass)
	if not found.is_empty():
		reach = at.distance_to(found.at)
	var loose := []
	Stray._loose(self,at,reach,loose)
	for item: Dictionary in loose:
		var w: Weapon = item.blade
		var gap := at.distance_to(item.at)
		if not w.is_queued_for_deletion() and not w.freeze and gap<reach and w.mass>=mass and sees(at,item.at):
			found = {"node":w,"at":item.at,"id":w.get_instance_id()}
			reach = gap
	return found


func _read_stone(q: Dictionary) -> void:
	var f: Fighter = q.gear.f
	var at: Vector3 = q.gear.p.to_global(q.gear.lp)
	var goal := _nearest(at)
	var id := f.get_instance_id()
	if goal.is_empty():
		q.touch = 0
		return
	if goal.id==q.touch:
		return
	q.touch = goal.id
	if catches.has(id) or not mobile(f) or is_instance_valid(f.holding) or RuneTrap.has_status(f,"rooted"):
		return
	var span := Tuning.f("combo.lodestone_plate.hold_s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.055 or not RuneTrap.claim_control(f,span):
		return
	var cap := minf(Tuning.f("combo.max_push"),minf(float(home.room.limits().dv_mps),float(cfg.catch_mps)))
	catches[id] = {"stone":q,"gate":goal,"end":age+span,"left":cap}
	note("catch",goal.id)
	cue("brand_clang",goal.at)


func _latch(row: Dictionary,dt: float) -> bool:
	var gear: Dictionary = row.stone.gear
	var f: Fighter = gear.f
	if age>=row.end or not eligible(f) or not mobile(f) or not Forge.live(self,gear) or RuneTrap.has_status(f,"rooted") or is_instance_valid(f.holding):
		return false
	var p: VoxelPart = gear.p
	var at := p.to_global(gear.lp)
	var goal := _nearest(at)
	if goal.is_empty() or goal.id!=row.gate.id:
		return false
	row.gate = goal
	var toward: Vector3 = (goal.at-at).slide(UP)
	var v := f.torso.linear_velocity.slide(UP)
	var pull := toward.limit_length(0.71)*float(cfg.snap_s)-v
	var scale := sqrt(spec.power*Tuning.f("combo.payload_share"))
	var dv := pull.limit_length(float(cfg.catch_a)*dt*scale).limit_length(maxf(0.0,float(row.left)))
	Ferrous.move(self,f,dv)
	row.left = maxf(0.0,float(row.left)-dv.length())
	var twist := (at-f.torso.global_position).cross(toward).dot(UP)
	var yaw := clampf(twist*4.0,-1.0,1.0)*deg_to_rad(float(cfg.turn_snap_deg))*dt
	p.apply_torque_impulse(UP*p.mass*yaw*0.054)
	note("grip_mps",row.left)
	return true


func upkeep(dt: float) -> void:
	super(dt)
	var read := age>=next_read
	if read:
		next_read = age+float(cfg.read_s)
	for q: Dictionary in stones.duplicate():
		if not Forge.live(self,q.gear) or not Ferrous.live(q.gear.f,q.gear.p):
			_drop_stone(q)
		elif DuelDodge.passing(q.gear.f) and not friend(q.gear.f):
			# The pass breaks a grip, but only removal or reversal cleans this plate.
			continue
		elif not eligible(q.gear.f):
			_drop_stone(q)
		elif read:
			_read_stone(q)
	for id: int in catches.keys():
		if not _latch(catches[id],dt):
			catches.erase(id)


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	for row: Dictionary in awaiting:
		if is_instance_valid(row.p) and _near(at,at,row.p.global_position,r+0.27):
			row.released = true
	for pin: Dictionary in changes.values():
		if pin.piece!=null and _near(at,at,court.solid.world_xform(pin.piece).origin,r+0.23):
			shrink_back(pin)
			note("undone",at)
	for q: Dictionary in stones.duplicate():
		if not Forge.live(self,q.gear):
			_drop_stone(q)
			continue
		var a: Vector3 = q.gear.p.to_global(q.gear.lp)
		if at.distance_to(a)<=r+0.24 and sees(at,a):
			_drop_stone(q)
			note("undone",a)


func felt(school: String,at: Vector3,r: float,_energy: float,_origin: Vector3) -> void:
	if school=="lightning":
		spark(at,r)
	elif school=="alchemy":
		unmake(at,r)


func extra() -> bool:
	return super() or not stones.is_empty()


func stop_all() -> void:
	for q: Dictionary in stones.duplicate():
		_drop_stone(q)
	hooks.clear()
	tugged.clear()
	catches.clear()
	super()


func details(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("59b99f"),Color("fff0b7"),10)
	super(out)
	var t := 0.0 if quiet else age
	for row: Dictionary in hooks.values():
		var pin: Dictionary = row.pin
		if row.goal.is_empty() or not Ferrous.ours(self,pin.f,pin.p,pin.piece):
			continue
		var tip: Vector3 = court.solid.world_xform(pin.piece).origin
		for k in 4:
			var a := tip.lerp(row.goal.at,k/4.0)
			var b := tip.lerp(row.goal.at,(k+0.72)/4.0)
			Ink.line(out,a,b,0.035,outer if k%2 else accents,1.07)
		out.append(VoxelShape.cube(tip.lerp(row.goal.at,clampf(1.0-(row.due-age)/0.15,0.0,1.0)),0.098,accents,1.35))
	for q: Dictionary in stones:
		if not Forge.live(self,q.gear):
			continue
		var p: VoxelPart = q.gear.p
		var a: Vector3 = p.to_global(q.gear.lp)
		var axis := p.global_basis.x.normalized()
		var high := p.global_basis.y.normalized()
		var right := p.global_basis.z.normalized()
		for j in 2:
			var tip := a+axis*(j-0.5)*0.23
			Ink.line(out,tip,tip+high*0.159,0.082,accents if j==0 else outer,1.06)
			out.append(VoxelShape.cube(tip+high*0.205,0.093,STEEL,1.26))
		Ink.line(out,a-axis*0.113,a+axis*0.113,0.074,outer,0.95)
		var row: Dictionary = catches.get(q.gear.f.get_instance_id(),{})
		if not row.is_empty() and is_same(row.stone,q):
			for j in 3:
				var b: Vector3 = a.lerp(row.gate.at,j/3.0)
				var end: Vector3 = a.lerp(row.gate.at,(j+1)/3.0)
				Ink.line(out,b,end,0.065,accents if j%2==0 else STEEL,1.06)
				out.append(VoxelShape.cube(b+right*0.073*cos(t*7.0+j*2.1),0.091,outer,1.03))


func warded(f: Fighter,way: Vector3,at: Vector3,school: String) -> bool:
	var fresh := not blocked.has(f.get_instance_id()) and not f.has_meta(&"frost_cocoon") and DuelWard.covers(f,way)
	var intercepted := super(f,way,at,school)
	if fresh and intercepted and told.has("ward") and blocked.has(f.get_instance_id()):
		Ferrous.spray(self,at,way,true)
	return intercepted


# A real slug can catch a nearby iron fitting. Its first warning
# commits to that exact pin and fitting, even if either is lost.
func seated(q: Dictionary) -> void:
	if not Ferrous.ours(self,q.f,q.p,q.piece):
		return
	var f: Fighter = q.f
	var id := f.get_instance_id()
	var tip: Transform3D = court.solid.world_xform(q.piece)
	Ferrous.spray(self,tip.origin,-tip.basis.z,false)
	if not tugged.has(id) and not hooks.has(id) and Ferrous.mass(f)<=0.0:
		hooks[id] = {"pin":q,"goal":{},"due":INF,"read":age}


func unseat(q: Dictionary) -> void:
	for id: int in hooks.keys():
		if is_same(hooks[id].pin,q):
			hooks.erase(id)


func tick_pin(q: Dictionary,_dt: float) -> void:
	if q.piece==null:
		return
	if not Ferrous.ours(self,q.f,q.p,q.piece):
		shrink_back(q)
		return
	var f: Fighter = q.f
	var id := f.get_instance_id()
	if not hooks.has(id) or not is_same(hooks[id].pin,q):
		return
	var row: Dictionary = hooks[id]
	if age>=q.end or not mobile(f) or f.torso.freeze or DuelDodge.passing(f) or is_instance_valid(f.holding) or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast") or catches.has(id) or Ferrous.mass(f)>0.0:
		hooks.erase(id)
		return
	if row.goal.is_empty() and age<row.read:
		return
	row.read = age+float(cfg.read_s)
	var goal := _nearest(q.at)
	if row.goal.is_empty():
		if goal.is_empty():
			return
		row.goal = goal
		row.due = age+0.15
		tugged[id] = true
		note("slug_catch",goal.id)
		return
	if goal.is_empty() or goal.id!=row.goal.id:
		hooks.erase(id)
		return
	row.goal = goal
	if age<row.due:
		return
	hooks.erase(id)
	var to: Vector3 = (goal.at-q.at).slide(UP)
	var cap := minf(Tuning.f("combo.max_push"),minf(float(home.room.limits().dv_mps),float(cfg.catch_mps)))
	var speed := minf(to.length()*float(cfg.snap_s),cap*0.65*clampf(sqrt(spec.power*Tuning.f("combo.payload_share")),0.25,1.0))
	var dir := to.normalized()
	speed -= maxf(0.0,f.torso.linear_velocity.dot(dir))
	if speed<0.05 or home.room.yields(f)<=0.0 or not sees(f.torso.global_position,f.torso.global_position+dir*0.32):
		return
	var span := Tuning.f("combo.lodestone_plate.hold_s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.055 or not RuneTrap.claim_control(f,span):
		return
	Ferrous.move(self,f,dir*speed)
	note("slug_tug",goal.id)
	cue("brand_clang",goal.at)
	splash(goal.at,-dir,7,2.09,0.045,[accents,STEEL],0.98,0.68)
