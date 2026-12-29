extends "res://scripts/duel/pairs/waxing_flight.gd"
## AR. A real traveller, a single wound at contact and an optional
## lasting change. Friendly seeds resolve before the physical contact.
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Stencil := preload("res://scripts/duel/pairs/sprig_loom.gd")
var assisted := {}


func palette() -> Array:
	return Stencil.SEED


func release_look() -> Dictionary:
	var ink := palette()
	return {"chunks":ink,"sparks":[ink[1]],"light":ink[2],"n":9}


func _send(d: Vector3, k: float) -> void:
	if distance_body:
		super(d,k)
		return
	var p := throw_body("life",budget*k,_arrive,_picture.bind({"k":1.0}),ev.tip,d,float(cfg.speed_mps))
	if p != null:
		p.g = 0.0
		p.g_after = 0.0
		p.hits = p.bounces+1
		p.can_sever = false
		note("launched",p.id)


func _size(p: SolidPieces.Piece) -> void:
	if distance_body:
		super(p)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if distance_body:
		super(p,hit)
		return
	if retired or not _original_body(p) or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if p.caster!=source:
		return
	level = step_k()
	if is_instance_valid(hit.get("fighter")):
		_impact(hit.fighter,hit.part,hit.at,hit.dir,0.62 if spec.form=="burst" else 1.0,false)
	else:
		on_surface(hit,level)


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	var out := []
	Stencil.shoot(out,Vector3.ZERO,Vector3.RIGHT,UP,float(lens.k),palette(),0.0 if quiet else t)
	return out


func after(dt: float) -> void:
	if not retired and (spec.subject=="life" or spec.payload=="life"):
		for p: SolidPieces.Piece in thrown:
			if not p.in_flight() or p.caster!=source or not _original_body(p) or not sees(p.pos,p.pos+p.vel*dt*2.5):
				continue
			var contact := meet_friend(p)
			if not contact.is_empty():
				_arrive(p,contact)
	super(dt)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,_freeze: bool) -> bool:
	if retired or not is_instance_valid(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	var id := f.get_instance_id()
	if f==source or DuelDodge.passing(f) or struck.has(id) or assisted.has(id):
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	if Suture.friendly(self,f) and (spec.subject=="life" or spec.payload=="life"):
		assisted[id] = true
		aid(f,p,flat)
		return false
	if not eligible(f) or warded(f,d,at,spec.subject):
		return false
	var k := level if distance_body else step_k()
	var power := clampf(frac*load_k(k),0.12,1.0)
	var cells: int = (f as Creature).visual.cell_count() if _check_scales and trial_id <= 0 and f is Creature else 0
	var h := blow(f,p,at,d,budget*power*float(cfg.impact),spec.subject)
	if h == null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"living_scale",get_instance_id())
	eats(h,float(cfg.pit_m)*sqrt(power))
	var push := minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*sqrt(power))
	if _check_scales:
		_watch_section(h,f,p,cells,{"at":h.point,"flat":flat,"k":k,"push":push})
	else:
		_seed_contact(f,p,h.point,flat,k,push)
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var section := _accepted_section(q)
		if section != null and not q.f.untouchable and BodyStep.hostile(self,q.f):
			_seed_contact(q.f,section,q.at,q.flat,q.k,q.push)


func _seed_contact(f: Fighter,p: VoxelPart,at: Vector3,flat: Vector3,k: float,push: float) -> void:
	var id := f.get_instance_id()
	var ink := palette()
	var dust := {"kind":"plaster","colors":ink,"fill":0.11,"size":0.062,"emit":0.0,"top":0.9,
		"climb_s":0.18,"burn_s":0.13,"linger_s":0.39}
	pay_off_at(f,flat,push/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,spec.payload if distance_body else spec.subject,p,at)
	note("pressure",id)
	note("scale_hit",k)
	if spec.form=="imbue":
		note("returned",id)
	received(f,p,at,flat,k)


func aid(_f: Fighter,_p: VoxelPart,_flat: Vector3) -> void: pass


func glows() -> Array:
	return []


func paint(out: Array) -> void:
	Stencil.show(self,out)
	details(out)
