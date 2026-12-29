extends "res://scripts/duel/pairs/fire_front.gd"
## A real sound front leaves a finite charge in the cloth. Every
## discharge takes the token before jolting either side of a contact.
const Wire := preload("res://scripts/duel/pairs/arc_path.gd")
const TAG := &"ord_static_cuffs"
const PALE := Color("f0fcff")
const ELECTRIC := Color("489aff")
var cuffs := {}
var snaps := []
var spent := {}
var next_scan := 0.0


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[MINT,SKY,PALE],"light":MINT,"sparks":[ELECTRIC,PALE],"n":13}


func _feed(_q: Dictionary,_old: float,_now: float) -> void: pass
func arcane(_at: Vector3,_r: float) -> void: pass
func water(_at: Vector3,_r: float) -> void: pass  # Real cloth contact is handled by felt().


func _touch_arc(q: Dictionary,old: float,now: float) -> void:
	if spec.form=="beam" and not muted:
		var a: Vector3 = q.from
		var axis: Vector3 = q.dir
		for f: Fighter in others():
			if not eligible(f) or not struck.has(f.get_instance_id()) or not is_instance_valid(f.torso):
				continue
			var pt := skin_at(f,a)
			var along := (pt-a).dot(axis)
			if along<=old or along>now or (pt-a).slide(axis).length()>float(cfg.front_m):
				continue
			var path := _path(a,pt)
			var p := brushes(f,pt,0.51) if f is Creature else f.torso
			if path<=0.0 or not is_instance_valid(p) or p.severed or p.missing or warded(f,axis,pt,"sound"):
				continue
			var h := blow(f,p,pt,axis,budget*0.081*path,"sound","blunt")
			if h!=null:
				h.set_meta(&"school_trial",true)
				h.set_meta(&"bone_safe",true)
				eats(h,float(cfg.pit_m)*0.42)
				note("sustain",f.get_instance_id())
	super(q,old,now)


func _control(f: Fighter,k: float) -> void:
	# Only the discharge can spend a control claim. A fresh sound
	# strike keeps all its immediate physical pressure.
	var id := f.get_instance_id()
	if spent.has(id) or f.has_meta(TAG) or not eligible(f):
		return
	if f is Creature and (f.boss or f.reactor().guarded()):
		return
	f.set_meta(TAG,get_instance_id())
	cuffs[id] = {"f":f,"id":id,"end":age+Tuning.f("combo.static.hold_s"),"born":age,
		"k":clampf(k*spec.power,0.46,1.0)*Tuning.f("combo.payload_share")}
	note("primed",id)


func _release(q: Dictionary) -> void:
	cuffs.erase(q.id)
	spent[q.id] = true
	if is_instance_valid(q.f) and q.f.get_meta(TAG,0)==get_instance_id():
		q.f.remove_meta(TAG)


func _drain(q: Dictionary,at: Vector3) -> void:
	_release(q)
	splash(at,UP,7,1.28,0.042,[MINT,SKY],0.74)
	note("grounded",q.id)


func _twitch(f: Fighter,k: float) -> void:
	if not eligible(f) or not is_instance_valid(f.torso) or Knockback.guarded(f) or f.state in ["down","rising"] or controlled.has(f.get_instance_id()):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := float(cfg.stagger_s)*k*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.055 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		note("resisted",f.get_instance_id())
		return
	controlled[f.get_instance_id()] = true
	f.stagger = maxf(f.stagger,span)
	if is_instance_valid(court.matter):
		court.matter.add_part(f.torso,"charge",k)
	if not f is Creature:
		for side: String in ["L","R"]:
			if not f.hand_works(side):
				continue
			var sleeve: VoxelPart = f.arm[side].fore
			if is_instance_valid(sleeve) and not sleeve.freeze and not sleeve.severed and not sleeve.missing:
				var d := UP+(sleeve.global_position-f.torso.global_position).slide(UP).normalized()*0.49
				sleeve.apply_central_impulse(d*sleeve.mass*float(cfg.flap_mps)*k)
	note("twitch",f.get_instance_id())


func _snap(q: Dictionary,at: Vector3,why: String,other: Fighter=null) -> void:
	if not cuffs.has(q.id):
		return
	_release(q)
	var b: Vector3 = q.f.torso.global_position
	var a := at
	if other!=null and other!=source and eligible(other):
		a = other.torso.global_position
		var id := other.get_instance_id()
		if cuffs.has(id):
			_release(cuffs[id])
		spent[id] = true
		_twitch(other,q.k)
	_twitch(q.f,q.k)
	snaps.append({"a":a,"b":b,"born":age})
	splash(b,UP,13,2.71,0.045,[PALE,MINT,ELECTRIC],1.11)
	cue("fuse_spit",b)
	note("discharged",why)


func _touching(q: Dictionary) -> bool:
	var f: Fighter = q.f
	var sphere := SphereShape3D.new()
	sphere.radius = float(cfg.hand_m)
	var scan := PhysicsShapeQueryParameters3D.new()
	scan.shape = sphere
	scan.collision_mask = VoxelPart.LAYER_WORLD|VoxelPart.LAYER_BODY|VoxelPart.LAYER_WEAPON
	var bare := ""
	var world := get_world_3d().direct_space_state
	if not f is Creature:
		var cs: Caster = home.room.hand(f.slot)
		if is_instance_valid(cs) and is_instance_valid(cs.wizard):
			bare = "L" if cs.wizard.wand_side()=="R" else "R"
	var points := []
	if not f is Creature:
		for hand: String in ["L","R"]:
			if f.hand_works(hand):
				points.append({"at":f.hand_world(hand),"bare":hand==bare and f.weapons.get(hand)==null})
	points.append({"at":f.torso.global_position,"bare":false})
	for spot: Dictionary in points:
		var pt: Vector3 = spot.at
		scan.transform = Transform3D(Basis.IDENTITY,pt)
		sphere.radius = float(cfg.hand_m) if pt!=f.torso.global_position else minf(0.29,f.torso.half_ext.length())
		for h: Dictionary in world.intersect_shape(scan,16):
			var col: Object = h.collider
			if col is Breakable and not col.broken and court.is_ancestor_of(col):
				if spot.bare and col.kind in ["stone","marble"] and col.family!="tile" and col.node not in court.ids("floor"):
					_drain(q,pt)
					return true
				if col.kind in ["iron","bronze","steel","metal"]:
					_snap(q,pt,"metal")
					return true
			if col is Weapon and col.holder!=f and col.material_count(["steel","iron","bronze"])>0 and sees(pt,col.global_position):
				_snap(q,pt,"metal")
				return true
			if col is VoxelPart and is_instance_valid(col.fighter) and col.fighter!=f and not col.severed and not col.missing and sees(pt,col.global_position):
				var other := col.fighter as Fighter
				if is_instance_valid(other) and (other==source or eligible(other)):
					_snap(q,pt,"touch",other)
					return true
	return false


func _test_charge(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or q.f.get_meta(TAG,0)!=get_instance_id() or not eligible(q.f) or age>=float(q.end):
		_release(q)
		return
	var f: Fighter = q.f
	if spec.form=="imbue":
		_snap(q,source.torso.global_position,"coat")
		return
	if _touching(q):
		return
	if Wire.wet(self,f):
		_snap(q,f.torso.global_position-UP*0.63,"wet")
		return
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		for plate: Dictionary in p.get_meta(&"armor",[]):
			if ClashSound.is_metal(plate.mat) and 1 in plate.on:
				_snap(q,p.global_position,"metal")
				return


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	snaps = snaps.filter(func(q):return age-float(q.born)<0.29)
	if age<next_scan:
		return
	next_scan = age+float(cfg.read_s)
	for q: Dictionary in cuffs.values():
		if cuffs.has(q.id):
			_test_charge(q)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["earth","metal","water"]:
		return
	for q: Dictionary in cuffs.values():
		if not is_instance_valid(q.f) or not eligible(q.f):
			continue
		var p := brushes(q.f,at,r)
		if p==null or not sees(at,p.global_position):
			continue
		if school=="earth":
			_drain(q,at)
		else:
			_snap(q,at,"metal" if school=="metal" else "wet")


func active() -> bool:
	return super() or not cuffs.is_empty() or not snaps.is_empty()


func retire() -> void:
	for q: Dictionary in cuffs.values():
		_release(q)
	snaps.clear()
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	var x := flat_aim().cross(UP)
	var prev := at
	for i in 6:
		var a := at+UP*(i+1)*0.212*k+x*sin(t*8.1+seed+i*2.7)*0.134
		Ink.line(out,prev,a,0.056,ELECTRIC if i%2 else PALE,1.12)
		prev = a


func _details(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in fronts:
		for j in 3:
			var a: Vector3 = q.at+UP*j*0.128
			if q.ring:
				a = q.from+flat_aim().rotated(UP,TAU*j/3.0)*float(q.radius)
			_flame(out,a,0.46,t,j)
	for q: Dictionary in cuffs.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var f: Fighter = q.f
		var b := f.head if is_instance_valid(f.head) and not f.head.missing else f.torso
		for j in 13:
			var axis := flat_aim().rotated(UP,TAU*j/13.0)
			var top := b.global_position+axis*0.21+UP*0.17
			var whisker := top+axis*0.13+UP*(0.213+0.055*sin(t*8.4+j))
			Ink.line(out,top,whisker,0.037,PALE if j%2 else ELECTRIC,0.91)
			var a := f.torso.global_position+axis*0.37
			Ink.line(out,a-UP*0.21,a+axis*0.081+UP*(0.087+0.08*cos(t*6.19+j)),0.034,MINT,1.12)
	for q: Dictionary in snaps:
		var prev: Vector3 = q.a
		for j in 8:
			var pt: Vector3 = q.a.lerp(q.b,(j+1)*0.125)
			pt += flat_aim().cross(UP)*sin(j*2.51)*0.107
			Ink.line(out,prev,pt,0.066,PALE,1.28)
			prev = pt


func glows() -> Array:
	var lights := []
	if quiet:
		return lights
	for q: Dictionary in cuffs.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			lights.append({"at":q.f.torso.global_position+UP*0.48,"c":SKY,"e":0.97,"r":1.47})
			if lights.size()>=2:
				break
	return lights
