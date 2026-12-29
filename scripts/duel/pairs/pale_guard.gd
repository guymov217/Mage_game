extends "res://scripts/duel/pairs/marrow_cast.gd"
## The moving front owns the paid impact. A grip or a skeleton must earn
## its own receipt on that same body before it can follow the impact.
const CHALK := Color("fcfcff")
const GLASS := Color("addafd")
const ENAMEL := Color("516f9b")
const Jaw := preload("res://scripts/duel/pairs/risen_skull.gd")


func start() -> void:
	tint = CHALK
	super()


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,ENAMEL],"sparks":[CHALK,SOUL],"light":GLASS,"n":11}


func rider(f: Fighter,p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	if _live_foe(f):
		note("bone_receipt",f.get_instance_id())
		_answer_bone(f,p,face)


func _watch_section(h: HitEvent,f: Fighter,p: VoxelPart,cells: int,data: Dictionary) -> void:
	super(h,f,p,cells,data)
	data.until = minf(float(data.until),age+float(cfg.receipt_s))


func _measure_reply(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not f is Creature and float(res.get("dmg",0.0))<=0.0:
		_measure_hits.waiting.erase(h)
		return
	super(h,f,p,res)


func _after_guard(dt: float) -> void:
	_maintain(dt)


func _answer_bone(_f: Fighter,_p: VoxelPart,_at: Vector3) -> void: pass
func _maintain(_dt: float) -> void: pass


func _strand(out: Array,a: Vector3,b: Vector3,width: float,light := 0.69) -> void:
	if width<0.004:
		return
	var n := clampi(ceili(a.distance_to(b)/width),1,24)
	for i: int in n+1:
		var tip := i==0 or i==n
		out.append(VoxelShape.cube(a.lerp(b,float(i)/n),width*(1.31 if tip else 1.0),ENAMEL if tip else CHALK,0.07 if tip else light))


func _cancel_receipts(at: Vector3,r: float) -> void:
	for h: HitEvent in _measure_hits.waiting.keys():
		var q: Dictionary = _measure_hits.waiting[h]
		if not is_instance_valid(q.p) or q.at.distance_to(at)<=r:
			_measure_hits.waiting.erase(h)
