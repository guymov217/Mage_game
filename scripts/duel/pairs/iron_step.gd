extends "res://scripts/duel/pairs/clutter_walker.gd"
## The same stool, same HP and same summon slot under either pilot.
## A reverse returns its wood. Nothing is respawned on a transfer.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const POLAR := Color("90eeff")
var board_kg := 0.0
var plain_k := 0.0
var stopped := 0.0
var drop_v := 0.0
var fell := false
var pull_at := Vector3.INF
var magnet_read := 0.0


func _enemy(f: Fighter) -> bool:
	return super(f) and Garden.still_opposed(pilot,f)


func undo() -> void:
	if dead or material!="iron" or items.is_empty():
		return
	material = "wood"
	items[0].kind = material
	items[0].kg = board_kg
	items[0].k = plain_k
	_resize()
	stopped = 0.0
	pull_at = Vector3.INF
	pair.note("softened",origin_id)
	pair.cue("brand_clang",global_position)


func arc_stop() -> void:
	if not dead and material=="iron" and pair.age>=stopped:
		stopped = pair.age+float(pair.cfg.stop_s)
		pair.note("stalled",origin_id)
		pair.cue("brand_clang",global_position)


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or pair.retired or contact.get("collider")!=self or p.ward_hit or not contact.get("first",false) or p.cast==pair.cast_id or seen_hits.has(p.id):
		return
	if material=="iron" and p.school!="necromancy":
		if p.school=="lightning":
			seen_hits[p.id] = true
			arc_stop()
			return
		if p.kind!="blunt" or p.school=="fire":
			seen_hits[p.id] = true
			pair.note("skated",origin_id)
			pair.cue("brand_clang",global_position)
			return
	super(p,contact)


func _footing(dt: float) -> bool:
	var a := global_position
	var ignore: Array[RID] = [get_rid()]
	var probe := PhysicsRayQueryParameters3D.create(a+UP*0.05,a-UP*0.71,MASK,ignore)
	var hit := get_world_3d().direct_space_state.intersect_ray(probe)
	if not hit.is_empty() and hit.normal.y>=0.48:
		var board := SolidPieces.breakable_of(hit.collider)
		if material=="iron" and is_instance_valid(board) and board.kind=="wood" and not board.broken and (board.get_meta(&"through",false) or board.has_meta(&"through_layer")):
			board.collapse(hit.position,Vector3.DOWN,minf(38.0,kg*0.34))
			pair.note("broken_floor",board.get_instance_id())
			pair.cue("rock_knock",hit.position)
		elif is_instance_valid(board) and board.broken:
			return false
		else:
			if fell:
				pair.cue("rock_knock",a)
			fell = false
			drop_v = 0.0
			return true
	fell = true
	drop_v = minf(float(pair.cfg.drop_speed),drop_v+dt*11.5)
	var contact := move_and_collide(Vector3.DOWN*drop_v*dt)
	if contact!=null and contact.get_collider() is VoxelPart and pair.age>=next_at and pair.age>=stopped:
		_engage()
	if not dead and global_position.y<watch.y-12.0:
		retire()
	return false


func _magnet(dt: float) -> bool:
	if material!="iron":
		return false
	if pair.age>=magnet_read:
		magnet_read = pair.age+float(pair.cfg.read_s)
		pull_at = Vector3.INF
		var magnets := []
		for other: Node in pair.home._alive():
			if other!=pair and not other.retired and other.has_method(&"iron_sites"):
				other.iron_sites(magnets,null)
		var best := float(pair.cfg.magnet_m)
		for q: Dictionary in magnets:
			if not q.get("magnet",false):
				continue
			var gap := global_position.distance_to(q.at)
			if gap<best and _clear(q.at):
				best = gap
				pull_at = q.at
	if not pull_at.is_finite() or not _clear(pull_at):
		return false
	var shift := (pull_at-global_position).slide(UP)
	if shift.length()>0.18:
		move_and_collide(shift.limit_length(float(pair.cfg.magnet_mps)*dt))
	pair.note("drawn",origin_id)
	return true


func step(dt: float) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or not is_instance_valid(pilot) or not pilot.alive or pair.age>=minf(finish_at,unbind_at) or pair.age<ready_at:
		super(dt)
		return
	if not _footing(dt) or _magnet(dt) or pair.age<stopped:
		return
	super(dt)


func paint(out: Array,t: float) -> void:
	super(out,t)
	if dead or material!="iron":
		return
	var at := global_position
	var span := 3 if pair.spec.form=="wall" else 1
	for i in range(-span,span+1):
		var post := at+side*float(i)*0.143+axis*0.161
		Ink.line(out,post-UP*0.138,post+UP*0.197,0.128,STEEL if i%2 else JAM)
		out.append(VoxelShape.cube(post+UP*0.156+axis*0.081,0.048,GOLD,0.84))
	for sign_: float in [-1.0,1.0]:
		var a := at+side*0.21*sign_+UP*0.222
		var fist := a+axis*(0.19+0.083*sin(stride)*sign_)-UP*0.116
		Ink.line(out,a,fist,0.082,COPPER)
		out.append(VoxelShape.cube(fist,0.146,STEEL.lightened(0.36),0.19))
		if pair.age<stopped:
			var peak := a+UP*(0.29+0.051*sin(11.0*t))+side*0.11*sign_
			Ink.line(out,a,peak,0.039,POLAR,1.22)
			Ink.line(out,peak,at+UP*0.39,0.051,GOLD,1.15)
	if pull_at.is_finite():
		Ink.line(out,at+UP*0.23,pull_at,0.031,POLAR,0.61)
