extends RefCounted
## Breakable terrain shares one wall ticket per cast, separate from living
## summons. Broken support, expiry and wall eviction all release matter.
const UP := Vector3.UP
const STONE := [Color("686276"),Color("7f7987"),Color("a59991"),Color("c2baac")]
const COLD := [Color("4277ae"),Color("6fc1e9"),Color("a3eaff"),Color("dbfbff")]
var pair: Node3D
var slot: SpellFx
var blocks := []
var serial := 0
var next_check := 0.0
var spent := false


func _init(c: Node3D) -> void:
	pair = c


func active() -> bool:
	return is_instance_valid(slot) and not slot.done and not blocks.is_empty()


func _taken() -> bool:
	if spent or (is_instance_valid(slot) and slot.done):
		return true
	if pair.duel!=null:
		return false
	var count := 1
	for field: Dictionary in pair.home.room.d.projectiles._fields:
		if not field.enemy and field.spec.form=="wall":
			count += 1
	for c: Node in pair.home.casts:
		if not is_instance_valid(c) or c.retired or c.source!=pair.source or c.cast_id<=pair.cast_id:
			continue
		if (c.has_method("glacier_cover") and c.glacier_cover()) or c.spec.form=="wall":
			count += 1
	return count>Tuning.i("duel.max_walls")


func plant(a: Vector3,size: Vector3,cold := false) -> Breakable:
	if not a.is_finite() or pair.retired or _taken():
		return null
	var shape := BoxShape3D.new()
	shape.size = size
	var center := UP*(size.y*0.5+0.038)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY,a+center)
	q.collision_mask = pair.MASK|VoxelPart.LAYER_BODY|VoxelPart.LAYER_CORPSE
	if not pair.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
		return null
	for entry: Dictionary in blocks:
		if (entry.at as Vector3).distance_to(a)<size.x:
			return null
	if slot==null:
		slot = SpellFx.new()
		slot.name = "FoldCover"
		pair.add_child(slot)
		var spells := pair.court.get_node_or_null("DuelSpells") as DuelSpells
		if spells!=null:
			spells._track_wall(pair.ev.slot,slot)
	if _taken():
		return null
	var b := Breakable.make(pair,"","ice" if cold else "stone",a,0.0,shape,center,[],{},false,float(pair.cfg.block_hp))
	b.has_chunk_model = false
	serial += 1
	b.pid = 189000000+posmod(pair.cast_id,1000000)*16+serial
	b.local_box = AABB(center-size*0.5,size)
	blocks.append({"b":b,"pid":b.pid,"at":a,"size":size,"cold":cold,"until":pair.age+float(pair.cfg.block_s)})
	pair.note("cover",b)
	pair.cue("ice_grow" if cold else "rock_knock",a)
	return b


func dismiss(q: Dictionary) -> void:
	blocks.erase(q)
	if is_instance_valid(Matter.current):
		Matter.current.props.erase(q.pid)
	if is_instance_valid(q.b) and q.b.is_inside_tree() and not q.b.broken:
		q.b.away()


func step() -> Array:
	var lost := []
	if _taken():
		close()
		return lost
	var scan: bool = pair.age>=next_check
	if scan:
		next_check = float(pair.age)+0.17
	for q: Dictionary in blocks.duplicate():
		if not is_instance_valid(q.b) or q.b.broken or q.b.is_queued_for_deletion():
			lost.append(q.at)
			dismiss(q)
		elif pair.age>=q.until:
			dismiss(q)
		elif scan:
			var ray := PhysicsRayQueryParameters3D.create(q.at+UP*0.116,q.at-UP*0.19,pair.MASK,[q.b.get_rid()])
			if pair.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				dismiss(q)
	if blocks.is_empty() and is_instance_valid(slot):
		close()
	return lost


func close() -> void:
	spent = true
	for q: Dictionary in blocks.duplicate():
		dismiss(q)
	if is_instance_valid(slot) and not slot.done:
		slot.finish_now()


func paint(out: Array) -> void:
	for q: Dictionary in blocks:
		var size: Vector3 = q.size
		var n := maxi(2,roundi(size.x/0.192))
		var step := size.x/n
		var rows := maxi(1,roundi(size.y/step))
		var ink := COLD if q.cold else STONE
		for j: int in rows:
			for i: int in n:
				for k: int in n:
					if j>0 and j<rows-1 and i>0 and k>0 and i<n-1 and k<n-1:
						continue
					var at: Vector3 = q.at+Vector3((i+0.5)*step-size.x*0.5,0.038+(j+0.5)*size.y/rows,(k+0.5)*step-size.z*0.5)
					var edge := i==k or i+k==n-1
					var col: Color = ink[3 if edge and j==rows-1 else (i*7+j*5+k)%3]
					out.append(VoxelShape.cube(at,step*1.014,col,0.39 if q.cold else 0.077))
