extends "res://scripts/duel/pairs/razor.gd"
## Paid double. All the little teeth orbit the first actual cut on
## each target, share that contact budget, and stop at medium depth.
const Wire := preload("res://scripts/duel/pairs/wing_etch.gd")
var orbits := {}


func _prepare(h: HitEvent) -> void:
	h.can_sever = false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"depth_k",minf(float(cfg.depth[1]),by_size("depth")))


func _slice(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,turn := 0.0) -> void:
	if retired or f==source or not is_instance_valid(f) or struck.has(f.get_instance_id()) or (not f is Creature and friend(f)):
		return
	var first := float(cfg.open_k)
	super(f,p,at,d,k*first,turn)
	if not struck.has(f.get_instance_id()) or not is_instance_valid(p):
		return
	var anchor := Lodged.new(f,p,at,-d)
	orbits[f.get_instance_id()] = {"on":anchor,"born":age,"next":age+float(cfg.pass_s),"hits":0,
		"J":budget*k*(1.0-first)/float(cfg.passes)}
	note("orbit",p)


func work(dt: float) -> void:
	super(dt)
	for id: int in orbits.keys():
		var q: Dictionary = orbits[id]
		var anchor: Lodged = q.on
		if retired or not anchor.holds() or not home.can_hit(anchor.f) or int(q.hits)>=int(cfg.passes):
			orbits.erase(id)
			continue
		if age<q.next:
			continue
		q.hits += 1
		q.next = age+float(cfg.pass_s)
		var p := anchor.part
		var d := -anchor.out().normalized()
		_sheet = 0.27 if int(q.hits)%2 else -0.27
		var h := blow(anchor.f,p,anchor.at(),d,float(q.J),"blades","cut")
		if h!=null:
			note("recut",p)
			cue("impact_blades_body",anchor.at())


func busy() -> bool:
	return not orbits.is_empty() or super()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if school=="earth":
		for id: int in orbits.keys():
			var q: Dictionary = orbits[id]
			if q.on.holds() and q.on.at().distance_to(at)<=r+0.16:
				orbits.erase(id)
				note("blunted",at)


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in orbits.values():
		var anchor: Lodged = q.on
		if not anchor.holds():
			continue
		var n := anchor.out().normalized()
		var x := n.cross(UP).normalized()
		if x.is_zero_approx():
			x = n.cross(Vector3.RIGHT).normalized()
		var a := anchor.at()+n*0.072
		for j in 4:
			var axis := x.rotated(n,TAU*j/4.0+age*9.3)
			var tip := a+axis*0.18
			Wire.line(out,tip,tip+axis.rotated(n,1.95)*0.14,0.039,Art.GOLD,1.13)
			Wire.line(out,tip,tip+axis.rotated(n,-1.91)*0.09,0.033,Art.HOT,0.78)
