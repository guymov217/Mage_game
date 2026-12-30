extends "res://scripts/duel/pairs/fire_front.gd"
## Rolled-only pure sound. The ordinary front supplies the impact.
## Use its single control slot for silence in place of the usual stagger.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var pending := {}
var cleared_creature: Fighter


func start() -> void:
	if get_meta(&"rolled_receipt","") not in ["sound+chaos","chaos+sound"]:
		retire()
		return
	hot_voice = false
	court.hits.landed.connect(_accepted)
	super()


func water(_at: Vector3,_r: float) -> void: pass
func _feed(_q: Dictionary,_old: float,_now: float) -> void: pass


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _control(f: Fighter,k: float) -> void:
	if f is Creature and f==cleared_creature:
		super(f,k)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,J,school,kind,heat)
	if h!=null and school=="sound":
		_brittle(at,Tuning.f("combo.shatter.radius_m"))
		pending[h] = {"f":f,"p":p,"before":before,"end":age+0.25}
	return h


func _accepted(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not pending.has(h):
		return
	var q: Dictionary = pending[h]
	pending.erase(h)
	if retired or muted or q.f!=f or q.p!=p or res.is_empty() or res.get("blocked",false) or res.get("stone",false) or res.get("clot",false):
		return
	if res.get("stopped",false) or res.get("cocoon",false):
		return
	_heard_hit(h,q)


func _heard_hit(h: HitEvent,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if retired or muted or age>=q.end or not is_instance_valid(f) or not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.stone or p.freeze or p.severed or p.missing or h.caster_id!=source.slot:
		return
	if f is Creature:
		if f.visual.cell_count()<int(q.before) and (trial_id<=0 or f.last_spell_id==trial_id):
			cleared_creature = f
			_control(f,1.0)
			cleared_creature = null
		return
	if Knockback.guarded(f) or f.state!="stand" or RuneTrap.has_status(f,"silenced") or Tuning.i("combo.zone_control_hits")<1:
		return
	var id := f.get_instance_id()
	var span := minf(Tuning.f("rune.control_max_s"),Tuning.f("sound.nova_silence_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.08 or controlled.has(id) or not RuneTrap.claim_control(f,span):
		return
	var stop := RuneTrap.clock()+span
	if not RuneTrap._status.has(id):
		RuneTrap._status[id] = {}
	RuneTrap._status[id]["silenced"] = stop
	controlled[id] = true
	voices[id] = stop
	note("silenced",id)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for h: HitEvent in pending.keys():
		var q: Dictionary = pending[h]
		if not is_instance_valid(q.f) or age>=float(q.end):
			pending.erase(h)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<q.before:
			pending.erase(h)
			_heard_hit(h,q)


func active() -> bool:
	return super() or not pending.is_empty() or not voices.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_accepted):
		court.hits.landed.disconnect(_accepted)
	pending.clear()
	super()
