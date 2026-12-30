extends "res://scripts/duel/pairs/transmute_cast.gd"
## One physical bead owns the body contact. A creature needs a matching
## trial and actual cell loss before a wearable effect can attach.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var pending := {}


func start() -> void:
	court.hits.landed.connect(_caught)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _send(goal: Vector3,fraction: float) -> void:
	Bead.cast(self,goal,_arrive,fraction,bead_ink())


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null:
		pending[h.get_instance_id()] = {"f":f,"p":p,"at":at,"d":d,"before":before,"until":age+0.2}
	return h


func _caught(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := h.get_instance_id()
	if not pending.has(id):
		return
	var q: Dictionary = pending[id]
	pending.erase(id)
	if h.caster_id!=source.slot or q.f!=f or q.p!=p or res.is_empty() or res.get("blocked",false) or res.get("stopped",false) or res.get("clot",false) or res.get("cocoon",false):
		return
	if retired or age>=float(q.until) or not is_instance_valid(p) or p.stone or p.freeze or p.fighter!=f or p.severed or p.missing or res.get("stone",false):
		return
	if f is Creature and (f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	if not f is Creature:
		if not preload("res://scripts/duel/pairs/tincture_layer.gd").landed(p,res):
			return
		q.at = res.contact_point
	_bind(q)


func bead_ink() -> Color:
	return Etch.GOLD


func _bind(_q: Dictionary) -> void: pass
func attend(_dt: float) -> void: pass
func release_wear() -> void: pass
func lasting_wear() -> bool: return false
func reverse_wear(_at: Vector3,_r: float) -> void: pass


func travel(dt: float) -> void:
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		if not eligible(q.f) or age>=q.until:
			pending.erase(id)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<q.before:
			pending.erase(id)
			_bind(q)
	attend(dt)


func counter(at: Vector3,r: float) -> void:
	for id: int in pending.keys():
		if at.distance_to(pending[id].at)<=r+0.19:
			pending.erase(id)
	reverse_wear(at,r)


func extra() -> bool:
	return not pending.is_empty() or lasting_wear()


func clear_all() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_caught):
		court.hits.landed.disconnect(_caught)
	pending.clear()
	release_wear()
