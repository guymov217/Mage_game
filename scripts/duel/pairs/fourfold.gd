extends "res://scripts/duel/pairs/perfect_quartet.gd"
## Shared four-lane transport. The silent images are data and meshes.
## The physical carrier alone can spend the per-target impulse ledger.
var last_real := {}


func start() -> void:
	next_hum = INF
	super()


func _send(d: Vector3,k: float) -> void:
	var p := throw_body("illusion",budget*k,_contact.bind(k),_empty,ev.tip,d,float(cfg.bolt_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.g = 0.0
	p.drag = 0.0
	p.kind = "blunt"
	p.can_sever = false
	p.set_meta(&"violet_share",k)
	travelling(p)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or not _live(p) or p.fighter!=f or _touched.has(f.get_instance_id()):
		return false
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f,way,at,"illusion"):
		return false
	var j := maxf(Tuning.f("combo.min_body_impact"),budget*k*float(cfg.hit_k))
	var h := blow(f,p,at,way,j,"illusion","blunt")
	if h==null:
		return false
	var id := f.get_instance_id()
	_touched[id] = true
	last_real[id] = {"at":at,"dir":way,"k":k,"h":h}
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"force_order",get_instance_id())
	eats(h,float(cfg.gouge_m)*clampf(sqrt(spec.power*k),0.61,1.0))
	_queued_until = age+0.18
	var axis := way.slide(UP).normalized()
	var speed := float(cfg.push_mps)*clampf(sqrt(spec.power*k),0.68,1.0)/maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off(f,flat_aim() if axis.is_zero_approx() else axis,speed,Etch.pay(true),"illusion")
	_open(h.point,way)
	if f is Creature:
		deliver(f,p)
	note("pressure",id)
	note("hit",p.part_name)
	if spec.form=="imbue":
		note("returned",id)
	return true
