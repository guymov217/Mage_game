extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The empty view has one private pure response. Not an extra learned
## recipe. No second cost, strength multiplier, or modification to pen input.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
var held_eyes := {}
var pending := {}


func start() -> void:
	if get_meta(&"rolled_receipt","") not in ["psychic+chaos","chaos+psychic"]:
		retire()
		return
	court.hits.landed.connect(_paid)
	super()


func _strike_eye(f: Fighter) -> bool:
	return Garden.opponent(self,f) and not f.has_meta(&"ord_clear_mind") and super(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,J,school,kind,heat)
	if h!=null and (f is Creature or p==f.head):
		pending[h] = {"p":p,"f":f,"before":before,"end":age+0.25}
	return h


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not pending.has(h):
		return
	var q: Dictionary = pending[h]
	pending.erase(h)
	if h.get_meta(&"mind_cast",-1)!=cast_id or f!=q.f or p!=q.p or res.is_empty() or res.get("stone",false) or res.get("clot",false) or res.get("blocked",false) or res.get("cocoon",false):
		return
	if not res.get("stopped",false):
		_after_brow(h,q)


func _after_brow(h: HitEvent,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if retired or _broken or age>=float(q.end) or not Garden.opponent(self,f) or h.caster_id!=source.slot or h.get_meta(&"mind_cast",-1)!=cast_id:
		return
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.stone or p.freeze:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0 or f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	_reverse(f)


func _reverse(f: Fighter) -> void:
	if retired or _broken or not Garden.opponent(self,f) or f.has_meta(&"ord_clear_mind") or Tuning.i("combo.zone_control_hits")<1:
		return
	if Mind.invert(self,f,minf(float(cfg.hold_s),Mind.span(self)*1.38)):
		var turn := Mind.current(f)
		turn.pair = get_meta(&"rolled_receipt")
		held_eyes[f.get_instance_id()] = f
		note("reversed",f)


func _undo(id: int) -> void:
	if is_instance_valid(held_eyes[id]):
		Mind.clear_cast(self,held_eyes[id])
	held_eyes.erase(id)


func work(dt: float) -> void:
	super(dt)
	for h: HitEvent in pending.keys():
		var receipt: Dictionary = pending[h]
		if age>=float(receipt.end) or not is_instance_valid(receipt.f):
			pending.erase(h)
		elif receipt.f is Creature and trial_id>0 and receipt.f.last_spell_id==trial_id and receipt.f.visual.cell_count()<int(receipt.before):
			pending.erase(h)
			_after_brow(h,receipt)
	for id: int in held_eyes.keys():
		var f: Fighter = held_eyes[id]
		if _broken or not Garden.still_opposed(source,f) or f.has_meta(&"ord_clear_mind") or not Mind.owns(self,f):
			_undo(id)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	for h: HitEvent in pending.keys():
		var target: Fighter = pending[h].f
		if target==skin or not is_instance_valid(target):
			pending.erase(h)
			continue
		var eye := Sight.point(target)
		if not eye.is_finite():
			continue
		var point := Geometry3D.get_closest_point_to_segment(eye,a,b) if not a.is_equal_approx(b) else a
		if eye.distance_to(point)<width+0.33 and sees(eye,point):
			pending.erase(h)
	for id: int in held_eyes.keys():
		var f: Fighter = held_eyes[id]
		if not is_instance_valid(f) or f==skin:
			_undo(id)
			continue
		var eye := Sight.point(f)
		if not eye.is_finite():
			continue
		var p := Geometry3D.get_closest_point_to_segment(eye,a,b) if not a.is_equal_approx(b) else a
		if eye.distance_to(p)<width+0.33 and sees(eye,p):
			_undo(id)


func busy() -> bool:
	return super() or not pending.is_empty() or Mind.busy(self)


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_paid):
		court.hits.landed.disconnect(_paid)
	for id: int in held_eyes.keys():
		_undo(id)
	pending.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	for f: Variant in held_eyes.values():
		if not is_instance_valid(f):
			continue
		var centre := Sight.point(f)+UP*0.41
		if not centre.is_finite():
			continue
		for sign_: float in [1.0,-1.0]:
			var dir := flat_aim().cross(UP)*sign_
			var tip := centre+dir*0.34+UP*sign_*0.084
			Etch.line(out,tip,tip-dir*0.71,0.062,Lens.ROSE,0.72)
			for y: float in [0.087,-0.087]:
				Etch.line(out,tip,tip-dir*0.126+UP*y,0.056,Lens.PEARL,0.8)
