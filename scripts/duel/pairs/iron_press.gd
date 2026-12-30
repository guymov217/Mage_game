extends "res://scripts/duel/pairs/gravity_cast.gd"
## One warned floor and one control per opponent, even where discs meet.
## Only an iron-cored wand may leave a hand. The wooden wand stays live.
const Ferrous := preload("res://scripts/duel/pairs/ferrous_load.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Recall := preload("res://scripts/duel/pairs/iron_skid.gd")
const Trace := preload("res://scripts/duel/pairs/cautery_art.gd")
const POLES := [Color("5dedf7"), Color("ff976b")]
var presses := {}
var deflected := {}
var dropping := {}


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _over(f: Fighter,q: Dictionary) -> bool:
	if not eligible(f,q.single) or not mobile(f) or f.torso.freeze or f.has_meta(&"floor_door_cast") or RuneTrap.has_status(f,"rooted") or is_instance_valid(f.holding):
		return false
	var a := f.torso.global_position
	var spot: Vector3 = q.at
	return flat_gap(f,spot)<float(q.r) and a.y>spot.y and a.y-spot.y<2.25 and sees(spot+UP*0.12,a)


func _core(f: Fighter,q: Dictionary) -> Dictionary:
	if f is Creature or not Ferrous.Iron.iron(self,f):
		return {}
	var wiz: Wizard = home.room.hand(f.slot).wizard
	var side := wiz.wand_side()
	var w := wiz.held_wand()
	if not is_instance_valid(w) or w.holder!=f or w.freeze or f.fixed_hand[side] or not wiz.hauled.is_empty():
		return {}
	var grip: VoxelPart = f.arm[side].fore
	if not Ferrous.live(f,grip):
		return {}
	var foot := ground(w.global_position)
	if not foot.is_finite() or absf(foot.y-q.at.y)>0.19 or foot.distance_to(q.at)>float(q.r)+0.41 or not sees(w.global_position,foot+UP*0.067):
		return {}
	var span := control(f,float(cfg.recover_s)+float(cfg.return_s))
	if span<float(cfg.return_s)+float(cfg.fall_s):
		return {}
	var saved := {"layer":w.collision_layer,"mask":w.collision_mask,"cast":cast_id}
	if f.release(side)!=w:
		return {}
	var from := w.global_transform
	w.freeze = true
	w.collision_layer = 0
	w.collision_mask = 0
	w.linear_velocity = Vector3.ZERO
	w.angular_velocity = Vector3.ZERO
	cue("brand_clang",foot)
	note("iron_wand",w.get_instance_id())
	return {"w":w,"f":f,"side":side,"saved":saved,"start":from,"at":foot,"origin":foot,"dir":flat_aim(),
		"t":0.0,"stop":0.0,"gone":0.0,"stopped":true,"returning":false,"path":[foot],"slot":{},"end":age+span,"field":q}


func _read_press(q: Dictionary) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if used.has(id) or not _over(f,q):
			continue
		var drop := _core(f,q)
		if not drop.is_empty():
			presses[id] = drop
			continue
		if Ferrous.mass(f)<=0.0:
			continue
		var span := control(f,float(cfg.drag_s))
		if span>0.0:
			presses[id] = {"f":f,"field":q,"end":age+span,"left":minf(float(cfg.brake_mps),float(home.room.limits().dv_mps))}
			note("press",id)


func opened(q: Dictionary) -> void:
	_read_press(q)


func refresh(q: Dictionary,dt: float,read: bool) -> void:
	if read:
		var at := ground(q.at,0.27)
		if not at.is_finite() or absf(at.y-q.at.y)>0.15:
			finish(q)
			return
		_read_press(q)
	if spec.form!="wall":
		return
	for p: SolidPieces.Piece in court.solid.live():
		if p.state!=SolidPieces.FLY or p.ward_hit or p.has_meta(&"catcher_hold") or p.has_meta(&"water_globe"):
			continue
		if not is_instance_valid(p.caster) or not eligible(p.caster) or (p.school!="metal" and not p.mat.begins_with("metal")):
			continue
		var d: Vector3 = p.pos-q.at
		if d.y<0.08 or d.y>2.42 or d.slide(UP).length()>float(q.r) or not sees(q.at+UP*0.05,p.pos):
			continue
		var left := float(cfg.bend_mps)-float(deflected.get(p.id,0.0))
		var pull := minf(left,dt*float(cfg.bend_mps2))
		if pull>0.0:
			p.vel -= UP*pull
			deflected[p.id] = float(cfg.bend_mps)-left+pull
			note("bent",p.id)


func _release_press(id: int) -> void:
	var s: Dictionary = presses[id]
	presses.erase(id)
	if not s.has("w") or not is_instance_valid(s.w):
		return
	# Native recall restores collisions but never takes it from a new grip.
	Recall.retrieve(s)


func after(dt: float) -> void:
	for id: int in presses.keys():
		var s: Dictionary = presses[id]
		if age>=s.end or not _over(s.f,s.field):
			_release_press(id)
			continue
		if s.has("w"):
			if not is_instance_valid(s.w) or is_instance_valid(s.w.holder):
				_release_press(id)
			elif not Recall.move(self,s,dt):
				presses.erase(id)
			continue
		var f: Fighter = s.f
		var kg := Ferrous.mass(f)
		if kg<=0.0:
			_release_press(id)
			continue
		var v := f.torso.linear_velocity.slide(UP)
		var dv := -v.limit_length(2.65)-UP*float(cfg.down_mps)
		var k := clampf(kg/float(cfg.heavy_kg),0.19,1.0)*sqrt(spec.power*Tuning.f("combo.payload_share"))
		dv = (dv*k*dt*float(cfg.damp_s)).limit_length(float(s.left))
		Ferrous.move(self,f,dv)
		s.left -= dv.length()


func closed(q: Dictionary) -> void:
	for id: int in presses.keys():
		if is_same(presses[id].field,q):
			_release_press(id)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if retired or school!="lightning":
		return
	for q: Dictionary in fields.duplicate():
		var eye: Vector3 = q.at+UP*0.11
		if eye.distance_to(at)<r+float(q.r) and sees(at,eye):
			finish(q)
			note("discharged",eye)


func retire() -> void:
	for id: int in presses.keys():
		_release_press(id)
	super()


func details(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("ac78dc"),Color("ffde84"),9)
	for q: Dictionary in fields:
		var a: Vector3 = q.at+UP*0.065
		var axis := flat_aim()
		var across := axis.cross(UP)
		Trace.line(out,a-across*0.32,a+across*0.32,0.138,Color("385579"),0.57)
		for j in 2:
			var b := a+across*(0.32 if j==0 else -0.32)
			Trace.line(out,b,b+axis*0.43,0.138,POLES[j],1.04)
			for i in 4:
				var edge := b+axis*(i*0.2-0.17)+across*(0.39 if j==0 else -0.39)
				var u := fposmod(age*1.92+i*0.257,1.0)
				out.append(VoxelShape.cube(edge+UP*(1.0-u*u)*0.92,0.089,POLES[j],1.11))
	for s: Dictionary in presses.values():
		if is_instance_valid(s.f) and is_instance_valid(s.f.torso):
			var a: Vector3 = s.f.torso.global_position
			var at: Vector3 = s.get("at",s.field.at)
			for i in 2:
				Trace.line(out,a+Vector3.RIGHT*(i-0.5)*0.57,at+UP*0.081,0.059,POLES[i],0.96)


# A wooden wand remains usable. Catch only the current stride
# under a paid overhead blow, never a later visitor to the field.
func _open(q: Dictionary) -> void:
	dropping = q
	super(q)
	dropping = {}


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and not dropping.is_empty() and not f is Creature and f.on_ground:
		var stride := f.torso.linear_velocity.slide(UP)
		if stride.length()>0.7:
			court.hits.on_strike(h,f,p,cast_id,_stride.bind(dropping,stride))
	return h


func _tread(f: Fighter,q: Dictionary) -> Vector3:
	for side: String in ["L","R"]:
		var shin: VoxelPart = f.by_name.get("shin"+side)
		if not Ferrous.live(f,shin):
			continue
		for lp: Vector3 in f._foot_corners(shin):
			var foot := shin.to_global(lp)
			var at := ground(foot,0.16)
			if at.is_finite() and absf(at.y-foot.y)<=0.16 and absf(at.y-q.at.y)<0.16 and at.distance_to(q.at)<=float(q.r) and sees(q.at+UP*0.09,at+UP*0.09):
				return at
	return Vector3.INF


func _stride(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary,q: Dictionary,stride: Vector3) -> void:
	if not Ferrous.accepted(self,h,f,p,result) or not f.on_ground or age>=q.end or not fields.any(func(item):return is_same(q,item)):
		return
	if not _over(f,q) or used.has(f.get_instance_id()) or Ferrous.mass(f)>0.0 or Ferrous.Iron.iron(self,f):
		return
	var dir := stride.normalized()
	var gain := minf(stride.length(),f.torso.linear_velocity.dot(dir))
	var cap := minf(float(cfg.brake_mps),minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps)))
	var speed := minf(cap,gain*0.54*clampf(sqrt(spec.power*Tuning.f("combo.payload_share")),0.25,1.0))
	if speed<0.05 or home.room.yields(f)<=0.0 or not sees(f.torso.global_position,f.torso.global_position-dir*0.32):
		return
	var foot := _tread(f,q)
	if not foot.is_finite() or control(f,minf(0.16,float(cfg.drag_s)))<=0.0:
		return
	Ferrous.move(self,f,-dir*speed)
	note("stride_brake",f.get_instance_id())
	for signum: float in [-1.0,1.0]:
		splash(foot+UP*0.05,(-dir+UP+dir.cross(UP)*signum).normalized(),5,2.08,0.058,POLES,1.1,0.53)
