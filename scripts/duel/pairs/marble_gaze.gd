extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Looking at the caster feeds the collar, not the camera. Only the
## struck viewer pays weight, and one control receipt covers all layers.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Layer := preload("res://scripts/duel/pairs/tincture_layer.gd")
const Vein := preload("res://scripts/duel/pairs/wing_etch.gd")
const MARK := &"ord_marble_view"
const IVORY := Color("ede5d0")
const CRACK := Color("738bae")
var waiting := {}
var statues := {}
var mantle := {}


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	court.hits.landed.connect(_land)
	super()


func core() -> Color:
	return IVORY


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _strike_eye(f: Fighter) -> bool:
	return Garden.opponent(self,f) and super(f)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null:
		waiting[h.get_instance_id()] = {"f":f,"p":p,"before":before,"until":age+0.21}
	return h


func _land(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := h.get_instance_id()
	if not waiting.has(id):
		return
	var stamp: Dictionary = waiting[id]
	waiting.erase(id)
	if h.caster_id!=source.slot or f!=stamp.f or p!=stamp.p or res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("cocoon",false) or res.get("stopped",false):
		return
	if retired or age>=float(stamp.until) or not is_instance_valid(p) or p.stone or p.freeze or p.fighter!=f or p.severed or p.missing or res.get("stone",false):
		return
	if f is Creature and (f.visual.cell_count()>=int(stamp.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	if not f is Creature and not Layer.landed(p,res):
		return
	_begin(stamp)


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	if first:
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
	var q: Dictionary = statues.get(f.get_instance_id(),{})
	if not q.is_empty() and spec.form=="beam" and not first:
		q.beam = age+0.046


func imbue() -> void:
	super()
	if not source.has_meta(MARK):
		mantle = Layer.fit(self,source,source.torso,source.torso.global_position,float(cfg.gain),float(cfg.cap_kg))
		if not mantle.is_empty():
			source.set_meta(MARK,self)


func _free(f: Fighter) -> bool:
	if retired or not Garden.opponent(self,f) or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or is_instance_valid(f.holding) or f.state in ["down","rising"]:
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func _begin(stamp: Dictionary) -> void:
	var f: Fighter = stamp.f
	if not _free(f) or not is_instance_valid(stamp.p) or stamp.p.freeze or stamp.p.stone or stamp.p.fighter!=f or stamp.p.severed or stamp.p.missing or f.has_meta(MARK) or Tuning.i("combo.zone_control_hits")<1:
		return
	var span := float(cfg.span_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.12:
		return
	var order := [f.torso]
	if f is Creature:
		for p: VoxelPart in f.parts:
			if p!=f.torso:
				order.append(p)
	else:
		for name_: String in ["forearmR","forearmL","shinR","shinL"]:
			if f.by_name.has(name_):
				order.append(f.by_name[name_])
	var q := {"f":f,"id":f.get_instance_id(),"steps":order,"layers":[],"end":age+span,"progress":0.0,"beam":-1.0,"look":true}
	var first := _pick(q)
	if first.is_empty():
		return
	if not RuneTrap.claim_control(f,span):
		Layer.release(self,first)
		return
	f.set_meta(MARK,self)
	q.layers.append(first)
	statues[q.id] = q
	note("collar",f)
	cue("snow_glint",first.p.global_position)


func _pick(q: Dictionary) -> Dictionary:
	while not q.steps.is_empty():
		var p: VoxelPart = q.steps.pop_front()
		if is_instance_valid(p):
			var piece := Layer.fit(self,q.f,p,p.global_position,float(cfg.gain),float(cfg.cap_kg))
			if not piece.is_empty():
				return piece
	return {}


func _bare(q: Dictionary) -> void:
	for layer: Dictionary in q.layers:
		Layer.release(self,layer)
	q.layers.clear()
	if is_instance_valid(q.f) and q.f.has_meta(MARK) and q.f.get_meta(MARK)==self:
		q.f.remove_meta(MARK)
	statues.erase(q.id)


func _release_mantle() -> void:
	if not mantle.is_empty():
		Layer.release(self,mantle)
		mantle = {}
		if is_instance_valid(source) and source.has_meta(MARK) and source.get_meta(MARK)==self:
			source.remove_meta(MARK)


func shell(p: VoxelPart,kind: String,j: float) -> bool:
	if retired or not is_instance_valid(p) or not is_instance_valid(p.fighter):
		return false
	if p.fighter==source:
		if coat>0.0 and not mantle.is_empty() and p==mantle.p and Layer.live(self,mantle) and kind in ["point","edge"] and j<=float(cfg.glance_j):
			_release_mantle()
			note("guarded",p)
			return true
		return false
	if kind!="blunt" or j<float(cfg.crack_j) or not _free(p.fighter):
		return false
	var q: Dictionary = statues.get(p.fighter.get_instance_id(),{})
	if q.is_empty():
		return false
	for a: Dictionary in q.layers:
		if p==a.p and Layer.live(self,a):
			q.layers.erase(a)
			Layer.release(self,a)
			q.look = false
			if q.layers.is_empty():
				_bare(q)
			note("cracked",p)
			splash(p.global_position,UP,7,1.86,0.053,[IVORY,CRACK])
			return true
	return false


func _spread(q: Dictionary,dt: float) -> void:
	if not _free(q.f) or age>=q.end:
		_bare(q)
		return
	for a: Dictionary in q.layers.duplicate():
		if not Layer.live(self,a):
			q.layers.erase(a)
			Layer.release(self,a)
			continue
		var p: VoxelPart = a.p
		var drag := p.linear_velocity.slide(UP).limit_length(float(cfg.max_mps))*minf(0.1,dt*float(cfg.resist))
		p.apply_central_impulse(-drag*p.mass)
	if q.layers.is_empty():
		_bare(q)
		return
	if q.look and not facing(q.f):
		q.look = false
		note("averted",q.f)
	if not q.look or q.layers.size()>=Tuning.i("combo.marble.max_parts") or q.steps.is_empty():
		return
	q.progress += dt*(2.0 if age<q.beam else 1.0)
	if q.progress>=float(cfg.grow_s):
		q.progress = 0.0
		var a := _pick(q)
		if not a.is_empty():
			q.layers.append(a)
			note("layer",q.layers.size())
			cue("snow_glint",a.p.global_position)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not mantle.is_empty() and (coat<=0.0 or not Layer.live(self,mantle)):
		_release_mantle()
	for id: int in waiting.keys():
		var q: Dictionary = waiting[id]
		if age>=q.until or not _free(q.f):
			waiting.erase(id)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<q.before:
			waiting.erase(id)
			_begin(q)
	for id: int in statues.keys():
		_spread(statues[id],dt)


func unmake(at: Vector3,r: float) -> void:
	for id: int in statues.keys():
		var q: Dictionary = statues[id]
		for a: Dictionary in q.layers:
			if is_instance_valid(a.p) and at.distance_to(a.p.global_position)<=r+0.21 and sees(at,a.p.global_position):
				_bare(q)
				note("restored",id)
				break
	if not mantle.is_empty() and is_instance_valid(mantle.p) and at.distance_to(mantle.p.global_position)<=r+0.21 and sees(at,mantle.p.global_position):
		_release_mantle()


func busy() -> bool:
	return super() or not waiting.is_empty() or not statues.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_land):
		court.hits.landed.disconnect(_land)
	for id: int in statues.keys():
		_bare(statues[id])
	_release_mantle()
	waiting.clear()
	super()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func _rind(out: Array,q: Dictionary,progress: float) -> void:
	if not Layer.live(self,q):
		return
	var p: VoxelPart = q.p
	var h := p.half_ext
	for i in 8:
		var d := Vector3(cos(TAU*i/8.0),0.0,sin(TAU*i/8.0))
		var a := p.to_global((d*1.08+UP*0.79)*h)
		var b := p.to_global((d*1.09-UP*0.63)*h)
		Vein.line(out,a,b,maxf(0.044,h.x*0.37),CRACK if i==3 else IVORY,0.27)
		if float(i)<progress*8.0:
			out.append(VoxelShape.cube(b,0.05,Lens.ROSE,1.42))


func paint(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,10,Color("99a4db"),Color("fffedc"))
	if spec.form=="wall" and not pane.is_empty():
		_marble_arcade(out)
	else:
		super(out)
	for q: Dictionary in statues.values():
		for a: Dictionary in q.layers:
			_rind(out,a,float(q.progress)/float(cfg.grow_s) if q.look and a==q.layers.back() else 0.0)
	if not mantle.is_empty():
		_rind(out,mantle,0.0)


# Carved piers span exactly the live gaze plane. Its pupil
# stays readable through the stepped gaps between mineral facets.
func _marble_arcade(out: Array) -> void:
	var mid: Vector3 = pane.at
	var right: Vector3 = pane.side
	var span := float(pane.r)
	var depth := float(gaze.wall_h)
	var still: bool = is_instance_valid(court.hud) and court.hud.reduce_motion
	var shimmer := 0.0 if still else 0.074*sin(age*4.8)
	for i: int in range(-3,4):
		var axis := mid+right*(span*i/3.0)
		var top := axis+UP*(0.17+0.19*(3-absi(i)))
		var low := axis-UP*depth
		if i!=0:
			Vein.line(out,low+UP*0.09,top,0.151,IVORY,0.38)
			Vein.line(out,low-right*0.16+UP*0.11,low+right*0.16+UP*0.11,0.166,CRACK,0.34)
		for sign_: float in [-1.0,1.0]:
			var edge := top+right*sign_*span*0.15
			if absf(float(i)+sign_*0.45)<=3.0:
				Vein.line(out,top,edge-UP*0.11,0.124,IVORY,0.45)
			if i==0:
				var wing := mid+right*sign_*span*0.25
				Vein.line(out,mid+UP*0.33,wing,0.091,CRACK,0.77)
				Vein.line(out,wing,mid-UP*0.33,0.091,CRACK,0.77)
		out.append(VoxelShape.cube(top,0.18,CRACK,0.58))
	out.append(VoxelShape.cube(mid+right*shimmer,0.22,Lens.ROSE,1.03))
