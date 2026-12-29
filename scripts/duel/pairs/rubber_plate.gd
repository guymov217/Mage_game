extends RefCounted
## An elastic cuff belongs to one real part. A metal or cloth shell
## becomes the cuff, with a bead-sized patch of fresh rubber on bare
## skin or hide. A newer injury cannot transfer it to another part.
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const KEY := &"ord_rubber_carom"


static func put(c: Node,p: VoxelPart,seconds: float,at := Vector3.INF) -> Dictionary:
	if seconds<=0.0 or not is_instance_valid(p) or p.missing or p.severed or p.has_meta(KEY):
		return {}
	var f := p.fighter as Fighter
	if not is_instance_valid(f) or not f.alive:
		return {}
	var cell := Plate.pick(f,p,at if at.is_finite() else p.global_position,p.half_ext.length()+0.052,false)
	if not cell.is_empty() and not Plate.take(c,cell,true):
		return {}
	var q := {"p":p,"f":f,"end":c.age+seconds,"started":c.age,"owner":c.get_instance_id(),
		"finished":false,"cell":cell,"turned":false,"c":weakref(c),"hook":_soften}
	p.set_meta(KEY,q)
	c.note("rubber_on",p)
	return q


static func lift(c: Node,q: Dictionary) -> void:
	if q.is_empty() or int(q.owner)!=c.get_instance_id():
		return
	q.finished = true
	if is_instance_valid(q.p) and q.p.has_meta(KEY) and is_same(q.p.get_meta(KEY),q):
		q.p.remove_meta(KEY)
	Plate.release(c,q.cell)


static func live(c: Node,q: Dictionary) -> bool:
	if q.is_empty() or q.finished or c.retired or c.age>=float(q.end) or not is_instance_valid(q.p) or not is_instance_valid(q.f):
		return false
	return q.f.alive and q.p.fighter==q.f and not q.p.severed and not q.p.missing and (q.cell.is_empty() or Plate.live(c,q.cell))


## Damage is the local scaled hit dictionary. Do not mutate the area
## event shared by other bodies. Only the first compression kicks back.
static func _soften(q: Dictionary,ev: HitEvent,h: Dictionary) -> void:
	var c := (q.c as WeakRef).get_ref() as Node
	if not is_instance_valid(c) or not live(c,q) or float(h.impulse)<=0.0:
		return
	if ev.get_meta(&"transmute_owner",0)==q.owner or ev.get_meta(&"living_scale",0)==q.owner:
		return
	if ev.kind in ["cut","stab"]:
		if float(h.impulse)>=Tuning.f("combo.rubber.puncture_J"):
			lift(c,q)
			c.note("punctured")
		else:
			h.impulse *= 0.77
			c.note("dragged_edge")
		return
	if ev.kind!="blunt":
		return
	var impulse := float(h.impulse)
	h.impulse *= Tuning.f("combo.rubber.blunt_mult")
	if q.turned or Knockback.guarded(q.f) or DuelDodge.passing(q.f):
		return
	q.turned = true
	var dir := ev.velocity.slide(Vector3.UP).normalized()
	if dir.is_zero_approx():
		dir = c.flat_aim()
	var cap := Knockback.body_mass(q.f)*minf(2.05,float(c.home.room.limits().dv_mps))
	Knockback.push_only(q.f,minf(cap,impulse*(Tuning.f("combo.rubber.bounce_mult")-1.0)),dir+Vector3.UP*0.23,h.point,"size")
	c.note("spring",q.p)
