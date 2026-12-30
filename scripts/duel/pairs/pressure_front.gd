extends "res://scripts/duel/pairs/fire_front.gd"
## A cold voice keeps the moving three-band front, the half-power
## corner and fragile-material path. Only a real wound can add weight.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var pending := {}


func start() -> void:
	hot_voice = false
	court.hits.landed.connect(_land)
	super()


func water(_at: Vector3,_r: float) -> void: pass
func arcane(_at: Vector3,_r: float) -> void: pass
func _control(_f: Fighter,_k: float) -> void: pass
func initial(_q: Dictionary) -> void: pass
func heard(_q: Dictionary) -> void: pass


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and school=="sound":
		var q := {"f":f,"p":p,"at":at,"dir":d,"before":before,"until":age+0.21}
		initial(q)
		pending[h.get_instance_id()] = q
	return h


func _receivable(q: Dictionary) -> bool:
	return not retired and not muted and eligible(q.f) and is_instance_valid(q.p) and q.p.fighter==q.f and not q.p.missing and not q.p.severed and not q.p.stone and not q.p.freeze


func _land(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := h.get_instance_id()
	if not pending.has(id):
		return
	var q: Dictionary = pending[id]
	pending.erase(id)
	if age>=float(q.until) or not _receivable(q) or h.caster_id!=source.slot or q.f!=f or q.p!=p or res.is_empty() or res.get("blocked",false) or res.get("stopped",false) or res.get("clot",false) or res.get("cocoon",false):
		return
	if res.get("stone",false) or (f is Creature and (f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id))):
		return
	heard(q)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		if age>=q.until or not _receivable(q):
			pending.erase(id)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<q.before:
			pending.erase(id)
			heard(q)


func active() -> bool:
	return super() or not pending.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_land):
		court.hits.landed.disconnect(_land)
	pending.clear()
	super()
