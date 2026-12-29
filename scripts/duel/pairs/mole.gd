extends "res://scripts/duel/pairs/mass_stone.gd"
## The crater spends the rock. The paid animal still needs a continuous
## top layer and a leg on the ground when the moving ridge opens.
const Runner := preload("res://scripts/duel/pairs/field_runner.gd")
const Cover := preload("res://scripts/duel/pairs/fold_cover.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const RUSSET := Color("b76237")
const HONEY := Color("ffbd5a")
var pets := []
var cover: Cover
var centre := Vector3.INF
var ridge := []
var born := false
var tiles := []
var quiet := false


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	cover = Cover.new(self)
	tiles = court.ids("floor")
	super()


func supports(f: Fighter) -> bool:
	return super(f) and (not f is Creature or int(f.memory.get("summoner",-1))!=source.slot)


func can_bite(f: Fighter,single := 0) -> bool:
	if not eligible(f) or f==source or not f.alive or left_for(f)<0.09 or f.in_air() or (single!=0 and f.get_instance_id()!=single):
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func punch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k := 1.0) -> bool:
	if not super(f,p,at,d,k):
		return false
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func _soil(at: Vector3,body: Runner = null) -> Vector3:
	if not at.is_finite():
		return Vector3.INF
	var ignore: Array[RID] = []
	if body!=null:
		ignore.append(body.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(at+UP*0.141,at-UP*0.34,MASK,ignore)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.67 or hit.collider==court.floor_body:
		return Vector3.INF
	var b := SolidPieces.breakable_of(hit.collider)
	if b==null or b.broken or b.kind not in ["stone","slate","marble","earth","dirt"] or (b.masonry and b.node not in tiles):
		return Vector3.INF
	for spell: Node in home._alive():
		if spell==self or spell.retired:
			continue
		var sheet: Variant = spell.get("ice")
		if sheet is IceFloor and sheet.has(hit.position):
			return Vector3.INF
	for water: Dictionary in home.water_floor.pools:
		if water.chill>0.0 and hit.position.distance_to(water.at)<float(water.r):
			return Vector3.INF
	return hit.position


func _dig(a: Vector3,single := 0) -> void:
	if born or retired or not a.is_finite():
		return
	var foot := ground(a)
	if not foot.is_finite() or not _soil(foot).is_finite():
		note("hardpan")
		return
	var body := Runner.new()
	if not body.unfold(self,foot,flat_aim(),float(cfg.pet_s),single,false,float(cfg.hp)*Tuning.f("combo.payload_share")):
		body.free()
		return
	born = true
	centre = foot
	body.ready_at = age+float(cfg.first_s)
	body.mode = "burrow"
	body.emerge(false)
	body.trace(0.11)
	cue("rock_roll",foot)
	note("tunnel",foot)


func after(f: Fighter,at: Vector3,_d: Vector3) -> void:
	if spec.form in ["bolt","beam","rune","imbue"]:
		_dig(at,f.get_instance_id() if spec.form=="imbue" else 0)


func surface(hit: Dictionary,_k: float) -> void:
	_dig(hit.at+hit.normal*0.087)


func burst() -> void:
	sweep(float(cfg.burst_m),true)
	_dig(feet_point()+flat_aim()*1.29)


func nova() -> void:
	sweep(float(cfg.nova_m),false)
	_dig(feet_point()+flat_aim()*1.47)


func spray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age<beat_at or jet.hit.is_empty():
		return
	beat_at = age+float(cfg.beat_s)
	if is_instance_valid(jet.hit.get("fighter")):
		receive(jet.hit.fighter,jet.hit.part,jet.to,jet.dir)
	else:
		_dig(jet.to-jet.dir*0.093)


func build(at: Vector3,post: bool) -> void:
	var forward := flat_aim()
	var side := forward.cross(UP)
	var entry := ground(at+forward*0.64)
	_dig(entry)
	for i in range(-2,3):
		if post and i!=0:
			continue
		var spot := ground(at+side*i*0.76)
		if spot.is_finite() and sees(ev.tip,spot+UP*0.31):
			cover.plant(spot,Vector3(0.71,0.86 if post else 0.56,0.71))
		if not post:
			var edge := ground(at+forward*0.67+side*i*0.76)
			if edge.is_finite():
				ridge.append(edge)


func glacier_cover() -> bool:
	return cover!=null and cover.active()


func worn(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0 and h.kind!="burn" and h.momentum()>0.0:
		super(h,p)
		coat = 0.0


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		counters.append(coat_grab(source.grabbed_by.f,source.torso.global_position))
		note("shed")
	super()
	if told.has("shed"):
		coat = 0.0


func _open(body: Runner) -> void:
	body.mode = "surface"
	body.emerge(true)
	body.timer = age+float(cfg.open_s)
	body.count += 1
	splash(body.global_position,UP,16,3.43,0.117,Art.STRATA,0.18)
	cue("rock_knock",body.global_position)
	var q := body.target(float(cfg.bite_m),true)
	if q.is_empty():
		note("evaded")
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var foot := body.floor_at(q.at,1.86)
	if not _soil(foot,body).is_finite() or not body.clear_line(body.global_position+UP*0.12,foot+UP*0.12):
		note("evaded")
		return
	var d := (body.face+UP*0.42).normalized()
	if warded(f,body.face,q.at,"earth"):
		return
	var force := minf(stone_mass()*float(cfg.dig_mps),budget*float(cfg.cut_k)*Tuning.f("combo.payload_share"))
	var h := blow(f,p,q.at,d,force,"earth","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bite_pit)*sqrt(clampf(spec.power,0.47,1.33)))
	pay_off(f,d,float(cfg.kick_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Art.mark(false),"earth")
	note("bite",p)
	note("cuts",int(told.get("cuts",0))+1)


func _burrow(body: Runner,dt: float) -> void:
	var here := body.global_position
	if not _soil(here,body).is_finite():
		body.retire("stranded")
		return
	if body.mode=="surface":
		if age>=body.timer:
			if body.count>=int(cfg.passes_n) or spec.form=="imbue":
				body.retire("spent")
			else:
				body.emerge(false)
				body.mode = "burrow"
				body.ready_at = age+float(cfg.rest_s)
		return
	if body.mode=="tell":
		if age>=body.timer:
			_open(body)
		return
	var q := body.target(float(cfg.seek_m),true)
	var mark := centre
	if not q.is_empty():
		mark = q.at
	elif spec.form in ["burst","nova"]:
		mark = feet_point()+flat_aim().rotated(UP,age*3.7)*1.63
	elif not ridge.is_empty():
		mark = ridge[0 if sin(age*3.18)>0.0 else -1]
	var delta := (mark-here).slide(UP)
	if not q.is_empty() and delta.length()<=float(cfg.tell_m):
		body.mode = "tell"
		body.timer = age+float(cfg.tell_s)
		note("ridge",here)
		return
	if delta.length()<0.05:
		return
	body.face = delta.normalized()
	var next := _soil(here+delta.limit_length(dt*float(cfg.dig_mps)),body)
	if not next.is_finite() or absf(next.y-here.y)>0.14 or not body.clear_line(here+UP*0.12,next+UP*0.12):
		return
	body.global_position = next
	body.trace(0.128)


func repel(body: Runner) -> void:
	body.retire("scared")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="psychic":
		for pet: Runner in pets.duplicate():
			if pet.global_position.distance_to(at)<=r and pet.clear_line(pet.global_position+UP*0.14,at):
				repel(pet)


func work(dt: float) -> void:
	if not retired and (not is_instance_valid(source) or not source.alive or not home.live()):
		retire()
	super(dt)
	if retired:
		return
	cover.step()
	for body: Runner in pets.duplicate():
		if age>=body.until:
			body.retire("expired")
		elif age>=body.ready_at:
			_burrow(body,dt)


func busy() -> bool:
	return super() or not pets.is_empty() or glacier_cover()


func retire() -> void:
	if retired:
		return
	super()
	held = -1.0
	coat = 0.0
	trap.clear()
	for body: Runner in pets.duplicate():
		if is_instance_valid(body):
			body.retire()
	if cover!=null:
		cover.close()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	super(out)
	cover.paint(out)
	var t := 0.0 if quiet else age
	for body: Runner in pets:
		var at := body.global_position
		var d := body.face
		var side := d.cross(UP)
		for i: int in body.wake.size():
			var a: Vector3 = body.wake[i]
			var size := 0.084+0.172*(i+1)/float(body.wake.size())
			for sign_: float in [-1.0,1.0]:
				out.append(VoxelShape.cube(a+side*size*0.52*sign_,size,Art.STRATA[(i+1)%3],0.12))
		if not body.exposed:
			for i in 5:
				var v := d.rotated(UP,TAU*i/5.0)
				var h := 0.115 if body.mode!="tell" else 0.216+0.075*sin(23.0*t)
				Ink.line(out,at+v*0.33,at+UP*h,0.083,HONEY if body.mode=="tell" else RUSSET,0.54)
			continue
		var chin := at+UP*0.247
		for j in 5:
			var p := chin+d*(0.239-j*0.123)
			out.append(VoxelShape.cube(p,0.319,RUSSET,0.13))
			out.append(VoxelShape.cube(p+UP*(0.13+sin(j*0.79)*0.071),0.206,Art.STRATA[j%3],0.21))
		for s: float in [-1.0,1.0]:
			out.append(VoxelShape.cube(chin+d*0.35+side*s*0.116+UP*0.083,0.067,HONEY,1.16))
			for j in 3:
				var claw := chin+side*s*(0.19+0.05*j)+d*(0.11-0.073*j)
				Ink.line(out,claw,claw+d*0.221+UP*0.118,0.063,Ink.WHITE)
