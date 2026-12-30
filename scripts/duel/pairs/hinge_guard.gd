extends "res://scripts/duel/pairs/clutter_walker.gd"
## The floor owns the trunk. Only the hinged board travels.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const LEAF := Color("8cca48")
const PITH := Color("fff5ac")
var base := Vector3.INF
var born_at := 0.0
var swung := false
var chopping := false
var length := 0.0


func _enemy(f: Fighter) -> bool:
	return super(f) and Garden.still_opposed(pilot,f)


func seize(who: Fighter) -> void:
	if not is_instance_valid(who) or not Garden.still_opposed(pilot,who):
		return
	super(who)
	chopping = false
	swung = false


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if not dead and contact.get("collider")==self and contact.get("first",false) and not p.ward_hit and p.cast!=pair.cast_id and p.school=="fire":
		pair.note("burned",origin_id)
		retire()
		return
	super(p,contact)


func _supported() -> bool:
	var ignore: Array[RID] = [get_rid()]
	var floor_ray := PhysicsRayQueryParameters3D.create(base,base-UP*0.51,MASK,ignore)
	var hit := get_world_3d().direct_space_state.intersect_ray(floor_ray)
	return not hit.is_empty() and hit.normal.y>0.69


func _turn() -> float:
	if not chopping:
		return -0.84
	return lerpf(-0.84,0.84,smoothstep(0.12,0.92,(pair.age-born_at)/float(pair.cfg.swing_s)))


func _stroke() -> void:
	var start := base+UP*0.41
	for f: Fighter in People.bodies():
		if not _enemy(f):
			continue
		var p: VoxelPart = pair.brushes(f,start,length)
		if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
			continue
		var at := p.to_global(p.to_local(start).clamp(-p.half_ext,p.half_ext))
		var delta := at-start
		if delta.length()>length or absf(delta.y)>0.69 or not _clear(at):
			continue
		var way := delta.slide(UP).normalized()
		if way.dot(axis)<cos(0.84) or pair.warded(f,way,at,"animation"):
			continue
		if pair.smash(self,f,p):
			pair.note("swat",f.get_instance_id())
			return
	pair.note("ducked",origin_id)


func step(_dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pilot) or not pilot.alive or pair.age>=finish_at or pair.age>=unbind_at or not _supported():
		retire()
		return
	if not global_position.is_equal_approx(base):
		global_position = base
	if pair.age<ready_at:
		return
	if chopping:
		var u: float = (pair.age-born_at)/float(pair.cfg.swing_s)
		if not swung and u>=0.62:
			swung = true
			_stroke()
		if u>=1.0:
			chopping = false
			next_at = pair.age+float(pair.cfg.rearm_s)
		return
	if pair.age<next_at:
		return
	next_at = pair.age+float(pair.cfg.read_s)
	var nearest := length
	var aim := Vector3.ZERO
	for f: Fighter in People.bodies():
		if not _enemy(f) or pair.left_for(f)<=0.055:
			continue
		var p: VoxelPart = pair.brushes(f,base+UP*0.41,length)
		if not is_instance_valid(p) or not _clear(p.global_position):
			continue
		var d := (p.global_position-base).slide(UP)
		if d.length()<float(pair.cfg.min_m) or d.length()>nearest:
			continue
		nearest = d.length()
		aim = d.normalized()
	if not aim.is_zero_approx():
		chopping = true
		swung = false
		born_at = pair.age
		axis = aim
		side = axis.cross(UP)
		pair.note("windup",axis)
		pair.cue("hand_close",base)


func paint(out: Array,t: float) -> void:
	super(out,t)
	if dead or not base.is_finite():
		return
	var top := base+UP*0.41
	for i in 6:
		var d := Vector3.RIGHT.rotated(UP,TAU*i/6.0)
		var toe := base+d*0.51-UP*0.318
		var knee := base+d*0.22-UP*0.083
		Ink.line(out,base,knee,0.101,COPPER)
		Ink.line(out,knee,toe,0.089,OAK)
		Ink.line(out,knee,knee+d*0.26+UP*0.15,0.084,LEAF,0.29)
	Ink.line(out,base,top,0.141,OAK)
	var d := axis.rotated(UP,_turn())
	var reach_now := length if chopping else 0.61
	var end := top+d*reach_now
	for j in range(-1,2):
		var offset := d.cross(UP)*j*0.112
		Ink.line(out,top+offset,end+offset,0.112,COPPER if j==0 else OAK,0.22)
	if chopping:
		Ink.line(out,end,end+UP*0.12,0.094,PITH,0.71)
		for angle: float in [-0.84,0.84]:
			var foot := base-UP*0.29+axis.rotated(UP,angle)*length
			Ink.line(out,foot,foot+UP*0.31,0.069,LEAF,0.69)
