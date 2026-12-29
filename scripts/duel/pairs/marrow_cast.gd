extends "res://scripts/duel/pairs/mass_front.gd"
## The physical front waits for its paid contact. The guard never
## requests a size lease or takes a skeleton slot before finding stock.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Field := preload("res://scripts/duel/pairs/iron_field.gd")
const Guard := preload("res://scripts/duel/pairs/marrow_guard.gd")
const Anatomy := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Fingers := preload("res://scripts/duel/pairs/bone_hands.gd")
const STEEL := Color("9fb3c8")
const LILAC := Color("cfb9ff")
const SOUL := Color("67dca1")
var guards := []
var spent := 0
var tint := STEEL
var jet_ivory_light := 0.13
var rig_role := 0


func start() -> void:
	if spec.payload == "levitation":
		tint = LILAC
		rig_role = 4
	elif spec.payload == "metal":
		rig_role = 5
	court.solid.contacted.connect(_on_guard)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,Fingers.BONE,tint],"sparks":[SOUL,tint],"light":SOUL,"n":12}


func _picture(t: float,_speed: float,_lens: Dictionary) -> Array:
	var out := []
	if spec.subject=="metal":
		Emblem.stud(out,Vector3.ZERO,1.03)
	else:
		for j in 13:
			var point := Vector3.FORWARD*(0.48-j*0.074)
			out.append(VoxelShape.cube(point,0.093,Fingers.IVORY if j!=8 else SOUL,0.1))
			if j in [2,3,5,11]:
				var radius := 0.142 if j==3 else 0.083
				for i in 6:
					var spoke := UP.rotated(Vector3.FORWARD,i*TAU/6.0+(0.0 if quiet else 2.4*t))
					out.append(VoxelShape.cube(point+spoke*radius,0.073,tint,0.27))
	for sign_: float in [-1.0,1.0]:
		for j in 4:
			var p := Vector3.RIGHT*sign_*(0.078+j*0.025)+Vector3.BACK*(0.1+j*0.074)
			out.append(VoxelShape.cube(p,0.072,SOUL if j==3 else Fingers.BONE,0.35))
	return out


func _size(_p: SolidPieces.Piece) -> void:
	# The steel keeps its size. Only a lodged stud adds mass.
	pass


func _send(dir: Vector3,part: float) -> void:
	var p := throw_body("necromancy",budget*part,_arrive,_picture.bind({}),ev.tip,dir,float(cfg.speed_mps))
	if p!=null:
		p.kind = "blunt"
		p.hits = p.bounces+1
		p.can_sever = false
		p.g = 0.0
		p.g_after = 0.0
		p.radius = float(cfg.radius_m)
		p.clash_r = p.radius+0.018
		note("launched",p.id)


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal",ev.tip)


func _space_for_bone() -> bool:
	if duel==null:
		return home.room.d.projectiles.summon_space()
	var slots := Tuning.i("duel.max_summons")
	for node: Node in court.get_children():
		if not node.is_queued_for_deletion() and node.get_meta(&"raised_by",-1)==source.get_instance_id():
			slots -= 1
	return slots>0


func rouse(at: Vector3, foe: Fighter = null) -> Guard:
	if retired or not is_instance_valid(source) or not source.alive or not at.is_finite():
		return null
	var max_guards := 2 if spec.form in ["wall","nova"] else 1
	if spent>=max_guards:
		return null
	if not _space_for_bone():
		note("full")
		return null
	var stock := Fingers.nearest(self,at,float(cfg.bone_m),true)
	if stock.is_empty():
		note("bare")
		return null
	var body := Guard.new()
	var way := flat_aim()
	var side := way.cross(UP)
	var foot := Vector3.INF
	for off: Vector3 in [Vector3.ZERO,-way*0.92,side*0.94,-side*0.94,way*0.97,side*1.41,-side*1.41]:
		var pt := ground(at+off)
		if body.can_stand(self,pt) and sees(stock.at+UP*0.07,pt+UP*0.72) and sees(at+UP*0.08,pt+UP*0.77):
			foot = pt
			break
	if not foot.is_finite() or not Fingers.spend(stock):
		body.free()
		note("no_room")
		return null
	var hp := Tuning.f("necromancy.skeleton_J")*(1.0 if spec.form=="raise" else Tuning.f("combo.payload_share"))
	body.quarry = foe
	body.wake(self,foot,way,stock.at,hp)
	guards.append(body)
	spent += 1
	if duel==null:
		home.room.d.projectiles.register_summon(body)
	home.scar.mark(foot,0.4,"soil")
	cue("bone_click",foot)
	note("risen",body.get_instance_id())
	return body


func _open(q: Dictionary) -> void:
	if spec.form=="raise" and rouse(q.at)!=null:
		return
	# An empty grave can still discharge the carried point.
	super(q)


func setup_site(_q: Dictionary) -> void: pass
func update_site(_q: Dictionary,_dt: float) -> void: pass


func on_surface(hit: Dictionary,_k: float) -> void:
	if spec.subject=="necromancy":
		rouse(hit.at+hit.normal*0.069)


func _on_guard(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first",false) or hit.get("collider") not in guards:
		return
	var body: Guard = hit.collider
	if p.school=="life":
		body.retire()
		note("dust")
		return
	var energy := maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0)))
	harm_guard(body,energy,p.school)


func harm_guard(body: Guard,amount: float,_school: String) -> void:
	body.hp -= amount
	note("rattled",amount)
	if body.hp<=0.0:
		body.retire()


func dismiss(body: Guard) -> void:
	guards.erase(body)
	cut_loose(body)
	if retired or not is_inside_tree():
		return
	var pt := body.global_position+UP*0.92
	splash(pt,UP,21,3.16,0.079,[Fingers.IVORY,Fingers.BONE,SOUL],0.14)
	cue("bone_crack",pt)
	note("crumbled",pt)


func cut_loose(body: Guard) -> void:
	if is_instance_valid(body.chain) and not body.chain.done:
		body.chain.release("lost")
	body.lead = {}


func _live_foe(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and eligible(f)


func choose(body: Guard) -> Fighter:
	if _live_foe(body.quarry):
		return body.quarry
	var r := float(cfg.seek_m)
	var next: Fighter
	for f: Fighter in others():
		if not _live_foe(f) or used.has(f.get_instance_id()):
			continue
		var pt := f.torso.global_position
		var d := body.global_position.distance_to(pt)
		if d<r and body.clear_to(pt):
			next = f
			r = d
	body.quarry = next
	return next


func collar(body: Guard,f: Fighter) -> Vector3:
	var ref := body.global_position+UP*1.12
	var p := brushes(f,ref,float(cfg.seek_m)) if f is Creature else f.torso
	if not is_instance_valid(p) or p.severed or p.missing:
		return Vector3.INF
	body.grip_part = p
	var delta := p.to_local(ref).clamp(-p.half_ext,p.half_ext)
	if not f is Creature:
		delta.y = p.half_ext.y*0.76
	return p.to_global(delta)


func rake(body: Guard,f: Fighter,at: Vector3) -> bool:
	if not _live_foe(f) or not body.clear_to(at) or warded(f,body.face,at,"necromancy"):
		return false
	var p := body.grip_part
	if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	var h := blow(f,p,at,body.face,budget*0.28,"necromancy")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.74)
	if spec.form=="raise" or not told.has("pressure"):
		pay_off(f,body.face,1.07/maxf(0.1,Tuning.f("knockback.gain_hit")),Anatomy.print_of(),"necromancy")
		note("pressure",f.get_instance_id())
	body.fist = 1.0
	note("raked",p)
	return true


func _beat_guard(_body: Guard,_dt: float) -> void: pass
func _after_guard(_dt: float) -> void: pass
func _leave() -> void: pass


func upkeep(dt: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	for body: Guard in guards.duplicate():
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			guards.erase(body)
			continue
		if body.step(dt):
			body.fist = move_toward(body.fist,0.0,dt*3.7)
			_beat_guard(body,dt)
	_after_guard(dt)


func extra() -> bool:
	return not guards.is_empty() or super()


func stop_all() -> void:
	for body: Guard in guards.duplicate():
		if is_instance_valid(body):
			if retired:
				body.pair = null
				cut_loose(body)
			body.retire()
	guards.clear()
	_leave()
	super()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="life":
		return
	for body: Guard in guards.duplicate():
		if body.gap(at)<=r:
			body.retire()
			note("dust")
	if spec.subject=="necromancy":
		disperse(at,r)


func _decorate(_out: Array,_body: Guard,_hands: PackedVector3Array) -> void: pass
func _extras(_out: Array) -> void: pass


func paint(out: Array) -> void:
	var clock := 0.0 if quiet else age
	for body: Guard in guards:
		if is_instance_valid(body) and not body.dead and body.growth>0.001:
			var hands := body.pose(out,clock,rig_role)
			_decorate(out,body,hands)
	for q: Dictionary in marks+fields:
		_site_art(out,q.at,q.r,clock,not q.has("end"))
	if not trap.is_empty():
		_site_art(out,trap.at,trap.r,clock,true)
	if not jet.is_empty():
		var a: Vector3 = jet.from
		var b: Vector3 = jet.to
		var n := clampi(ceili(a.distance_to(b)/0.14),1,130)
		for i: int in n:
			var offset := UP*(0.068*sin(0.8*i-clock*6.7))
			var mid := a.lerp(b,float(i)/n)
			out.append(VoxelShape.cube(mid+offset,0.102,Fingers.IVORY,jet_ivory_light))
			out.append(VoxelShape.cube(mid-offset,0.061,tint,0.67))
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var ref := source.torso.global_position
		var d := flat_aim()
		var side := d.cross(UP)
		Fingers.hand(out,ref+UP*0.43+side*0.43,UP,d,0.81,0.46)
		Anatomy.bone(out,ref+side*0.26,ref+UP*0.43+side*0.43,0.063,tint)
	for q: Dictionary in pops:
		var u := clampf((age-float(q.born))/0.48,0.0,1.0)
		for i in 9:
			var d := UP.rotated(Vector3.FORWARD,i*TAU/9.0)
			out.append(VoxelShape.cube(q.at+d*(0.07+0.36*u),0.066,tint,0.59*(1.0-u)))
	_extras(out)


func _site_art(out: Array,at: Vector3,r: float,t: float,primed: bool) -> void:
	var span := 0.83 if spec.form=="wall" else r
	var height := 0.055 if primed else (0.52 if spec.form=="wall" else 0.19)
	for i in 21:
		var d := Vector3.RIGHT.rotated(UP,TAU*i/21.0)
		var pos := at+d*span+UP*height
		out.append(VoxelShape.cube(pos,0.101,tint if i%3 else SOUL,0.49))
		if i%3==0:
			Anatomy.bone(out,pos-d*0.14,pos-d*0.14+UP*(0.07+height*0.72),0.062)
	if spec.form=="wall":
		_wall_art(out,at,flat_aim().cross(UP),t,primed)
	elif spec.form in ["rune","raise"]:
		Fingers.hand(out,at+UP*height,UP,flat_aim(),0.8 if primed else 1.12,0.49)


func _wall_art(_out: Array,_at: Vector3,_across: Vector3,_t: float,_primed: bool) -> void: pass
