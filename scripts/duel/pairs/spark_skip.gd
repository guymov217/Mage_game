extends "res://scripts/duel/pairs/bench_drive.gd"
## A charged object follows a seeded rail. No target is queried while
## the physical piece travels. Only conductive stock buys a chain.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Armour := preload("res://scripts/duel/pairs/plate_arc.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const SUN := Color("ffe455")
const ICE_BLUE := Color("86cdff")
var proof := Proof.new()
var beats := {}
var seams := []
var grounded := false
var quota := 0
var jolted := {}
var side_sign := 1.0


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	quota = Tuning.i("lightning.chain_links")
	side_sign = 1.0 if rng.randi_range(0,1)>0 else -1.0
	court.hits.landed.connect(proof.confirm)
	super()


func eligible(f: Fighter) -> bool:
	return not retired and Garden.opponent(self,f) and not blocked.has(f.get_instance_id())


func release_look() -> Dictionary:
	return {"chunks":[OAK,BRASS,SUN],"sparks":[ICE_BLUE,SUN],"light":SUN,"n":13}


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		backs = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _fire() -> void:
	var n := thrown.size()
	super()
	if thrown.size()==n:
		return
	var p: SolidPieces.Piece = thrown.back()
	p.g = 0.0
	p.g_after = 0.0
	p.drag = 0.0
	p.radius = float(cfg.radius_m)
	p.half = Vector3.ZERO
	if grounded:
		return
	var axis := p.vel.normalized()
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	beats[p.id] = {"p":p,"axis":axis,"side":side*side_sign,"was":p.vel,"o":p.pos,"turn":0,"speed":p.vel.length()}
	note("initial_side",side_sign)


func _zig(q: Dictionary,dt: float) -> void:
	var p: SolidPieces.Piece = q.p
	if not p.in_flight() or not _owns_prop(p) or p.has_meta(&"catcher_hold") or p.ward_hit or p.state!=SolidPieces.FLY or p.vel.distance_to(q.was)>0.031:
		# A physical deflection belongs to its new course.
		beats.erase(p.id)
		return
	var half := Tuning.f("combo.spark_prop.hop_s")
	var span := Tuning.f("combo.spark_prop.hop_m")
	var index := floori(p.age/half)
	var u := fposmod(p.age,half)/half
	var sign_ := 1.0 if index%2==0 else -1.0
	var axis: Vector3 = q.axis
	var side: Vector3 = q.side
	var width := span
	var start_side := -span*0.5*sign_
	var wish := start_side+width*sign_*clampf(u*4.0,0.0,1.0)
	if index==0:
		wish = span*0.18*clampf(minf(u*5.0,(0.45-u)*4.0),0.0,1.0)+span*0.5*clampf((u-0.71)*3.45,0.0,1.0)
	var mass_speed := float(q.speed)
	var lateral := clampf((wish-(p.pos-q.o).dot(side))/maxf(dt,0.001),-mass_speed*0.58,mass_speed*0.58)
	var forward := sqrt(maxf(0.0,mass_speed*mass_speed-lateral*lateral))
	p.vel = axis*forward+side*lateral
	p.basis = SolidPieces.basis_fwd(p.vel)
	q.was = p.vel
	if index>int(q.turn):
		q.turn = index
		_spark(p.pos,p.pos+side*sign_*0.42,false)
		cue("fuse_spit",p.pos)
		note("hop",index)


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	beats.erase(p.id)
	if _owns_prop(p):
		super(p,hit,k,native)


func raise() -> void:
	base = spot_ahead()
	if base.is_finite() and sees(ev.tip,base+UP*0.52):
		lasting = true
		note("post",base)
		cue("chunk_rise",base)
	else:
		base = Vector3.INF


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.12,f.torso.global_position):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


func on_arrival(_f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,_k: float) -> void:
	if not grounded:
		_spark(at-d*0.48,p.global_position,false)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if eligible(f):
		super(f,p,at,d,k)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and not grounded:
		h.charge_e = float(cfg.charge)*float(prop.k)
		proof.record(self,h,f,p,before,{"at":at})
	return h


# Leave this charge a stagger. Its own recoil must not knock a standing
# wizard down and trigger control immunity before the wound is confirmed.
func pay_off_at(f: Fighter,way: Vector3,dv: float,look: Dictionary,school: String,limb: VoxelPart,point: Vector3) -> Payoff:
	if not grounded and not f is Creature:
		var edge := Tuning.f("knockback.hit_down_dv")*Tuning.f("knockback.tier_edge_k")
		dv = minf(dv,edge/maxf(1.0,Tuning.f("knockback.gain_hit")))
	return super(f,way,dv,look,school,limb,point)


func _limp(f: Fighter,p: VoxelPart,site: Dictionary) -> void:
	var id := f.get_instance_id()
	if grounded or not eligible(f) or jolted.has(id):
		return
	jolted[id] = true
	var metal: bool = prop.kind in ["iron","bronze"]
	var span := float(cfg.limp_s)*clampf(home.room.dazes(f),0.0,1.0)*(1.0 if metal else 0.74)
	var free := not Knockback.guarded(f) and not is_instance_valid(f.grabbed_by) and f.holding==null and not RuneTrap.has_status(f,"rooted")
	if f is Creature:
		free = free and not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0
	if free and span>=0.055 and f.slow_timer<=0.0 and RuneTrap.claim_control(f,span):
		f.slow(span,float(cfg.limp_k))
		note("limp",id)
		var ankle := leg(f)
		var end := ankle.global_position if is_instance_valid(ankle) else p.global_position
		_spark(p.global_position,end,false)
	if metal and quota>0 and spec.form!="imbue":
		_chain(f,site.at)


func _chain(first: Fighter,start: Vector3) -> void:
	var a := start
	var previous := {"f":first}
	while quota>0 and not grounded:
		var pool := []
		for f: Fighter in others():
			if not eligible(f) or struck.has(f.get_instance_id()) or not (Arc.wet(self,f) or Armour.plate(f)!=null):
				continue
			pool.append({"f":f,"at":skin_at(f,a)})
		var candidate := Arc.nearest(self,pool,a,Tuning.f("lightning.chain_range_m"),Vector3.ZERO,previous)
		if candidate.is_empty():
			return
		quota -= 1
		var hit := Arc.segment(self,a,candidate.at,previous,candidate,true)
		_spark(a,hit.at,true)
		var f: Fighter = hit.get("f")
		var p: VoxelPart = hit.get("part")
		if not is_instance_valid(f) or f!=candidate.f or not eligible(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
			return
		var d := a.direction_to(hit.at)
		var j := budget*float(cfg.link_k)*Tuning.f("combo.chain_link_share")*float(prop.k)
		var h := _arc_hit(f,p,hit.at,d,j)
		if h==null:
			return
		previous = hit
		a = hit.at
		note("conducted",f.get_instance_id())


func _arc_hit(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float) -> HitEvent:
	if not eligible(f) or struck.has(f.get_instance_id()) or d.is_zero_approx():
		return null
	var h := blow(f,p,at,d,j,"lightning","burn")
	if h==null:
		return null
	proof.pending.erase(h.get_instance_id())
	h.charge_e *= Tuning.f("combo.chain_link_share")
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"current_link",true)
	eats(h,float(cfg.chip_m)*Tuning.f("combo.chain_link_share"))
	return h


func _spark(a: Vector3,b: Vector3,link: bool) -> void:
	if seams.size()<18:
		seams.append({"a":a,"b":b,"link":link,"end":age+0.25})


func tick_extra(dt: float) -> void:
	proof.step(self,_limp)
	for q: Dictionary in beats.values():
		_zig(q,dt)
	seams = seams.filter(func(q):return q.end>age)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or school not in ["earth","necromancy"]:
		return
	var points := _points()
	for q: Dictionary in proof.pending.values():
		points.append(q.site.at)
	for a: Vector3 in points:
		if at.distance_to(a)>r+0.37 or not sees(at,a):
			continue
		if school=="necromancy":
			note("seized",a)
			retire()
		else:
			grounded = true
			proof.pending.clear()
			for q: Dictionary in beats.values():
				if q.p.in_flight() and _owns_prop(q.p) and q.p.vel.distance_to(q.was)<0.031:
					q.p.vel = q.axis*float(q.speed)
			beats.clear()
			note("grounded",a)
		return


func ongoing() -> bool:
	return not beats.is_empty() or not seams.is_empty() or not proof.pending.is_empty()


func finish_extra() -> void:
	proof.pending.clear()
	beats.clear()
	seams.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(proof.confirm):
		court.hits.landed.disconnect(proof.confirm)


func detail(out: Array) -> void:
	var inlay_path: Dictionary = strand if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("f6b349"),Color("87f9ff"),5)
	if grounded:
		return
	var t := 0.0 if rest else age
	for q: Dictionary in beats.values():
		var a: Vector3 = q.p.pos
		var side: Vector3 = q.side
		for i: int in [-1,1]:
			var b: Vector3 = a+side*i*0.29+UP*0.16*sin(t*14.0+i)
			Ink.line(out,a,b,0.067,SUN,1.16)
			Ink.line(out,b,b-q.axis*0.35+UP*0.085,0.061,ICE_BLUE,1.07)
	for q: Dictionary in seams:
		var prev: Vector3 = q.a
		var side := (q.a as Vector3).direction_to(q.b).cross(UP).normalized()
		for i in range(1,11):
			var u := float(i)/10.0
			var next: Vector3 = q.a.lerp(q.b,u)+side*sin(i*2.32+t*14.2)*sin(u*PI)*0.087
			Ink.line(out,prev,next,0.064,ICE_BLUE if q.link else SUN,1.3)
			prev = next
	if not trap.is_empty() or not wake.is_empty() or base.is_finite() or coat>0.0:
		var a := source.torso.global_position if coat>0.0 else base+UP*0.66
		if not trap.is_empty():
			a = trap.at+UP*0.21
		elif not wake.is_empty():
			a = wake.from
		if a.is_finite():
			for j in 4:
				var d := Vector3.RIGHT.rotated(UP,j*PI*0.5+t*2.2)
				Ink.line(out,a+d*0.17,a+d*0.37+UP*0.15,0.066,SUN,1.11)
	if is_instance_valid(gate) and not gate.broken:
		var centre := gate.global_position+UP*float(cfg.wall_height_m)
		for i in 10:
			var axis := flat_aim().cross(UP)
			var point := centre+axis*float(cfg.wall_half_m)*(i/5.0-1.0)
			Ink.line(out,point,point+UP*(0.17+0.064*sin(i*2.41+t*15.0)),0.077,SUN,1.04)
