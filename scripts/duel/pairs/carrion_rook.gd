extends CharacterBody3D
## A nest is a lease on one real body. Kicking the body moves the nest.
## Consuming it, burning it or removing the summon releases the lease.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Bin := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const NEST := &"ord_carrion_nest"
const SOUL := Color("8bffab")
const WING := [Color("302a41"),Color("524463"),Color("947e80"),Color("e8dac2")]
const UP := Vector3.UP
const SOLID := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE
var pair: Node3D
var nest: VoxelPart
var bound := false
var heel := false
var retired := false
var until := 0.0
var ready_at := 0.0
var prey := 0
var roost := Vector3.ZERO
var face := Vector3.FORWARD
var axis := Vector3.FORWARD
var returning := false
var flying := false
var dives := 0
var health := 0.0
var struck_at := -1.0


func wake(c: Node3D,perch: Vector3,p: VoxelPart,single: int,sleeve: bool) -> bool:
	if not perch.is_finite() or not Bin.enough(c) or c.retired or not is_instance_valid(c.source) or not c.source.alive:
		return false
	var ball := SphereShape3D.new()
	ball.radius = 0.172
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY,perch)
	query.collision_mask = SOLID
	if not c.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return false
	if p!=null:
		if p.has_meta(NEST) or not Hands.position({"part":p}).is_finite():
			return false
		p.set_meta(NEST,self)
		nest = p
		bound = true
	pair = c
	heel = sleeve
	roost = perch
	prey = single
	var hull := CollisionShape3D.new()
	hull.shape = ball
	add_child(hull)
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = SOLID
	set_meta(&"raised_by",pair.source.get_instance_id())
	pair.court.add_child(self)
	global_position = perch
	if pair.duel==null:
		pair.home.room.d.projectiles.register_summon(self)
	pair.court.solid.contacted.connect(_contact)
	face = pair.flat_aim()
	axis = face
	health = float(pair.cfg.bird_hp)
	until = float(pair.age)+(float(pair.cfg.nest_s) if bound else float(pair.cfg.wild_s))
	ready_at = float(pair.age)+float(pair.cfg.wind_s)
	if heel:
		until = float(pair.age)+float(pair.coat)+1.17
	pair.note("bird",get_instance_id())
	if bound:
		pair.note("nest",p)
	pair.cue("bone_click",perch)
	return true


func _contact(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or hit.get("collider")!=self or not hit.get("first",false) or p.caster==pair.source:
		return
	if p.school in ["life","psychic"]:
		retire("dust" if p.school=="life" else "scared")
		return
	health -= clampf(float(p.mass_kg)*float(hit.get("speed",p.vel.length()))*0.27,0.35,3.3)
	if health<=0.0:
		retire("slain")


func retire(why := "evicted") -> void:
	if retired:
		return
	retired = true
	collision_layer = 0
	collision_mask = 0
	if has_meta(&"raised_by"):
		remove_meta(&"raised_by")
	if is_instance_valid(nest) and nest.get_meta(NEST,0)==self:
		nest.remove_meta(NEST)
	if is_instance_valid(pair):
		pair.birds.erase(self)
		if not pair.retired:
			pair.note(why,get_instance_id())
	queue_free()


func clear_to(point: Vector3) -> bool:
	if point.is_equal_approx(global_position):
		return true
	var ray := PhysicsRayQueryParameters3D.create(global_position,point,SOLID,[get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _pick() -> Dictionary:
	var best := Tuning.f("combo.carrion.guard_m") if bound else float(pair.cfg.hunt_m)
	var choice := {}
	for f: Fighter in pair.others():
		if not pair._live_foe(f) or (prey!=0 and f.get_instance_id()!=prey) or pair.left_for(f)<0.11:
			continue
		var gap := roost.distance_to(f.torso.global_position)
		if gap>=best:
			continue
		var p: VoxelPart
		if f is Creature:
			p = pair.brushes(f,global_position,float(pair.cfg.hunt_m))
		else:
			var parts := [f.head,f.by_name.get("handR"),f.by_name.get("handL"),f.by_name.get("forearmR"),f.by_name.get("forearmL")]
			for j: int in parts.size():
				var k := (j+int(dives%2!=0))%parts.size()
				if is_instance_valid(parts[k]) and not parts[k].severed and not parts[k].missing and clear_to(parts[k].global_position):
					p = parts[k]
					break
		if p==null or not clear_to(p.global_position):
			continue
		var point := p.to_global(p.to_local(global_position).clamp(-p.half_ext,p.half_ext))
		best = gap
		choice = {"p":p,"f":f,"at":point}
	return choice


func _fly(to: Vector3,dt: float) -> void:
	var delta := to-global_position
	if delta.length()<0.039:
		return
	axis = delta.normalized()
	var horizontal := axis.slide(UP).normalized()
	if not horizontal.is_zero_approx():
		face = horizontal
	flying = true
	var step := delta.limit_length(dt*float(pair.cfg.dive_mps))
	var hit := move_and_collide(step)
	if hit!=null:
		move_and_collide(hit.get_remainder().slide(hit.get_normal()))


func advance(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pair.source) or not pair.source.alive or pair.age>=until:
		retire("departed")
		return
	if bound:
		var pos := Hands.position({"part":nest})
		if not pos.is_finite() or Hands.buried(pair,pos) or nest.get_meta(NEST,0)!=self:
			retire("lost_nest")
			return
		roost = pos+UP*0.39
	flying = false
	if heel:
		if pair.coat<=0.0:
			retire("unworn")
			return
		roost = pair.shoulder()
		_fly(roost,dt)
		return
	if returning or pair.age<ready_at:
		_fly(roost,dt)
		if global_position.distance_to(roost)<0.12:
			if returning:
				pair.note("perched",dives)
			returning = false
			flying = false
		return
	var q := _pick()
	if q.is_empty():
		_fly(roost,dt)
		return
	var gap := global_position.distance_to(q.at)
	if gap>float(pair.cfg.peck_m):
		_fly(q.at,dt)
		return
	axis = global_position.direction_to(q.at)
	if axis.is_zero_approx():
		axis = face
	pair.peck(self,q.f,q.p,q.at)
	if retired:
		return
	struck_at = pair.age
	dives += 1
	if not bound or dives>=int(pair.cfg.dives_n):
		retire("departed")
	else:
		ready_at = float(pair.age)+float(pair.cfg.rest_s)
		returning = true


static func draw(out: Array,at: Vector3,d: Vector3,beak: Vector3,clock: float,spread: bool,size: float) -> void:
	var right := d.cross(UP)
	var wave := sin(17.6*clock)
	for j in range(-3,3):
		out.append(VoxelShape.cube(at+d*j*0.071*size,(0.186+0.066*cos(j))*size,WING[1 if j%2 else 0],0.074))
	var brow := at+(d*0.174+UP*0.138)*size
	out.append(VoxelShape.cube(brow,0.197*size,WING[0],0.081))
	Line.line(out,brow,brow+beak*0.214*size,0.088*size,Hands.IVORY,0.13)
	Line.line(out,brow+beak*0.214*size,brow+(beak*0.247-UP*0.084)*size,0.059*size,Hands.BONE,0.09)
	for s: float in [-1.0,1.0]:
		var x := right*s
		out.append(VoxelShape.cube(brow+(x*0.098+d*0.057+UP*0.027)*size,0.063*size,SOUL,1.27))
		var wing := at+(x*0.127+UP*0.064)*size
		var bank := (x*0.46+UP*(wave*0.32+0.091)) if spread else (x*0.042-d*0.21+UP*0.063)
		var bend := wing+bank*size
		Line.line(out,wing,bend,0.084*size,Hands.BONE,0.041)
		for i in 8:
			var u := (i+1)*0.125
			var joint := wing.lerp(bend,u)
			var barb := -d*(0.19+0.23*u-0.062*(i%3))-UP*(0.072+0.135*u)
			if spread:
				barb += x*u*0.29+UP*(0.23*wave*u)
			else:
				barb *= 0.72
			Line.line(out,joint,joint+barb*size,0.082*size,WING[i%4],0.098)
		var talon := at+(x*0.083-d*0.023-UP*(0.17 if spread else 0.254))*size
		Line.line(out,at,talon,0.048*size,Hands.JOINT,0.1)
		Line.line(out,talon,talon+d*0.102*size,0.049*size,Hands.IVORY,0.12)


func paint(out: Array,clock: float) -> void:
	if retired:
		return
	var stretch := flying or float(pair.age)-struck_at<0.19
	draw(out,global_position,face,axis,clock,stretch,0.81 if heel else 1.0)
	if bound and is_instance_valid(nest):
		var base := nest.global_position
		for j in 7:
			var d := Vector3.RIGHT.rotated(UP,TAU*j/7.0)
			Line.line(out,base+d*0.33,base+d.rotated(UP,1.08)*0.37+UP*(0.053+0.039*(j%2)),0.058,Hands.BONE,0.14)
