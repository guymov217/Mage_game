extends "res://scripts/duel/pairs/woken_club.gd"
## The suspended chair and the spent return share one collision hull.
## Only the chair able to stalk a target uses a summon seat.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const PEARL := Color("e8d7ff")
const VIOLET := Color("8763d0")
var stalk := false
var releasing := false
var harmless := false
var floor_y := 0.0
var leave_y := 0.0
var hover_y := 0.0
var still_s := 0.0
var prepared := false
var silenced := false
var next_drop := 0.0
var reserved := 0.0


func load_prop(c: Node3D,item: Dictionary,at: Vector3,walking: bool) -> void:
	stalk = walking
	if walking:
		wake(c,item,at)
	else:
		pair = c
		origin_id = int(item.id)
		material = item.kind
		kg = float(item.kg)
		weight = float(item.k)
		size_m = 0.78+weight*0.22
		hp = float(c.cfg.tool_hp)
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.44,0.49,0.36)*size_m
		var col := CollisionShape3D.new()
		col.shape = shape
		add_child(col)
		collision_layer = VoxelPart.LAYER_WORLD
		collision_mask = MASK|VoxelPart.LAYER_BODY
		c.court.add_child(self)
		global_position = at
		axis = c.flat_aim()
		side = axis.cross(UP)
		c.court.solid.contacted.connect(_hit)
	for p: VoxelPart in c.source.parts:
		if is_instance_valid(p):
			add_collision_exception_with(p)
	floor_y = at.y
	hover_y = at.y+float(c.cfg.ceiling_m)
	finish_at = c.age+float(c.cfg.hunt_s)
	if c.spec.form=="raise":
		finish_at += 0.73


func retire() -> void:
	if stalk:
		super()
		return
	if dead:
		return
	dead = true
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(pair) and not pair.retired and is_inside_tree():
		pair.splash(global_position,UP,11,2.22,0.071,[OAK,COPPER,PEARL],0.43)
		pair.cue("rock_knock",global_position)
	queue_free()


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or pair.retired or contact.get("collider")!=self or p.ward_hit or not contact.get("first",false) or p.cast==pair.cast_id:
		return
	if p.school=="gravity":
		release_early(true)
	elif p.school=="necromancy":
		pair.note("unbound",origin_id)
		retire()
	else:
		super(p,contact)


func release_early(weak: bool) -> void:
	if dead:
		return
	if releasing:
		# A real Gravity touch still softens a descending prop.
		# Do not move its committed column or reset its fall distance.
		silenced = silenced or weak
		return
	releasing = true
	silenced = weak
	leave_y = global_position.y
	velocity = Vector3.DOWN*0.34
	pair.note("drop_at",global_position)
	pair.cue("rock_knock",global_position)


func _fall_step(dt: float) -> void:
	velocity.y = maxf(-12.0,velocity.y-9.81*dt)
	var hit := move_and_collide(velocity*dt)
	if hit!=null:
		var p := hit.get_collider() as VoxelPart
		if not harmless and is_instance_valid(p) and is_instance_valid(p.fighter) and pair.eligible(p.fighter) and _clear(p.global_position):
			pair.crash(self,p.fighter,p,hit.get_position(),maxf(0.0,leave_y-global_position.y))
		pair.note("landed_prop",origin_id)
		retire()
	elif global_position.y<floor_y-7.0:
		retire()


func _station(dt: float,goal: Vector3) -> bool:
	var a := global_position
	var k := Tuning.f("combo.ceiling_prop.speed")
	var travel := (goal-a).limit_length(k*dt)
	if travel.length_squared()<0.000001:
		return true
	var hit := move_and_collide(travel)
	stride += global_position.distance_to(a)*6.65
	if hit==null:
		return global_position.distance_to(goal)<0.055
	if hit.get_normal().y< -0.62 and travel.y>0.0:
		hover_y = global_position.y
		return true
	return false


func carry(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pair.source) or not pair.source.alive:
		retire()
		return
	if releasing:
		_fall_step(dt)
		return
	if pair.age>=finish_at:
		harmless = true
		release_early(false)
		return
	if not prepared:
		var above := global_position
		above.y = hover_y
		prepared = _station(dt,above)
		if not prepared:
			return
		pair.note("high",origin_id)
	if not is_instance_valid(foe):
		return
	if not pair.eligible(foe) or not is_instance_valid(foe.torso):
		harmless = true
		release_early(false)
		return
	var mid := foe.torso.global_position
	if not _clear(mid):
		still_s = 0.0
		return
	var point := Vector3(mid.x,hover_y,mid.z)
	if not stalk:
		# The second, falling pass has a fixed horizontal address.
		point = target
		point.y = hover_y
	if not _station(dt,point):
		still_s = 0.0
		return
	if stalk and foe.torso.linear_velocity.slide(UP).length()>Tuning.f("combo.ceiling_prop.still_speed"):
		still_s = 0.0
		return
	still_s += dt
	if still_s>=Tuning.f("combo.ceiling_prop.wait_s") and pair.age>=next_drop:
		release_early(false)


func paint(out: Array,t: float) -> void:
	if dead:
		return
	var a := global_position
	var tint := STEEL if material in ["iron","bronze"] else OAK
	var up := UP.rotated(side,PI if not releasing else PI*clampf(1.0-(leave_y-a.y)*0.63,0.0,1.0))
	var d := side.cross(up).normalized()
	for i in range(-2,3):
		var p: Vector3 = a+side*i*0.08
		Ink.line(out,p-d*0.15,p+d*0.15,0.094,tint if i else COPPER,0.37)
	for i: int in [-1,1]:
		var p: Vector3 = a+side*i*0.173-d*0.138
		var top: Vector3 = p+up*0.30
		Ink.line(out,p,top,0.067,tint,0.36)
		Ink.line(out,top,top-side*i*0.184,0.081,PEARL,1.08)
		for j: int in [0,1]:
			var foot: Vector3 = p+d*j*0.27
			var angle := sin(stride+float(i)+float(j)*PI)
			var toe: Vector3 = foot-up*(0.20+0.044*angle)+d*angle*0.055
			Ink.line(out,foot,toe,0.069,tint,0.44)
			out.append(VoxelShape.cube(toe,0.081,PEARL,1.13))
	for i in 11:
		var point := a+Vector3.RIGHT.rotated(UP,i*TAU/11.0+t*2.1)*0.34
		out.append(VoxelShape.cube(point,0.061,GOLD if still_s>0.0 else PEARL,0.86))
	if releasing:
		for i: int in [-1,1]:
			var tip: Vector3 = a+side*i*0.22
			Ink.line(out,tip,tip+UP*0.39,0.066,VIOLET,0.9)
