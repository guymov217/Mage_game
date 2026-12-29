extends "res://scripts/duel/pairs/pale_guard.gd"
## Both tricks cost a real cast, have a single striking body and use
## exactly one visible target lease. The painted figures never call rake.
const Echo := preload("res://scripts/duel/pairs/shadow_twin.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const HUSH := Color("c5a1fb")
var real_vox: VoxelShape
var showing := true


func start() -> void:
	if DisplayServer.get_name()!="headless":
		real_vox = VoxelShape.new()
		real_vox.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		real_vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(real_vox)
	super()
	tint = HUSH


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,Fingers.BONE],"sparks":[HUSH,CHALK],"light":HUSH,"n":8}


func _offer() -> void:
	if not showing or not is_instance_valid(source) or not source.alive or Reveal.marked(source):
		return
	if source.has_meta(Echo.KEY) and is_instance_valid(source.get_meta(Echo.KEY)):
		return
	source.set_meta(Echo.KEY,self)


func _withdraw() -> void:
	if is_instance_valid(source) and source.has_meta(Echo.KEY) and source.get_meta(Echo.KEY)==self:
		source.remove_meta(Echo.KEY)


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	if f!=source or retired or not showing or not is_instance_valid(source) or not source.alive or Reveal.marked(source):
		return Vector3.INF
	return _false_target(origin)


func _false_target(_origin: Vector3) -> Vector3:
	return Vector3.INF


func _leave() -> void:
	_withdraw()
	super()


func rouse(at: Vector3,foe_: Fighter = null) -> Guard:
	if spent>=1 or spec.form=="imbue":
		return null
	var body := super(at,foe_)
	if body==null:
		return null
	body.lead = {"deadline":INF,"victim":0}
	_arrange(body)
	return body


func _arrange(_body: Guard) -> void: pass
func _tease(_at: Vector3) -> void: pass
func _before_step(_body: Guard,_dt: float) -> bool: return false
func _masked(_body: Guard) -> bool: return false


func _answer_bone(f: Fighter,_p: VoxelPart,at: Vector3) -> void:
	if spec.form=="imbue":
		return
	var where := feet_point() if spec.form=="nova" else at
	if spent==0:
		rouse(where,f)
	_tease(where)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	# If the paid spear genuinely fell as a cold bone, it can be spent
	# by the same rules as any loose bone. No resurrecting a lost shard.
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	if p.ward_hit or hit.get("ward",false) or not _original_body(p):
		p.state = SolidPieces.GONE
		note("ward")
		return
	if p.cls!="bone" or p.state not in [SolidPieces.LOOSE,SolidPieces.REST]:
		p.state = SolidPieces.GONE
	else:
		p.on_contact = Callable()
		p.set_meta(&"pageant_piece",get_instance_id())
	if is_instance_valid(hit.get("fighter")):
		_impact(hit.fighter,hit.part,hit.at,hit.dir,0.59 if spec.form=="burst" else 1.0,false)
	else:
		on_surface(hit,1.0)
		flare(hit.at,1.0)


func on_surface(hit: Dictionary,_k: float) -> void:
	var a: Vector3 = hit.at+hit.normal*0.08
	if spent==0:
		rouse(a)
	_tease(a)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["wall","rune","nova","raise"] and not told.has("ward"):
		rouse(q.at)
		_tease(q.at)


func _beat_guard(body: Guard,dt: float) -> void:
	if body.used_hand:
		var p := body.grip_part
		if body.chain==null:
			return
		if not is_instance_valid(body.chain) or body.chain.done or not is_instance_valid(p) or p.missing or p.severed or not body.clear_to(p.global_position) or body.gap(p.global_position)>float(cfg.tear_m):
			cut_loose(body)
			body.curl = 0.0
		return
	if _before_step(body,dt):
		return
	var f := choose(body)
	if f==null:
		return
	var point := collar(body,f)
	if not point.is_finite():
		body.quarry = null
		return
	if not body.pursue(point,dt,float(cfg.step_mps),float(cfg.claw_m)):
		body.lead.victim = 0
		body.breath = 0.0
		return
	if body.lead.victim!=f.get_instance_id():
		body.lead.victim = f.get_instance_id()
		body.lead.deadline = age+float(cfg.wind_s)
		note("reaching",body.lead.victim)
		return
	body.breath = clampf(1.0-(float(body.lead.deadline)-age)/float(cfg.wind_s),0.0,1.0)
	if age<float(body.lead.deadline):
		return
	body.used_hand = true
	body.breath = 0.0
	if not rake(body,f,point):
		return
	cue("bone_click",point)
	if spec.subject=="illusion" or not mobile(f) or used.has(f.get_instance_id()) or Tuning.i("combo.zone_control_hits")<1:
		return
	var span := float(cfg.clasp_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.055:
		return
	body.chain = hold(f,point,span,{"colors":[Fingers.IVORY,HUSH,ENAMEL],"slow":0.26,"width_m":0.049,"limbs":[body.grip_part]})
	if is_instance_valid(body.chain):
		used[f.get_instance_id()] = true
		body.curl = 1.0
		note("grappled",f.get_instance_id())


func _real_bones() -> void:
	if real_vox==null:
		return
	var out := []
	for body: Guard in guards:
		if is_instance_valid(body) and not body.dead and not _masked(body):
			body.pose(out,0.0 if quiet else age,0)
	real_vox.set_cubes(Eye.clear_eye(out,get_viewport().get_camera_3d()))


func _pile(out: Array,a: Vector3,k: float,way: Vector3,up: float) -> void:
	var side := way.cross(UP)
	for s: float in [-1.0,1.0]:
		var direction := side*s
		var wrist := a+k*(direction*0.27+UP*(0.13+up))
		Anatomy.bone(out,a-way*0.196+UP*0.06,wrist,0.079*k)
		Fingers.hand(out,wrist,UP,-direction,k*0.64,0.29,s)
		_strand(out,wrist,a+k*(way*0.207+UP*0.053),k*0.043)
	Jaw.draw(out,a+UP*(0.16+up)*k,way,k*0.68,0.61,0.27,HUSH)
