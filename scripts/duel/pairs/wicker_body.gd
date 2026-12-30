extends "res://scripts/duel/pairs/clutter_walker.gd"
## The original summon keeps its one place while broken. It cannot
## fight or obstruct the lane while the shanks are scattered.
var pieces := []
var returning := []
var knit_at := INF
var rebuilt := false
var initial_hp := 0.0
var links := []
var saved_layer := 0
var saved_mask := 0


func _enemy(f: Fighter) -> bool:
	return super(f) and pair.eligible(f)


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or pair.retired or p.ward_hit or p.cast==pair.cast_id or not contact.get("first",false):
		return
	var body: Variant = contact.get("collider")
	if body!=self and not pieces.has(body):
		return
	if p.school in ["fire","necromancy"]:
		pair.note("burnt" if p.school=="fire" else "unbound",origin_id)
		retire()
		return
	if body!=self or not pieces.is_empty() or seen_hits.has(p.id):
		return
	seen_hits[p.id] = true
	hp -= maxf(float(contact.get("J",0.0)),p.mass_kg*float(contact.get("speed",0.0)))
	if hp<=0.0:
		if rebuilt:
			pair.note("spent",origin_id)
			retire()
		else:
			_scatter()


func _scatter() -> void:
	saved_layer = collision_layer
	saved_mask = collision_mask
	collision_layer = 0
	collision_mask = 0
	knit_at = pair.age+Tuning.f("combo.wicker.reknit_s")
	for i in 6:
		var chip := Breakable.Piece.new()
		chip.collision_layer = Breakable.LAYER_RUBBLE
		chip.collision_mask = VoxelPart.LAYER_WORLD
		chip.mass = clampf(kg/6.0,0.09,1.19)
		chip.set_meta(&"ord_woken_prop",self)
		chip.set_meta(&"origin_piece",origin_id)
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.098,0.104,0.212)
		col.shape = box
		chip.add_child(col)
		pair.court.add_child(chip)
		chip.global_position = global_position
		var d := side.rotated(UP,i*TAU/6)
		chip.linear_velocity = d*(1.19+(i%2)*0.37)+UP*(1.76+0.27*(i%3))
		chip.angular_velocity = d.cross(UP)*6.31
		pieces.append(chip)
	pair.note("broken",origin_id)
	pair.cue("rock_knock",global_position)


func _lost() -> void:
	pair.note("scattered",origin_id)
	retire()


func _gather() -> void:
	var ids: Array[RID] = [get_rid()]
	for b: Breakable.Piece in pieces:
		if not is_instance_valid(b) or b.is_queued_for_deletion() or not b.has_meta(&"ord_woken_prop") or b.get_meta(&"ord_woken_prop")!=self or b.get_meta(&"origin_piece",0)!=origin_id or b.has_meta(&"ord_tk_held") or b.global_position.distance_to(global_position)>float(pair.cfg.scatter_m):
			_lost()
			return
		ids.append(b.get_rid())
	var u := clampf(1.0-(knit_at-pair.age)/float(pair.cfg.knit_back_s),0.0,1.0)
	if u<=0.0:
		return
	var first := returning.is_empty()
	for i: int in pieces.size():
		var chip: Breakable.Piece = pieces[i]
		var a := chip.global_position
		var repair_position := global_position+side*(i%3-1)*0.093+UP*(0.068 if i>=3 else -0.068)
		var ray := PhysicsRayQueryParameters3D.create(a,repair_position,MASK,ids)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			_lost()
			return
		if first:
			chip.freeze = true
			returning.append(a)
		chip.global_position = (returning[i] as Vector3).lerp(repair_position,smoothstep(0.0,1.0,u))
	if pair.age<knit_at:
		return
	var at := fit(pair,global_position,ids)
	if not at.is_finite() or at.distance_to(global_position)>0.73:
		_lost()
		return
	global_position = at
	_clear_pieces()
	rebuilt = true
	hp = initial_hp*0.5
	collision_layer = saved_layer
	collision_mask = saved_mask
	ready_at = pair.age+0.13
	jammed = 0.0
	pair.note("reknit",origin_id)
	pair.note("knit_hp",hp)
	pair.cue("hand_close",global_position)


func _clear_pieces() -> void:
	for b: Breakable.Piece in pieces:
		if is_instance_valid(b) and not b.is_queued_for_deletion() and b.has_meta(&"ord_woken_prop") and b.get_meta(&"ord_woken_prop")==self:
			if b.has_meta(&"ord_tk_held") or b.get_meta(&"origin_piece",0)!=origin_id:
				# A captured chip no longer belongs to this walker. Do not
				# erase a different owner's hold or restore its collision mask.
				b.remove_meta(&"ord_woken_prop")
				if b.get_meta(&"origin_piece",0)==origin_id:
					b.remove_meta(&"origin_piece")
				continue
			b.collision_layer = 0
			b.queue_free()
	pieces.clear()
	returning.clear()


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or pair.age>=finish_at or not is_instance_valid(pilot) or not pilot.alive or pilot!=pair.source:
		retire()
	elif not pieces.is_empty():
		_gather()
	else:
		super(dt)


func retire() -> void:
	if not pieces.is_empty():
		items.clear()
		_clear_pieces()
	super()


func paint(out: Array,t: float) -> void:
	if dead:
		return
	if not pieces.is_empty():
		for b: Breakable.Piece in pieces:
			if not is_instance_valid(b):
				continue
			var a := b.global_position
			Ink.line(out,a-b.global_basis.z*0.109,a+b.global_basis.z*0.09,0.114,OAK,0.44)
			var mid := a.lerp(global_position,0.53)+UP*0.116
			Ink.line(out,a,mid,0.056,Color("9cc838"),0.93)
			Ink.line(out,mid,global_position,0.042,Color("547e21"),0.66)
		return
	super(out,t)
	var root := global_position
	for n: int in [-1,1]:
		var knee := root+axis*(sin(t*9.1)*n*0.148)+side*n*0.258-UP*0.18
		var toe := root+side*n*0.177-UP*(0.33+0.09*cos(t*9.1)*n)
		Ink.line(out,root+UP*0.27,knee,0.078,Color("80b132"),0.84)
		Ink.line(out,knee,toe,0.074,Color("477f2b"),0.61)
		Ink.line(out,knee,knee+side*n*0.133+UP*0.052,0.082,Color("bded69"),0.94)
