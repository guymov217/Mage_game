extends "res://scripts/duel/pairs/hanging_lens.gd"
## THE CAROUSEL. A dark point hangs in the air and the room goes round it. He is lifted over the floor and swung once round at
## one even speed; outside him, slower, like planets, go the chairs and the small table that stood there, each turning about
## itself; and at the end everything leaves along its tangent, he the way he looks.
## The orbit is a bounded force on his own body, never a transform; loose stones keep their swept collision and their spent
## status throughout the ride. One row of data for each ending: seconds, radius, speed, lift, fling.
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Room := preload("res://scripts/duel/pairs/loose_room.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Sweep := preload("res://scripts/duel/pairs/ground_arc.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const VIOLET := Color("51248b")
const PEARL := Color("f3e7ff")
const HOLD := &"ord_carousel"
var proof := Proof.new()
var centre := {}
var riders := {}
var chips := {}
var spent_stones := {}
var next_pick := 0.0
var moons := []                      # the room's own things in orbit, and those already flung


func start() -> void:
	court.hits.landed.connect(proof.confirm)
	court.hits.landed.connect(_knocked_out)
	super()


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,Prism.LILAC],"sparks":[PEARL,Prism.PLUM],"light":Prism.LILAC,"n":14}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func bolt() -> void:
	if ev.has_meta(&"ord_drop_anchor"):
		var a: Vector3 = ev.get_meta(&"ord_drop_anchor")
		if a.is_finite() and sees(ev.tip,a+UP*float(cfg.high_m)):
			_gate(ev.tip,a+UP*float(cfg.high_m),ev.aim_dir,float(cfg.orb_m),"sail")
	else:
		super()


func plan() -> Array:
	return cfg.rides[spec.form]


## The point stays open cfg.zone_s where it stops; round its caster ("home") it goes with him.
func _gate(a: Vector3,b: Vector3,normal: Vector3,r: float,mode: String,k := 1.0,single := 0) -> Dictionary:
	var q := super(a,b,normal,r,mode,k,single)
	if mode not in ["wand","tow"]:
		q.end = float(q.end)+float(cfg.zone_s)-Tuning.f("levitation.hang_s")
	if single==-1:
		q.end = age+spec.duration_s
	return q


func _park(q: Dictionary) -> void:
	if q.mode in ["park","home"]:
		return
	super(q)
	q.end = age+float(cfg.zone_s)


func nova() -> void:
	var a := source.torso.global_position
	_gate(a,a,UP,float(cfg.home_m),"home",0.86)
	cue("charge_hum_rise",a)


func imbue() -> void:
	set_coat(_shed)
	var a := source.torso.global_position
	_gate(a,a,UP,float(cfg.hand_r),"home",1.0,-1)     # (the ring of stones: it touches nobody, it stops what flies)


func _open(q: Dictionary) -> void:
	if spec.form=="imbue":
		var a := source.torso.global_position
		_gate(a,a,UP,float(cfg.coat_m),"home",float(q.k),int(q.single))
		note("landed",a)
		return
	super(q)


func _move_gate(q: Dictionary,dt: float) -> void:
	if q.mode=="home":
		if q.single==-1 and coat<=0.0:
			gates.erase(q)
		elif is_instance_valid(source.torso):
			q.at = source.torso.global_position
		return
	super(q,dt)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var a: Vector3 = jet.to-jet.dir*0.46
	if gates.is_empty() and serial==0:
		_gate(a,a,jet.dir,float(cfg.orb_m),"tow")
	if gates.is_empty() or gates[0].mode!="tow":
		return
	var q: Dictionary = gates[0]
	q.at = a
	q.n = jet.dir
	if is_instance_valid(jet.hit.get("fighter")):
		centre = q
		_impact(jet.hit.fighter,jet.hit.part,jet.to,jet.dir,0.88,false)
		centre = {}


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _touch_gate(q: Dictionary) -> void:
	centre = q
	super(q)
	centre = {}


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and not centre.is_empty():
		if centre.mode in ["train","wheel","slide"]:
			_park(centre)
		proof.record(self,h,f,p,before,centre)
	return h


func _can_turn(f: Fighter,q: Dictionary,riding := false) -> bool:
	if not is_instance_valid(f) or not eligible(f) or not is_instance_valid(f.torso) or f.torso.freeze or is_instance_valid(f.grabbed_by) or f.holding!=null or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast"):
		return false
	if not riding and (not mobile(f) or f.state!="stand"):
		return false
	var a := f.torso.global_position
	return q in gates and q.mode!="fall" and a.distance_to(q.at)<=float(cfg.escape_m) and sees(a,q.at)


func _board(f: Fighter,_p: VoxelPart,q: Dictionary) -> void:
	if not _can_turn(f,q) or q.get("freed",false):
		return
	var span := control(f,float(plan()[0]))
	if span<=0.0:
		return
	var id := f.get_instance_id()
	riders[id] = {"f":f,"gate":q,"until":age+span,"given":0.0,"start":age,"id":id,"base":f.torso.global_position.y,"born":age,"span":span}
	if not f is Creature:
		f.fall(span+0.2)
	q["read"] = age
	_moons(q)
	cue("charge_hum_rise",q.at)
	note("orbit",id)


## The chairs and the small table that stood about the point go up with him.
func _moons(q: Dictionary) -> void:
	var foot := ground(q.at)
	if not foot.is_finite():
		return
	# (the largest first: a table in the sky says more than a lantern)
	var stock := Room.near(self,foot,float(cfg.moon_reach_m),float(cfg.moon_kg))
	stock.sort_custom(func(x,y): return Room.kg_of(x)>Room.kg_of(y) if absf(Room.kg_of(x)-Room.kg_of(y))>0.5 else x.pid<y.pid)
	for b: Breakable in stock:
		if moons.size()>=int(cfg.moon_n):
			return
		var l := Room.take(self,b)
		var arm: Vector3 = (l.mid()-q.at).slide(UP)
		l.upright = false
		moons.append({"l":l,"gate":q,"arm":arm if arm.length()>0.2 else flat_aim(),"y0":l.mid().y,"born":age,"n":moons.size(),"off":false})
		note("moon",b)


func _turn_moons(dt: float) -> void:
	for e: Dictionary in moons.duplicate():
		var l: RefCounted = e.l
		if e.off:
			if l.step(dt)!="":
				moons.erase(e)
			continue
		var riding := riders.values().any(func(q): return is_same(q.gate,e.gate))
		if not l.alive():
			moons.erase(e)
			continue
		var arm: Vector3 = e.arm
		var way := arm.normalized().cross(UP)
		if not riding or e.gate not in gates or e.gate.mode=="fall":
			e.off = true
			var hard := told.has("fling")
			l.fly(way*float(cfg.moon_fling if hard else 1.2)+UP*(1.1 if hard else 0.0),way.cross(UP)*-(5.0 if hard else 1.5))
			continue
		var u := clampf((age-float(e.born))/0.6,0.0,1.0)
		var r := lerpf(arm.length(),float(plan()[1])+float(cfg.moon_out_m)+0.12*int(e.n),minf(1.0,4.0*dt))
		arm = arm.normalized().rotated(UP,-float(cfg.moon_mps)/maxf(r,0.5)*u*dt)*r
		e.arm = arm
		var y := lerpf(float(e.y0),float(e.gate.at.y)+0.15+0.22*sin(age*1.4+int(e.n)*2.1),smoothstep(0.0,1.0,u))
		l.vel = ((Vector3(e.gate.at.x,y,e.gate.at.z)+arm-l.mid())/dt).limit_length(5.2)
		l.spin = Vector3(0.35*(int(e.n)-1),0.8,0.3).normalized()*0.9*u
		if l.step(dt) in ["broken","gone","wall"]:
			moons.erase(e)


func _knocked_out(h: HitEvent,f: Fighter,_p: VoxelPart,result: Dictionary) -> void:
	if retired or not is_instance_valid(f) or result.is_empty() or h.momentum()<=0.0 or result.get("stopped",false) or result.get("blocked",false):
		return
	var ride: Dictionary = riders.get(f.get_instance_id(),{})
	if not ride.is_empty():
		ride.until = age
		ride["hit"] = true
		note("hit_out",ride.id)


func _drive(ride: Dictionary,dt: float) -> void:
	var f: Fighter = ride.f if is_instance_valid(ride.f) else null
	var q: Dictionary = ride.gate
	if f==null or not _can_turn(f,q,true) or q.get("freed",false):
		riders.erase(ride.id)
		note("escaped",ride.id)
		return
	var row: Array = plan()
	var a := f.torso.global_position
	var rel: Vector3 = (a-q.at).slide(UP)
	var spoke := rel.normalized() if rel.length()>0.14 else flat_aim()
	var tangent := spoke.cross(UP)
	var u := clampf((age-float(ride.start))/maxf(0.05,float(ride.until)-float(ride.start)),0.0,1.0)
	var speed := Push.speed(self,f,float(row[2]))
	var look := Push.look(self,f)
	# He leaves the way he looks when the wheel passes it in its last quarter, or at its end.
	var release := age>=float(ride.until) or (u>0.75 and tangent.dot(look)>0.94)
	if not release and (is_same(ride.get("hit"),true) or age+dt>=float(q.end)):
		release = true
	if release and _hand_on(ride,tangent):
		return
	if release:
		riders.erase(ride.id)
		var v := tangent*Push.speed(self,f,float(row[4])*clampf(sqrt(spec.power),0.8,1.1))+UP*float(cfg.fling_up)
		if not _let_fly(ride,v):
			Push.kick(f,(tangent*speed-Knockback.com_velocity(f)).slide(UP).limit_length(2.0)*float(home.room.yields(f)))
		note("fling",ride.id)
		cue("hand_open",a)
		return
	var ease := smoothstep(0.0,0.22,u)
	var top: float = float(ride.base)+float(row[3])*(u if spec.form=="raise" else smoothstep(0.0,0.4,u))
	var want := tangent*speed*lerpf(0.35,1.0,ease)+spoke*clampf((float(row[1])-rel.length())*5.0,-3.0,3.0)
	want.y = clampf((top-a.y)*7.0,-2.5,3.4)
	if not sees(a,a+UP*0.5):
		want.y = minf(0.0,want.y)
	var flank := spoke*0.26
	var path := want.normalized()*0.43
	for i: int in [-1,0,1]:
		var b := a+flank*i
		if not _open_way(a,b) or not _open_way(b,b+path):
			riders.erase(ride.id)
			# In full swing he meets the pillar with all he has; hardly begun, the ride is only over.
			if u>0.4 and _let_fly(ride,tangent*speed+UP*0.6):
				note("fling",ride.id)
				cue("hand_open",a)
			else:
				note("braced",ride.id)
			return
	# What turns him: toward the middle, always, besides what makes good his speed.
	var pull := -spoke*speed*speed/maxf(0.4,rel.length())*dt
	var dv := (want-Knockback.com_velocity(f)).limit_length(float(cfg.steer_mps2)*dt)+pull*ease
	dv = dv.limit_length(maxf(0.0,float(cfg.total_mps)-float(ride.given)))
	ride.given += dv.length()
	Push.kick(f,(dv+UP*f.gravity*dt)*clampf(home.room.yields(f),0.0,1.0))


## The ride, the flight and the floor are one helplessness: he begins to rise cfg.help_s after he was taken up, never sooner than
## he is down (Push.launch).
func _let_fly(ride: Dictionary,v: Vector3) -> bool:
	var f: Fighter = ride.f
	var foot := ground(f.torso.global_position,8.0)
	var drop := maxf(0.0,f.torso.global_position.y-foot.y-0.4) if foot.is_finite() else 1.0
	var air := (v.y+sqrt(v.y*v.y+2.0*f.gravity*drop))/f.gravity
	return Push.launch(self,f,v,-1.0,maxf(air+float(cfg.rest_s),float(cfg.help_s)-(age-float(ride.born))))


## Free of everything that stands (what goes round with him is no wall).
func _open_way(a: Vector3,b: Vector3) -> bool:
	var off: Array[RID] = []
	for e: Dictionary in moons:
		if e.l.alive():
			off.append(e.l.b.get_rid())
	return a.distance_squared_to(b)<0.0001 or get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK,off)).is_empty()


## A row of small wheels passes him from one to the next, inside the one control he was caught with.
func _hand_on(ride: Dictionary,tangent: Vector3) -> bool:
	if spec.form not in ["burst","wall"] or age-float(ride.born)+float(ride.span)>float(cfg.most_s):
		return false
	var a: Vector3 = ride.f.torso.global_position
	var best := {}
	for q: Dictionary in gates:
		if is_same(q,ride.gate) or q.mode!="park" or q.get("freed",false):
			continue
		var to: Vector3 = (q.at-a as Vector3).slide(UP)
		if to.length()<float(cfg.pass_m) and to.normalized().dot(tangent)>-0.35 and (best.is_empty() or to.length()<(best.at-a as Vector3).slide(UP).length()):
			best = q
	if best.is_empty() or (ride.get("seen",[]) as Array).has(best.id):
		return false
	ride["seen"] = (ride.get("seen",[]) as Array)+[ride.gate.id,best.id]
	ride.gate = best
	ride.start = age
	ride.until = age+float(ride.span)
	(ride.f as Fighter).down_timer = maxf(ride.f.down_timer,float(ride.span)+0.2)
	note("passed_on",ride.id)
	return true


func _loose(p: SolidPieces.Piece) -> bool:
	# A chip already used for this screen cannot be caught straight
	# back out of its exit velocity. Other spells retain their claims.
	if spent_stones.has(p.id):
		return false
	for tag: StringName in [&"wash_stock",&"trawl_load",&"ord_calcified",&"ord_blood_thread",&"loose_rust",&"frost_lift",&"falling_palm",&"ball_chain"]:
		if p.has_meta(tag):
			return false
	return p.state in [SolidPieces.LOOSE,SolidPieces.REST] and p.mat in ["stone_pebble","stone","iron","wood","clay"] and not p.energy and p.fade_s<=0.0 and p.heat<=0.0 and p.charge<=0.0 and not p.has_meta(&"water_globe") and not p.has_meta(&"catcher_hold")


func _collect() -> void:
	if not is_instance_valid(watch):
		return
	for p: SolidPieces.Piece in watch.pieces:
		if chips.size()>=int(cfg.chip_cap):
			break
		if not _loose(p) or p.has_meta(HOLD):
			continue
		for q: Dictionary in gates:
			if q.mode not in ["park","wand","tow","home"] or p.pos.distance_to(q.at)>float(cfg.collect_m) or not sees(p.pos,q.at):
				continue
			p.set_meta(HOLD,self)
			chips[p.id] = {"p":p,"gate":q}
			note("chip",p.id)
			break


func _let_go(p: SolidPieces.Piece) -> void:
	if p.has_meta(HOLD) and p.get_meta(HOLD)==self:
		p.remove_meta(HOLD)
	chips.erase(p.id)


func _spinning(p: SolidPieces.Piece,q: Dictionary) -> bool:
	return is_instance_valid(watch) and p in watch.pieces and p.has_meta(HOLD) and p.get_meta(HOLD)==self and _loose(p) and q in gates and q.mode!="fall" and p.pos.distance_to(q.at)<float(cfg.collect_m)+0.22 and sees(q.at,p.pos)


func _spin(p: SolidPieces.Piece,q: Dictionary,dt: float) -> void:
	if not _spinning(p,q):
		_let_go(p)
		return
	var axis := Vector3(0.13,1.0,-0.36).normalized()
	var arm: Vector3 = p.pos-q.at
	var radial := arm.slide(axis)
	var spoke := radial.normalized() if radial.length()>0.1 else Vector3.RIGHT
	var desired := spoke.cross(axis)*Tuning.f("combo.carousel.tangent_speed")
	desired += spoke*(minf(float(cfg.collect_m)-0.3,Tuning.f("combo.carousel.radius_m")+0.35)-radial.length())*5.1-axis*arm.dot(axis)*4.6
	p.ground = false
	p.state = SolidPieces.LOOSE
	p.vel = p.vel.move_toward(desired.limit_length(5.6)+UP*p.g*dt,dt*36.0)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or p.state!=SolidPieces.FLY or p.ward_hit or p.has_meta(&"catcher_hold") or (is_instance_valid(p.caster) and not Garden.still_opposed(source,p.caster)):
		return {}
	var best := {}
	for q: Dictionary in chips.values():
		var chip: SolidPieces.Piece = q.p
		if not _spinning(chip,q.gate):
			continue
		var u := Sweep.entry(p.pos,p.pos+motion,chip.pos,chip.radius+p.radius)
		if not is_finite(u) or u>=float(best.get("fraction",2.0)):
			continue
		var a := p.pos+motion*u
		if sees(a,chip.pos):
			best = {"curtain":self,"fraction":u,"at":a,"chip":chip}
	return best


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or p.state!=SolidPieces.FLY or p.ward_hit or p.has_meta(&"catcher_hold") or (is_instance_valid(p.caster) and not Garden.still_opposed(source,p.caster)):
		return false
	var chip: SolidPieces.Piece = cut.chip
	if not chips.has(chip.id) or not _spinning(chip,chips[chip.id].gate):
		return false
	spent_stones[chip.id] = true
	_let_go(chip)
	chip.state = SolidPieces.LOOSE
	chip.vel = motion_axis(p)*2.15
	watch.cut_at_curtain(p,cut.at,-motion_axis(p))
	note("screened",p.id)
	_flash(cut.at,UP,1.0)
	return true


func upkeep(dt: float) -> void:
	super(dt)
	proof.step(self,_board)
	for ride: Dictionary in riders.values():
		_drive(ride,dt)
	if age>=next_pick and not gates.is_empty():
		next_pick = age+float(cfg.gather_s)
		_collect()
	for q: Dictionary in chips.values():
		_spin(q.p,q.gate,dt)
	_turn_moons(dt)


func extra() -> bool:
	return super() or not riders.is_empty() or not moons.is_empty()


func thing_strikes(l: RefCounted,f: Fighter,p: VoxelPart,at: Vector3,v: float) -> void:
	if riders.has(f.get_instance_id()) or not eligible(f) or DuelWard.covers(f,l.vel.normalized()):
		return
	strike(f,p,at,l.vel.normalized(),minf(budget,l.kg*v*0.5),spec.subject)
	note("moon_struck",f.get_instance_id())
	Room.bowl(self,l,f,v)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or school not in ["gravity","levitation"]:
		return
	for q: Dictionary in gates:
		if q.mode=="fall" or q.at.distance_to(at)>float(q.r)+r or not sees(at,q.at):
			continue
		if school=="gravity":
			if q.mode=="wand":
				coat = 0.0
			if q.mode=="tow":
				held = -1.0
				jet.clear()
			var a := ground(q.at,13.0)
			q.goal = a+UP*0.07 if a.is_finite() else q.at-UP*2.0
			q.mode = "fall"
			q.end = age+1.2
			note("dropped",q.id)
		else:
			q["freed"] = true
			note("freed",q.id)
	if school=="levitation":
		for ride: Dictionary in riders.values():
			var f: Fighter = ride.f
			if is_instance_valid(f) and is_instance_valid(f.torso) and f.torso.global_position.distance_to(at)<r+0.48 and sees(at,f.torso.global_position):
				riders.erase(ride.id)
				note("freed",ride.id)


func stop_all() -> void:
	for q: Dictionary in chips.values():
		_let_go(q.p)
	proof.pending.clear()
	riders.clear()
	for e: Dictionary in moons:
		e.l.settle()
	moons.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits):
		if court.hits.landed.is_connected(proof.confirm):
			court.hits.landed.disconnect(proof.confirm)
		if court.hits.landed.is_connected(_knocked_out):
			court.hits.landed.disconnect(_knocked_out)
	super()


func glows() -> Array:
	var list := super()
	for e: Dictionary in list:
		e.c = Prism.LILAC
	return list


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var gleam_from: Vector3 = jet.from
		var gleam_to: Vector3 = jet.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if quiet else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*5.0-gleam_phase,1.0)<0.21
			var facet_p := gleam_from.lerp(gleam_to,facet_u)
			out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("ffebd2") if facet_lit else Color("9a73ff"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	var t := 0.0 if quiet else age
	if not trap.is_empty() or not marks.is_empty():
		Prism.paint(self,out)
	if not jet.is_empty():
		Ink.line(out,jet.from,jet.to,0.066,Prism.LILAC,0.75)
	# A dark violet point with one thin pearl ring, as wide as the ride; a fainter one where the furniture goes.
	for q: Dictionary in gates:
		var a: Vector3 = q.at
		var small := 0.42 if q.mode=="fall" else 1.0
		var ring_ := small*(Tuning.f("combo.carousel.radius_m") if q.mode!="home" else float(plan()[1]) if q.single!=-1 else 0.95)
		var busy_ := riders.values().any(func(x): return is_same(x.gate,q))
		if q.mode!="home":
			var core := 0.17*small*(1.0+0.12*sin(t*5.0))
			for i in 14:
				var d := Vector3(rnd(i,1)-0.5,rnd(i,2)-0.5,rnd(i,3)-0.5).normalized()
				Prism._v(out,a+d*core,0.15*small,Color("1c0b38") if i%3 else VIOLET)
			for i in 6:
				var d := Vector3(rnd(i,4)-0.5,rnd(i,5)-0.5,rnd(i,6)-0.5).normalized().rotated(UP,t*2.0)
				Prism._v(out,a+d*core*1.9,0.045*small,PEARL)
		var tilt := Vector3(0.10,1.0,-0.16).normalized()
		var n := clampi(int(ring_*44.0),24,120)
		for i in n:
			var d := Vector3.RIGHT.slide(tilt).normalized().rotated(tilt,TAU*i/n)
			var lit := fposmod(float(i)/n+t*0.42,1.0)<0.12
			out.append(VoxelShape.cube(a+d*ring_,0.047 if not lit else 0.075,PEARL if lit or i%2 else Prism.LILAC,1.5 if lit else 0.7))
		if busy_:
			var wide := float(plan()[1])+float(cfg.moon_out_m)
			for i in 70:
				var d := Vector3.RIGHT.rotated(UP,TAU*i/70.0-t*0.8)
				if i%7<3:
					out.append(VoxelShape.cube(a+d*wide,0.04,VIOLET,0.55))
	# The bow he draws behind him.
	for ride: Dictionary in riders.values():
		if is_instance_valid(ride.f) and is_instance_valid(ride.f.torso):
			var hub: Vector3 = ride.gate.at
			var rel: Vector3 = ride.f.torso.global_position-hub
			for i in 26:
				var p := hub+rel.rotated(UP,0.12+i*0.062)
				for lift: float in [-0.22,0.0,0.22]:
					out.append(VoxelShape.cube(p+UP*lift*(1.0-i/30.0),0.07*(1.0-i/28.0),PEARL if is_zero_approx(lift) else Prism.LILAC,0.95*(1.0-i/27.0)))
	for flash: Dictionary in flashes:
		for i in 7:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/7.0)
			var v := float(age-flash.born)
			Prism._v(out,flash.at+d*v*2.62+UP*v,0.081,PEARL)
