extends CharacterBody3D
## Both paper birds have a real hittable hull and an ordinary summon slot.
## The gull patrols a projected line. The crane needs open sky for the dive.
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const SOLID := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const WHITE := Color("f8fff6")
const GREY := Color("93b4c9")
const MINT := Color("71efcc")
const OCHRE := Color("f9b963")
const UMBER := Color("89412d")
const RUST := Color("c56738")
const INK := Color("233043")
var pair: Node3D
var crane := false
var small := false
var dead := false
var health := 0.0
var until := 0.0
var ready_at := 0.0
var prey := 0
var origin := Vector3.ZERO
var face := Vector3.FORWARD
var axis := Vector3.FORWARD
var heading := Vector3.FORWARD
var destination := Vector3.INF
var mode := "climb"
var route := {}
var attempts := 0
var taken := false
var hold := {}
var trail := []
var next_trace := 0.0


func rise(c: Node3D,at: Vector3,d: Vector3,life: float,single: int,tiny: bool) -> bool:
	if c.retired or not at.is_finite() or not Slots.enough(c):
		return false
	var ball := SphereShape3D.new()
	ball.radius = 0.157 if tiny else 0.208
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY,at)
	query.collision_mask = SOLID
	if not c.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		c.note("enclosed",at)
		return false
	var shell := CollisionShape3D.new()
	shell.shape = ball
	add_child(shell)
	pair = c
	crane = c.spec.subject=="beasts"
	small = tiny
	prey = single
	health = float(c.cfg.hp)*(1.0 if crane else Tuning.f("combo.payload_share"))*(0.7 if small else 1.0)
	face = d.slide(UP).normalized()
	if face.is_zero_approx():
		face = c.flat_aim()
	axis = face
	heading = face
	until = float(c.age)+life
	ready_at = float(c.age)+float(c.cfg.tell_s)
	origin = at
	hold = {"items":[],"guard":self,"dir":face,"at":at}
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = SOLID
	set_meta(&"raised_by",c.source.get_instance_id())
	c.court.add_child(self)
	global_position = at
	if c.duel==null:
		c.home.room.d.projectiles.register_summon(self)
	c.court.solid.contacted.connect(_contact)
	c.birds.append(self)
	c.note("bird",get_instance_id())
	return true


func _contact(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if dead or hit.get("collider")!=self or not hit.get("first",false) or p.caster==pair.source or p.ward_hit:
		return
	if p.school=="psychic":
		retire("scared")
		return
	var exposed := 1.62 if mode=="climb" and attempts>0 else 1.0
	health -= clampf(p.mass_kg*float(hit.get("speed",p.vel.length()))*0.24*exposed,0.27,3.75)
	if health<=0.0:
		retire("slain")


func retire(reason := "evicted") -> void:
	if dead:
		return
	dead = true
	collision_layer = 0
	collision_mask = 0
	if has_meta(&"raised_by"):
		remove_meta(&"raised_by")
	if is_instance_valid(pair):
		pair.unload(self)
		pair.birds.erase(self)
		if not pair.retired:
			pair.note(reason,get_instance_id())
	hold.clear()
	queue_free()


func clear(a: Vector3,b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var ray := PhysicsRayQueryParameters3D.create(a,b,SOLID,[get_rid()])
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func floor_at(a: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(a,a-UP*7.0,SOLID,[get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if not hit.is_empty() and hit.normal.y>0.62 else Vector3.INF


func fly(to: Vector3,speed: float,dt: float) -> bool:
	var delta := to-global_position
	if delta.length()<0.005:
		return true
	heading = delta.normalized()
	var flat := heading.slide(UP).normalized()
	if not flat.is_zero_approx():
		face = flat
	if pair.age>=next_trace:
		next_trace = float(pair.age)+0.034
		trail.push_front(global_position)
		if trail.size()>6:
			trail.pop_back()
	var collision := move_and_collide(delta.limit_length(dt*speed))
	if collision!=null:
		pair.note("blocked",collision.get_position())
		return false
	return true


func paint(out: Array,t: float) -> void:
	var at := global_position
	var side := face.cross(UP)
	var top := side.cross(heading).normalized()
	if top.is_zero_approx():
		top = UP
	var diving := mode=="dive"
	var walk := mode=="ground"
	var beat := 0.21 if diving else (0.07 if walk else 0.46+0.35*sin(t*13.8))
	var k := 0.76 if small else 1.0
	var coat := WHITE if crane else RUST
	var shade := GREY if crane else UMBER
	var light := MINT if crane else WHITE
	var head := at+(heading*(0.48 if crane else 0.23)+top*(0.116 if diving else 0.19))*k
	Line.line(out,at-heading*0.25*k,at+heading*0.13*k,k*0.213,coat,0.32)
	if crane:
		var bend := at+(heading*0.1+top*0.237)*k
		Line.line(out,at,bend,0.092*k,WHITE)
		Line.line(out,bend,head,0.099*k,WHITE)
	out.append(VoxelShape.cube(head,0.159*k,coat,0.48))
	Line.line(out,head+heading*0.073*k,head+heading*(0.26 if crane else 0.19)*k,0.057*k,OCHRE,0.86)
	for sign_: float in [-1.0,1.0]:
		var shoulder := at+side*0.11*k*sign_
		var wrist := shoulder+(side*(0.39 if not walk else 0.112)*sign_+top*(beat-0.21)+heading*0.086)*k
		var tip := wrist+(side*(0.41 if crane else 0.29)*sign_+top*(beat-0.51)-heading*(0.39 if diving else 0.12))*k
		if walk:
			tip = wrist-heading*k*0.29
		Line.line(out,shoulder,wrist,0.121*k,coat,0.29)
		Line.line(out,wrist,tip,0.087*k,light,0.81)
		for i in 5:
			var a := wrist.lerp(tip,i*0.19)
			Line.line(out,a,a-heading*(0.22-0.025*i)*k,k*0.072,coat if i%2 else shade,0.37)
		Line.line(out,shoulder,at+(-heading*0.38+side*sign_*0.125)*k,0.086*k,shade,0.17)
		out.append(VoxelShape.cube(head+(side*0.078*sign_+heading*0.026)*k,k*0.049,INK,0.0))
		var foot := at+(side*sign_*0.086-UP*(0.319 if walk else 0.211)-face*(0.237 if crane else 0.08))*k
		if walk:
			foot += face*sign_*sin(t*14.0)*0.091
		Line.line(out,at,foot,0.041*k,OCHRE)
		if not walk and not pair.quiet:
			for j: int in trail.size():
				var trail_at: Vector3 = trail[j]+(tip-at)*(1.0-j*0.068)
				out.append(VoxelShape.cube(trail_at,(0.083-j*0.009)*k,light,0.99))
