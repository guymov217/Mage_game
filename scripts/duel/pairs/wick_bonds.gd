extends RefCounted
## One settled attack is the most a single victim can owe, even
## when a wicker assembly survives or green wood bounces.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const UP := Vector3.UP
const TINT := [Color("62401d"),Color("66a534"),Color("cbeb66")]
var live := []
var tried := {}
var waiting := {}


func attach(c: Node,f: Fighter) -> void:
	if not Garden.opponent(c,f) or tried.has(f.get_instance_id()) or Tuning.i("combo.zone_control_hits")<1:
		return
	tried[f.get_instance_id()] = true
	if f is Creature and (f.boss or f.reactor().guarded() or c.home.room.yields(f)<=0.0):
		return
	var p: VoxelPart = c.leg(f)
	if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return
	var a: Vector3 = c.ground(p.global_position)
	if not a.is_finite() or p.global_position.distance_to(a)>1.27 or not c.sees(a+UP*0.13,p.global_position):
		return
	var span := minf(Tuning.f("rune.control_max_s"),Tuning.f("life.grip_s")*Tuning.f("combo.payload_share"))*clampf(float(c.home.room.dazes(f)),0.0,1.0)
	if span<0.055:
		return
	var g: Node = c.hold(f,a,span,{"colors":TINT,"turns":2.72,"width_m":0.068})
	if g!=null:
		live.append(g)
		c.note("gripped",f)
		c.cue("root_creep",a)


func ticket(c: Node,h: HitEvent,f: Fighter,p: VoxelPart) -> void:
	if h==null or not Garden.opponent(c,f):
		return
	if f is Creature:
		attach(c,f)
		return
	h.set_meta(&"ord_wicker_entry",c.get_instance_id())
	waiting[h.get_instance_id()] = {"f":f,"p":p,"until":c.age+0.24}


func settle(c: Node,h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if c.retired or h.get_meta(&"ord_wicker_entry",0)!=c.get_instance_id():
		return
	var q: Dictionary = waiting.get(h.get_instance_id(),{})
	waiting.erase(h.get_instance_id())
	if q.is_empty() or q.f!=f or q.p!=p or c.age>=float(q.until) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	if not res.is_empty() and not res.get("blocked",false) and not res.get("clot",false) and not res.get("cocoon",false):
		attach(c,f)


func tick(c: Node,dt: float) -> void:
	for id: int in waiting.keys():
		if c.age>=float(waiting[id].until):
			waiting.erase(id)
	for g: Node in live.duplicate():
		if not is_instance_valid(g) or g.done:
			live.erase(g)
		elif not Garden.still_opposed(c.source,g.f):
			g.release("gone")
		elif g.f is Creature:
			g.f.stagger = maxf(g.f.stagger,dt*1.5)


func cut(c: Node,a: Vector3,b: Vector3,r: float) -> void:
	for g: Node in live:
		if not is_instance_valid(g) or g.done:
			continue
		var foot: Vector3 = g.anchor+UP*0.21
		var point := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(foot,a,b)
		if foot.distance_to(point)<=r+0.4 and c.sees(point,foot):
			g.release("cut")
			c.note("freed",foot)
			c.cue("root_snap",foot)


func clear() -> void:
	for g: Node in live:
		if is_instance_valid(g) and not g.done:
			g.release("spent")
	live.clear()
	waiting.clear()
