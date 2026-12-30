extends "res://scripts/duel/pairs/transmute_cast.gd"
## Only a real joint in the map's support graph transmits rust.
## No nearest-prop proxy. A joined support fails through Structure.lost.
const Rust := preload("res://scripts/duel/pairs/rust_lease.gd")
const KEY := &"joint_rust"
var wear := Rust.new()
var fixtures := {}
var replayed := 0


func start() -> void:
	wear.bind(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Rust.OXIDE,Rust.RUST],"light":Rust.AMBER,"sparks":[Etch.GOLD,Rust.AMBER],"n":13}


func dress(q: Dictionary) -> void:
	if not q.cell.is_empty() and q.cell.p==q.p and q.cell.f==q.f:
		wear.wear(q.cell)


func _iron(b: Breakable) -> bool:
	return is_instance_valid(b) and b.kind in Rust.IRON and not b.broken and not b.is_queued_for_deletion() and b.is_inside_tree() and court.is_ancestor_of(b)


func _attach(b: Breakable,at: Vector3,first: bool) -> bool:
	if not _iron(b) or b.has_meta(KEY) or fixtures.size()>=int(cfg.fixtures):
		return false
	var id := b.get_instance_id()
	b.set_meta(KEY,self)
	fixtures[id] = {"b":b,"lp":b.to_local(at),"due":age+Tuning.f("combo.time.replay_s") if first else INF,
		"ready":age+0.062,"end":age+float(cfg.wear_s)}
	note("rusted",id)
	return true


func rust_ready(b: Breakable) -> bool:
	var id := b.get_instance_id()
	return not retired and fixtures.has(id) and age>=float(fixtures[id].ready)


func obstacle(b: Breakable,a: Vector3,_n: Vector3,_d: Vector3) -> void:
	if _attach(b,a,true):
		cue("charge_hum_rise",a)


func present(q: Dictionary) -> void:
	if spec.form=="imbue":
		return
	var origin: Vector3 = q.at+UP*0.64
	var best: Breakable
	var closest_ := float(q.r)
	var pt := Vector3.ZERO
	for b: Breakable in Breakable.all.duplicate():
		if not _iron(b) or b.has_meta(KEY):
			continue
		var box := Growth.box_of(b)
		var point := origin.clamp(box.position,box.end)
		if origin.distance_to(point)>closest_:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin,point+point.direction_to(box.get_center())*0.16,MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)==b:
			closest_ = origin.distance_to(hit.position)
			pt = hit.position
			best = b
	if best!=null:
		obstacle(best,pt,UP,flat_aim())


func _joints(b: Breakable) -> Array:
	var out := []
	if not is_instance_valid(b.structure) or b.node<0:
		return out
	var g := b.structure.graph
	if b.node>=g.size() or not g.alive[b.node]:
		return out
	for links: Array[PackedInt32Array] in [g.rests_on,g.carries,g.hangs,g.hung_by]:
		for index: int in links[b.node]:
			if index<0 or index>=g.size() or not g.alive[index]:
				continue
			var peer: Breakable = b.structure.blocks[index] if is_instance_valid(b.structure.blocks[index]) else null
			if _iron(peer) and peer!=b and peer not in out:
				out.append(peer)
	return out


func _lose_support(b: Breakable) -> void:
	if not _iron(b) or not is_instance_valid(b.structure) or b.node<0:
		return
	var g := b.structure.graph
	if b.node>=g.size() or not g.alive[b.node] or (g.carries[b.node].is_empty() and g.hung_by[b.node].is_empty()):
		return
	var at := Growth.box_of(b).get_center()
	b._lost(Structure.CAUSE_BROKEN)
	b.collapse(at,Vector3.DOWN,Breakable.J_MIN)
	note("gave_way",at)


func _spread(q: Dictionary) -> void:
	q.due = INF
	var b: Breakable = q.b
	var pt := b.to_global(q.lp)
	var collapse := []
	for peer: Breakable in _joints(b):
		if replayed>=Tuning.i("combo.rust.spread_pieces"):
			break
		var box := Growth.box_of(peer)
		var at := pt.clamp(box.position,box.end)
		if _attach(peer,at,false):
			replayed += 1
			splash(at,UP,7,1.56,0.059,[Rust.AMBER,Rust.RUST,Rust.OXIDE])
			collapse.append(peer)
			note("spread",replayed)
	_lose_support(b)
	for peer: Breakable in collapse:
		_lose_support(peer)


func _drop(id: int) -> void:
	var b: Variant = fixtures[id].b
	if is_instance_valid(b) and b.has_meta(KEY) and b.get_meta(KEY)==self:
		b.remove_meta(KEY)
	fixtures.erase(id)


func travel(_dt: float) -> void:
	wear.tick()
	for id: int in fixtures.keys():
		var q: Dictionary = fixtures[id]
		if not is_instance_valid(q.b) or not _iron(q.b) or age>=float(q.end):
			_drop(id)
		elif age>=float(q.due):
			_spread(q)


func _joint_visible(b: Breakable,at: Vector3,pt: Vector3) -> bool:
	if at.is_equal_approx(pt):
		return true
	var ray := PhysicsRayQueryParameters3D.create(at,pt,MASK)
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or SolidPieces.breakable_of(hit.collider)==b


func counter(at: Vector3,r: float) -> void:
	wear.reverse(at,r)
	for id: int in fixtures.keys():
		var q: Dictionary = fixtures[id]
		if not is_instance_valid(q.b):
			_drop(id)
			continue
		var pt: Vector3 = q.b.to_global(q.lp)
		if pt.distance_to(at)<=r+0.28 and _joint_visible(q.b,at,pt):
			_drop(id)
			note("restored",id)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="chaos":
		return
	for q: Dictionary in fixtures.values():
		if not is_instance_valid(q.b):
			continue
		var pt: Vector3 = q.b.to_global(q.lp)
		if pt.distance_to(at)<=r+0.31 and _joint_visible(q.b,at,pt):
			q.due = INF
			note("scrambled",pt)


func clear_all() -> void:
	for id: int in fixtures.keys():
		_drop(id)
	wear.clear()


func extra() -> bool:
	return not fixtures.is_empty() or not wear.claims.is_empty()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var head: Vector3 = jet.from
		var tip: Vector3 = jet.to
		for n in 10:
			FineInk.line(out,head.lerp(tip,n/10.0),head.lerp(tip,(n+1)/10.0),0.074,Color("ffc08a"),1.02)
	wear.paint(out)
	for q: Dictionary in fixtures.values():
		if not is_instance_valid(q.b) or q.b.broken:
			continue
		var box := Growth.box_of(q.b)
		var at: Vector3 = q.b.to_global(q.lp)
		var u := 1.0 if is_inf(float(q.due)) else 1.0-clampf((float(q.due)-age)/Tuning.f("combo.time.replay_s"),0.0,1.0)
		for i in 26:
			var d := flat_aim().rotated(UP,i*2.4)+UP*sin(i*3.75)
			var point := (at+d*(0.14+u*0.81)).clamp(box.position,box.end)
			out.append(VoxelShape.cube(point,0.083,Rust.RUST if i%3 else Rust.AMBER,0.32))
	for q: Dictionary in fields:
		for i in 12:
			var at: Vector3 = q.at+flat_aim().rotated(UP,i*2.4)*sqrt(i/12.0)*float(q.r)
			Etch.line(out,at,at+UP*(0.19+0.31*absf(sin(i))),0.087,Rust.OXIDE)
			out.append(VoxelShape.cube(at+UP*0.21,0.102,Rust.AMBER,0.83))
