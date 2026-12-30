extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The first loose prop this particular victim actually sees gets the order.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Walker := preload("res://scripts/duel/pairs/glancing_prop.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var pile := false
var boards := {}
var walkers := []
var looking := {}
var pending := {}


func start() -> void:
	court.hits.landed.connect(_paid)
	court.hits.landed.connect(_board_result)
	super()


func core() -> Color:
	return Color("ffad5e")


func _strike_eye(f: Fighter) -> bool:
	return Garden.opponent(self,f) and not f.has_meta(&"ord_clear_mind") and super(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,J,school,kind,heat)
	if h!=null and school=="psychic" and (f is Creature or p==f.head):
		pending[h] = {"p":p,"f":f,"before":before,"end":age+float(cfg.wait_s)}
	return h


func gazed(f: Fighter,_p: VoxelPart,_at: Vector3,first: bool) -> void:
	var id := f.get_instance_id()
	if not first:
		if looking.has(id):
			looking[id].end = age+Tuning.f("combo.evil_eye.s")
		return
	# Scoring waits until the exact psychic hit is accepted.


func pay_off(f: Fighter,way: Vector3,dv: float,look: Dictionary,school: String) -> Payoff:
	if school!="psychic":
		return super(f,way,dv,look,school)
	for h: HitEvent in pending:
		var q: Dictionary = pending[h]
		if q.f==f and not q.has("recoil"):
			q.recoil = {"way":way,"dv":dv,"look":look}
			break
	return null


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not pending.has(h):
		return
	var q: Dictionary = pending[h]
	pending.erase(h)
	if h.get_meta(&"mind_cast",-1)!=cast_id or f!=q.f or p!=q.p or res.is_empty() or res.get("stone",false) or res.get("clot",false) or res.get("blocked",false) or res.get("cocoon",false):
		return
	if not res.get("stopped",false):
		_watch_for_prop(h,q)


func _watch_for_prop(h: HitEvent,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if retired or _broken or age>=float(q.end) or not Garden.opponent(self,f) or h.caster_id!=source.slot or h.get_meta(&"mind_cast",-1)!=cast_id or f.has_meta(&"ord_clear_mind"):
		return
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.stone or p.freeze:
		return
	if not q.has("recoil"):
		return
	var kick: Dictionary = q.recoil
	pay_off_at(f,kick.way,kick.dv,kick.look,"psychic",p,h.point)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0 or f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	looking[f.get_instance_id()] = {"f":f,"end":age+Tuning.f("combo.evil_eye.s"),"next":age,"part":p}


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
			_watch_for_prop(h,receipt)
	for id: int in looking.keys():
		var q: Dictionary = looking[id]
		if _broken or age>=float(q.end) or not Garden.opponent(self,q.f) or q.f.has_meta(&"ord_clear_mind") or not is_instance_valid(q.part) or q.part.fighter!=q.f or q.part.severed or q.part.missing or q.part.stone or q.part.freeze:
			looking.erase(id)
			continue
		if age<float(q.next):
			continue
		q.next = age+float(cfg.read_s)
		var stool := Walker.new()
		if not stool.bind(self,q.f,false):
			stool.free()
			continue
		looking.erase(id)
		walkers.append(stool)
		note("caught_eye",id)
		splash(stool.global_position,UP,7,1.12,0.051,[Lens.ROSE,core()],0.67)
	_review_boards()
	_advance_stools(dt)


# The timber hit may be cancelled after its hull is stopped. Preserve
# the current pilot across a theft, and wait for the matching event.
const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")
var board_wait := {}
var slipper_fx := []


# Room arrivals recheck the real opponent when the queue drains.
# A stolen chair still has to pass the pilot and origin receipt below.
func eligible(f: Fighter) -> bool:
	return Garden.opponent(self,f)


func _board_result(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not board_wait.has(h):
		return
	var row: Dictionary = board_wait[h]
	if row.story:
		return
	board_wait.erase(h)
	if row.f!=f or row.p!=p or res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("stopped",false) or res.get("cocoon",false) or res.get("stone",false) or res.get("deflected",false):
		return
	if f is Creature and (f as Creature).visual.cell_count()>=int(row.cells):
		return
	_board_paid(row)


func _review_boards() -> void:
	for h: HitEvent in board_wait.keys():
		var row: Dictionary = board_wait[h]
		if age>=float(row.until) or not is_instance_valid(row.f) or not is_instance_valid(row.p):
			board_wait.erase(h)
		elif row.story:
			var receipt: Dictionary = h.get_meta(&"forge_arrival",{})
			var status := int(receipt.get("status",0))
			if status==0:
				continue
			board_wait.erase(h)
			if status==1 and receipt.get("target")==row.f.get_instance_id() and receipt.get("trial")==trial_id and row.f.visual.cell_count()<int(row.cells):
				_board_paid(row)
	while not slipper_fx.is_empty() and age-float(slipper_fx[0].born)>0.39:
		slipper_fx.pop_front()


func _board_paid(row: Dictionary) -> void:
	if retired or age>=float(row.until) or not is_instance_valid(row.pilot) or not is_instance_valid(row.f) or not is_instance_valid(row.p):
		return
	var f: Fighter = row.f
	var p: VoxelPart = row.p
	var h: HitEvent = row.h
	var id := f.get_instance_id()
	if boards.has(id) or not row.pilot.alive or not f.alive or p.fighter!=f or p.severed or p.missing or p.stone or not Garden.still_opposed(row.pilot,f):
		return
	if h.caster_id!=row.pilot.slot or h.get_meta(&"origin_piece",0)!=row.piece or h.part!=String(p.part_name) or h.momentum()<=0.0:
		return
	boards[id] = true
	var axis: Vector3 = row.axis
	var across := axis.cross(UP)
	var side := signf((f.torso.global_position-h.point).dot(across))
	if is_zero_approx(side):
		side = 1.0
	# A frontal stool scoops up. The sneaking stool kicks across the
	# contacted side. Both rotate the original shove, never add a stun.
	var shove := (axis+across*side*0.94).normalized() if row.stalk else (axis+UP*0.74).normalized()
	var speed := minf(float(cfg.push_mps)*float(row.factor),float(home.room.limits().dv_mps))
	if row.stalk:
		pay_off_at(f,shove,speed,{"kind":"plaster","colors":[Color("ec9b59"),Color("ff8bc7")],"size":0.051,"fill":0.37,"climb_s":0.13,"burn_s":0.13,"linger_s":0.3,"top":0.84},"animation",p,h.point)
	else:
		var mass := Knockback.body_mass(f)
		if f is Creature:
			mass = minf(mass,Knockback.body_mass(row.pilot))*maxf(0.2,float(home.room.yields(f)))
		Knockback.push_only(f,speed*mass,shove,h.point,"animation",false,p)
	note("board",row.piece)
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	var cue_at := h.point
	note("chair_landed",{"piece":row.piece,"pilot":row.pilot.slot,"limb":h.part,"at":cue_at,"axis":axis,"shove":shove,"stalk":row.stalk})
	cue("rock_knock",cue_at)
	if not (is_instance_valid(court.hud) and court.hud.reduce_motion):
		slipper_fx.append({"at":cue_at,"axis":axis,"born":age,"shove":shove,"stalk":row.stalk})


func _paint_slippers(out: Array) -> void:
	if is_instance_valid(court.hud) and court.hud.reduce_motion:
		return
	for row: Dictionary in slipper_fx:
		var dt := age-float(row.born)
		var axis: Vector3 = row.axis
		var across := axis.cross(UP)
		for sign_: float in [-1.0,1.0]:
			var at: Vector3 = row.at-axis*dt*0.96+across*sign_*(0.07+dt*1.28)
			at += UP*dt*(3.65-8.9*dt)
			var toe := at+axis.rotated(across,dt*14.0*sign_)*0.23
			Ink.line(out,at,toe,0.11,Color("ae5830"),0.31)
			out.append(VoxelShape.cube(toe,0.14,Color("ffe999"),0.69))


func smash(body: Walker,f: Fighter,p: VoxelPart,at: Vector3) -> bool:
	if retired or not is_instance_valid(body.pilot) or not body._enemy(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var ratio := Tuning.f("combo.payload_share") if not body.stalking else 1.0
	var j := budget*float(cfg.fight_k)*ratio*body.weight
	var cells: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := blow(f,p,at,body.axis,j,"animation")
	if h==null:
		return false
	var momentum := h.momentum()
	h.caster_id = body.pilot.slot
	h.mass_kg = maxf(0.09,body.kg)
	h.velocity = body.axis*momentum/h.mass_kg
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"origin_piece",body.origin_id)
	eats(h,float(cfg.pit_m)*sqrt(ratio*body.weight))
	var row := Arrival.ticket(self,h,f,p)
	row.merge({"pilot":body.pilot,"piece":body.origin_id,"axis":body.axis,"stalk":body.stalking,
		"factor":ratio*body.weight,"cells":cells})
	board_wait[h] = row
	return true


func _advance_stools(dt: float) -> void:
	for tool: Variant in walkers.duplicate():
		if not is_instance_valid(tool) or tool.dead:
			walkers.erase(tool)
		else:
			tool.step(dt)


func _drop_stools() -> void:
	for tool: Variant in walkers:
		if is_instance_valid(tool):
			tool.retire()
	walkers.clear()


func busy() -> bool:
	return not board_wait.is_empty() or not slipper_fx.is_empty() or super() or not pending.is_empty() or not looking.is_empty() or not walkers.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_board_result):
		court.hits.landed.disconnect(_board_result)
	board_wait.clear()
	slipper_fx.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_paid):
		court.hits.landed.disconnect(_paid)
	pending.clear()
	looking.clear()
	_drop_stools()
	super()


func paint(out: Array) -> void:
	_paint_slippers(out)
	super(out)
	for q: Dictionary in looking.values():
		if not is_instance_valid(q.f):
			continue
		var at := Sight.point(q.f)
		if not at.is_finite():
			continue
		var d := Garden.direction(self,q.f)
		var side := d.cross(UP).normalized()
		for s: float in [1.0,-1.0]:
			var p := at+UP*0.25+side*s*0.21
			Ink.line(out,p,p+side*s*0.132+d*0.21,0.071,core(),0.84)
			Ink.line(out,p,p+UP*0.16,0.061,Lens.ROSE,0.67)
	for tool: Variant in walkers:
		if is_instance_valid(tool):
			tool.paint(out,age)
