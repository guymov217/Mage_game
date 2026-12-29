extends CharacterBody3D
## One physical piece of furniture, one slot. The hand steers it only
## before it drops. Once dropped the copper feet run a straight line.
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Slot := preload("res://scripts/duel/pairs/bone_crawler.gd")
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const OAK := Color("94583b")
const COPPER := Color("ff994c")
const STEEL := Color("8192a6")
const JAM := Color("523146")
const MOSS := Color("61fca7")
const GOLD := Color("ffd589")
var pair: Node3D
var keeper: Node3D
var origin_id := 0
var material := ""
var kg := 0.0
var weight := 0.0
var hp := 0.0
var foe: Fighter
var only_id := 0
var side := Vector3.RIGHT
var axis := Vector3.FORWARD
var lifted := false
var dead := false
var loose := false
var launched := false
var ready_at := INF
var finish_at := INF
var stride := 0.0
var swing := 0.0
var handle := Vector3.INF
var target := Vector3.INF
var size_m := 0.0
var latched := false


func fit(c: Node3D,at: Vector3,ignore: Array[RID]) -> Vector3:
	if not at.is_finite():
		return Vector3.INF
	var box := BoxShape3D.new()
	box.size = Vector3(0.46,0.51,0.38)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = MASK|VoxelPart.LAYER_BODY
	query.exclude = ignore
	var world := c.get_world_3d().direct_space_state
	var flat: Vector3 = c.flat_aim()
	for delta: Vector3 in [Vector3.ZERO,UP*0.39,-flat*0.63,flat*0.63,flat.cross(UP)*0.71,-flat.cross(UP)*0.71]:
		var point := at+delta
		query.transform = Transform3D(Basis.IDENTITY,point)
		if not world.intersect_shape(query,1).is_empty():
			continue
		if delta.is_zero_approx() or world.intersect_ray(PhysicsRayQueryParameters3D.create(at,point,MASK,ignore)).is_empty():
			return point
	return Vector3.INF


func wake(c: Node3D,item: Dictionary,point: Vector3) -> void:
	pair = c
	origin_id = int(item.id)
	kg = float(item.kg)
	weight = clampf(float(item.k),0.21,1.0)
	material = item.kind
	hp = float(c.cfg.tool_hp)*(0.54+weight*0.46)
	size_m = 0.78+weight*0.22
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.44,0.49,0.36)*size_m
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = MASK|VoxelPart.LAYER_BODY
	set_meta(&"raised_by",c.source.get_instance_id())
	set_meta(&"woken_id",origin_id)
	c.court.add_child(self)
	global_position = point
	axis = c.flat_aim()
	side = axis.cross(UP)
	c.court.solid.contacted.connect(_hit)
	if c.duel==null:
		c.home.room.d.projectiles.register_summon(self)
	c.cue("hand_out",point)
	c.note("woke",origin_id)


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or pair.retired or contact.get("collider")!=self or p.ward_hit or not contact.get("first",false) or p.cast==pair.cast_id:
		return
	if p.school=="necromancy":
		pair.note("unbound",origin_id)
		retire()
		return
	hp -= maxf(float(contact.get("J",0.0)),p.mass_kg*float(contact.get("speed",0.0)))
	pair.note("dented",origin_id)
	if hp<=0.0:
		pair.note("splintered",origin_id)
		retire()


func retire() -> void:
	if dead:
		return
	dead = true
	if is_instance_valid(keeper) and keeper.get_meta(&"armed_club",0)==get_instance_id():
		keeper.remove_meta(&"armed_club")
		keeper.remove_collision_exception_with(self)
	keeper = null
	collision_layer = 0
	collision_mask = 0
	remove_meta(&"raised_by")
	if is_instance_valid(pair) and not pair.retired and is_inside_tree():
		pair.splash(global_position,UP,12,2.32,0.073,[OAK,COPPER,JAM],0.36)
		pair.cue("rock_knock",global_position)
	queue_free()


func carry_by(g: CharacterBody3D) -> void:
	if dead or loose or not is_instance_valid(g) or g.has_meta(&"armed_club"):
		return
	keeper = g
	g.set_meta(&"armed_club",get_instance_id())
	add_collision_exception_with(g)
	g.add_collision_exception_with(self)


func _clear(at: Vector3) -> bool:
	var ignore: Array[RID] = [get_rid()]
	if is_instance_valid(keeper):
		ignore.append(keeper.get_rid())
	var q := PhysicsRayQueryParameters3D.create(global_position,at,MASK,ignore)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _enemy(f: Fighter) -> bool:
	if not is_instance_valid(f) or f==pair.source or not pair.home.can_hit(f) or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return false
	if only_id!=0 and f.get_instance_id()!=only_id:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=pair.source.slot
	return not pair.friend(f)


func _find() -> Fighter:
	if _enemy(foe) and _clear(foe.torso.global_position):
		return foe
	var best := float(pair.cfg.seek_m)
	var who: Fighter
	for f: Fighter in pair.others():
		if not _enemy(f):
			continue
		var dist := global_position.distance_to(f.torso.global_position)
		if dist<best and _clear(f.torso.global_position):
			best = dist
			who = f
	return who


func drop(toward: Fighter=null) -> void:
	if dead or loose:
		return
	if is_instance_valid(keeper):
		if keeper.get_meta(&"armed_club",0)==get_instance_id():
			keeper.remove_meta(&"armed_club")
		remove_collision_exception_with(keeper)
		keeper.remove_collision_exception_with(self)
	keeper = null
	loose = true
	foe = toward
	if pair.spec.form=="imbue" and is_instance_valid(toward):
		# A coat belongs to its true sender, even after a sidestep or a
		# vanished attacker. The released chair cannot choose a bystander.
		only_id = toward.get_instance_id()
	finish_at = float(pair.age)+Tuning.f("combo.wielded.solo_s")
	ready_at = float(pair.age)+float(pair.cfg.solo_warn_s)
	pair.note("solo",origin_id)


func _punch(f: Fighter,arm: bool) -> bool:
	if not _enemy(f):
		return false
	var p: VoxelPart = pair.brushes(f,global_position,float(pair.cfg.tool_m))
	if p==null:
		return false
	var pt := p.to_global(p.to_local(global_position).clamp(-p.half_ext,p.half_ext))
	if not _clear(pt):
		return false
	var way := (p.global_position-global_position).normalized()
	if way.is_zero_approx() or not arm:
		way = axis
	if pair.warded(f,way,pt,"animation"):
		return true
	var k := float(pair.cfg.tool_hit_k)*weight*(1.0 if arm else 0.77)
	var h: HitEvent = pair.blow(f,p,pt,way,float(pair.budget)*k,"animation")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	pair.eats(h,0.053*sqrt(weight))
	var push := (0.91+weight*1.37)*(1.0 if arm else 0.72)
	pair.pay_off(f,axis,push/maxf(0.1,Tuning.f("knockback.gain_hit")),Rib.print_of(),"animation")
	pair.note("swing" if arm else "charged",f.get_instance_id())
	pair.note("pressure",f.get_instance_id())
	pair.cue("rock_knock",pt)
	return true


func _advance(point: Vector3,speed: float,dt: float) -> bool:
	var before := global_position
	var col := move_and_collide((point-before).limit_length(speed*dt))
	stride += before.distance_to(global_position)*6.8
	return col==null


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair.source) or not pair.source.alive or pair.retired:
		retire()
		return
	if not loose and (not is_instance_valid(keeper) or keeper.is_queued_for_deletion() or keeper.dead):
		drop()
	if loose:
		if pair.age>=finish_at:
			retire()
			return
		if not launched:
			foe = _find()
			if foe==null:
				return
			axis = (foe.torso.global_position-global_position).slide(UP).normalized()
			if axis.is_zero_approx():
				axis = pair.flat_aim()
			side = axis.cross(UP)
			if pair.age<ready_at:
				return
			launched = true
			pair.note("heading",axis)
		var next := global_position+axis*float(pair.cfg.solo_mps)*dt
		var world := get_world_3d().direct_space_state
		var floor_hit := world.intersect_ray(PhysicsRayQueryParameters3D.create(next+UP*0.09,next-UP*2.44,MASK,[get_rid()]))
		if floor_hit.is_empty() or floor_hit.normal.y<0.57:
			retire()
			return
		var height := 0.29+absf(sin(stride))*0.13
		next.y = move_toward(global_position.y,float(floor_hit.position.y)+height,dt*4.8)
		var free_way := _advance(next,float(pair.cfg.solo_mps),dt)
		for f: Fighter in pair.others():
			if not DuelDodge.passing(f) and _punch(f,false):
				retire()
				return
		if not free_way:
			retire()
		return
	axis = keeper.face
	side = axis.cross(UP)
	var rest := keeper.global_position+UP*(0.59+0.56*float(keeper.growth))+side*0.57+axis*0.39
	var destination := rest
	if swing>0.0:
		swing = maxf(0.0,swing-dt*3.05)
		var phase := sin((1.0-swing)*PI)
		destination = rest.lerp(target,phase)+UP*(0.17*phase)+side*(0.22*sin((1.0-swing)*TAU))
	_advance(destination,float(pair.cfg.tool_mps)*(2.18 if swing>0.0 else 1.0),dt)
	if not lifted and global_position.distance_to(rest)<0.31:
		lifted = true
		pair.note("armed",origin_id)
	if not lifted or latched or swing<=0.0 or swing>0.72:
		return
	if _punch(foe,true):
		latched = true


func swing_at(f: Fighter,at: Vector3) -> void:
	if dead or not lifted or loose or latched or swing>0.0:
		return
	foe = f
	target = at
	swing = 1.0
	pair.note("windup",origin_id)


func paint(out: Array,t: float) -> void:
	if dead:
		return
	var at := global_position
	var tilt := 0.91*sin(swing*PI) if not loose else 0.16*cos(stride)
	var up := UP.rotated(side,tilt)
	var d := axis.rotated(side,tilt)
	var tint := STEEL if material in ["iron","bronze"] else OAK
	var alive := MOSS if loose else COPPER
	var k := size_m
	for i in range(-2,3):
		for j in range(-1,2):
			out.append(VoxelShape.cube(at+k*(side*i*0.085+d*j*0.091),0.099*k,tint if j else JAM,0.31))
	for i: int in [-1,1]:
		var post := at+k*(side*i*0.16-d*0.097)
		Rib.bone(out,post,post+up*k*0.24,0.078*k,tint)
		out.append(VoxelShape.cube(post+k*(up*0.154+d*0.064),0.081*k,alive,1.27))
		for j: int in [-1,1]:
			var joint := at+k*(side*i*0.161+d*j*0.093)
			var flex := 0.071*sin(stride+i*j*1.6+2.31*t)
			var tip := joint+k*(-up*(0.209+flex)+d*flex*1.53)
			Rib.bone(out,joint,tip,0.063*k,tint)
			out.append(VoxelShape.cube(tip,0.089*k,alive,0.72))
	Rib.bone(out,at+k*(up*0.241-d*0.09-side*0.18),at+k*(up*0.241-d*0.09+side*0.18),0.081*k,tint)
	if not loose and handle.is_finite() and handle.distance_to(at)<0.91:
		Rib.bone(out,handle,at,0.064*k,COPPER)
	if loose and not launched:
		for i in 4:
			out.append(VoxelShape.cube(at+axis*(i*0.21+0.37),0.071,MOSS,0.68))
	for i in 3:
		var angle := t*6.8+TAU*i/3.0
		out.append(VoxelShape.cube(at+side*cos(angle)*0.32+up*sin(angle)*0.33,0.051,GOLD,1.06))
