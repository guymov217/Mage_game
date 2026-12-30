extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The load belongs to one real brow. It is released on a trip, lift,
## loss of eligibility or deadline. Drawing and raw camera angles stay intact.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const DARK := Color("311942")
const ROSE := Color("f184cf")
const TOKEN := &"ord_heavy_brow"
var heads := {}
var pending := {}
var quiet := false


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(_paid)
	super()


func core() -> Color:
	return DARK


func _strike_eye(f: Fighter) -> bool:
	return Garden.opponent(self,f) and not f.has_meta(&"ord_clear_mind") and super(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,J,school,kind,heat)
	if h!=null and (f is Creature or p==f.head):
		pending[h] = {"p":p,"f":f,"before":before,"end":age+float(cfg.wait_s)}
	return h


func gazed(f: Fighter,p: VoxelPart,_at: Vector3,first: bool) -> void:
	if not first:
		return
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	# A scheduled hit is not yet a damaged brow. Story and Duel
	# confirm their own physical contacts before assigning the load.


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not pending.has(h):
		return
	var q: Dictionary = pending[h]
	pending.erase(h)
	if f!=q.f or p!=q.p or res.is_empty() or res.get("stone",false) or res.get("clot",false) or res.get("blocked",false) or res.get("cocoon",false) or res.get("stopped",false):
		return
	_accept_brow(h,q)


func _accept_brow(h: HitEvent,q: Dictionary) -> void:
	if age>=float(q.end) or not is_instance_valid(source) or h.caster_id!=source.slot or h.get_meta(&"mind_cast",-1)!=cast_id or not is_instance_valid(q.f):
		return
	var f: Fighter = q.f
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0 or f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	_drag(f,q.p)


func _drag(f: Fighter,p: VoxelPart) -> void:
	if retired or not Garden.opponent(self,f) or f.has_meta(TOKEN) or f.has_meta(&"ord_clear_mind") or f.has_meta(&"ord_fixation") or Knockback.guarded(f) or f.in_air() or f.state!="stand":
		return
	if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f or p.freeze or p.stone or Tuning.i("combo.zone_control_hits")<1:
		return
	var span := minf(Tuning.f("combo.heavy_head.s"),Tuning.f("rune.control_max_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.15 or not RuneTrap.claim_control(f,span):
		return
	var kg := p.mass*(Tuning.f("combo.heavy_head.mult")-1.0)
	heads[f.get_instance_id()] = {"f":f,"p":p,"kg":kg,"cam":_camera(f),"born":age,"end":age+span,"running":false}
	f.set_meta(TOKEN,self)
	p.mass += kg
	p.apply_central_impulse(Vector3.DOWN*kg*0.84)
	note("bowed",p)
	cue("hand_close",p.global_position)
	splash(p.global_position,Vector3.DOWN,8,1.02,0.061,[DARK,ROSE],0.55)


func _camera(f: Fighter) -> MagisterCam:
	if is_instance_valid(duel) and f.slot>=0 and f.slot<duel.inputs.size():
		var ci: CasterInput = duel.inputs[f.slot]
		if is_instance_valid(ci) and is_instance_valid(ci.cam) and is_instance_valid(ci.wizard) and ci.wizard.f==f and ci.cam.wizard==ci.wizard:
			return ci.cam
	if is_instance_valid(court.caster) and is_instance_valid(court.caster.cam) and is_instance_valid(court.caster.wizard) and court.caster.wizard.f==f:
		return court.caster.cam
	return null


func low_gaze(cam: MagisterCam,f: Fighter,free_dir: Vector3) -> Vector3:
	if quiet or retired or not is_instance_valid(f) or not f.alive or f.has_meta(&"ord_clear_mind") or cam!=_camera(f):
		return free_dir
	var q: Dictionary = heads.get(f.get_instance_id(),{})
	if q.is_empty() or q.cam!=cam or not _live(q):
		return free_dir
	var side := free_dir.slide(UP)
	if side.length_squared()<0.0001:
		return free_dir
	var ease := clampf((float(q.end)-age)/float(cfg.ease_s),0.0,1.0)
	var debt := minf(float(cfg.pitch_deg),(age-float(q.born))*float(cfg.rate_deg))
	var angle := maxf(deg_to_rad(Tuning.f("camera.pitch_min_deg")),asin(clampf(free_dir.y,-1.0,1.0))-deg_to_rad(debt)*ease)
	return side.normalized()*cos(angle)+UP*sin(angle)


func running_brow(f: Fighter) -> void:
	var q: Dictionary = heads.get(f.get_instance_id(),{})
	if not q.is_empty():
		q.running = true


func _release(id: int) -> void:
	var q: Dictionary = heads[id]
	heads.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(TOKEN) and q.f.get_meta(TOKEN)==self:
		q.f.remove_meta(TOKEN)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.05,float(q.p.mass)-float(q.kg))
	note("lifted",id)


func _live(q: Dictionary) -> bool:
	if retired or not Garden.still_opposed(source,q.f) or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.stone or q.p.freeze or q.p.fighter!=q.f:
		return false
	return age<q.end and q.f.state=="stand" and q.f.has_meta(TOKEN) and q.f.get_meta(TOKEN)==self and not q.f.has_meta(&"ord_clear_mind") and not Knockback.guarded(q.f)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for h: HitEvent in pending.keys():
		var receipt: Dictionary = pending[h]
		if age>=float(receipt.end) or not is_instance_valid(receipt.f):
			pending.erase(h)
		elif receipt.f is Creature and trial_id>0 and receipt.f.last_spell_id==trial_id and receipt.f.visual.cell_count()<int(receipt.before):
			pending.erase(h)
			_accept_brow(h,receipt)
	for id: int in heads.keys():
		var q: Dictionary = heads[id]
		if not _live(q):
			_release(id)
			continue
		var f: Fighter = q.f
		var p: VoxelPart = q.p
		p.apply_central_force(Vector3.DOWN*float(q.kg)*2.21)
		var running := bool(q.running)
		q.running = false
		if f is Creature:
			running = f.torso.linear_velocity.slide(UP).length()>float(cfg.sprint_mps)
		if not running or f.in_air() or age-float(q.born)<0.061:
			continue
		var way := Garden.direction(self,f).slide(UP).normalized()
		var trip := minf(float(cfg.fall_s),float(q.end)-age)
		if trip<=0.12 or way.is_zero_approx():
			continue
		_release(id)
		if f is Creature:
			f.stagger = maxf(f.stagger,minf(0.22,trip))
		else:
			f.fall(trip)
		if f.state=="down" or f is Creature:
			p.apply_central_impulse((way-UP*0.37)*p.mass*0.69)
			note("tripped",id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school not in ["light","levitation"]:
		return
	for id: int in heads.keys():
		var q: Dictionary = heads[id]
		if not _live(q) or (q.p.global_position.distance_to(at)<=r+0.27 and sees(at,q.p.global_position)):
			_release(id)


func busy() -> bool:
	return super() or not heads.is_empty() or not pending.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_paid):
		court.hits.landed.disconnect(_paid)
	for id: int in heads.keys():
		_release(id)
	pending.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,8,Color("905fcd"),Color("fff2b5"))
	super(out)
	for q: Dictionary in heads.values():
		if not _live(q):
			continue
		var a: Vector3 = q.p.global_position+UP*0.28
		var t := 0.0 if quiet else age*4.19
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP,t+i*TAU/6.0)
			var top := a+d*0.26+UP*0.11
			var foot := a+d*0.17-UP*0.19
			Ink.line(out,top,foot,0.052,ROSE,0.57)
			Ink.line(out,foot,foot+UP*0.102-d*0.085,0.064,DARK,0.26)
			Ink.line(out,top,a,0.042,Lens.PEARL,0.72)
		out.append(VoxelShape.cube(a,0.184,DARK,0.24))
