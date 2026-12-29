extends RefCounted
## A connected strip of hard floor. Check the actual support, not the
## room name. A vertical intruder can be crossed only at a stone base.
const UP := Vector3.UP
const CLAY := Color("91664b")
const OCHRE := Color("cf9461")
const DARK := Color("443343")
const MINT := Color("83fbd4")
const SKY := Color("5bc3ff")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Ground := preload("res://scripts/duel/pairs/growth.gd")


static func _rock(node: Node) -> bool:
	var prop := SolidPieces.breakable_of(node)
	if prop!=null:
		return not prop.broken and prop.kind in ["stone","rock","marble","brick"]
	if node is RigidBody3D:
		return false
	for key: StringName in [&"surface",&"floor_kind",&"material",&"kind"]:
		if node.has_meta(key) and str(node.get_meta(key)).to_lower() in ["wood","timber","plank","glass","cloth","ice","water","metal"]:
			return false
	var label := String(node.name).to_lower()
	for word: String in ["wood","gallery","bridge","plank","timber","table","ice_","glass"]:
		if word in label:
			return false
	return true


static func foot(c: Node,at: Vector3) -> Vector3:
	if not at.is_finite():
		return Vector3.INF
	var ray := PhysicsRayQueryParameters3D.create(at+UP*0.24,at-UP*3.61,c.MASK)
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.81 or not _rock(hit.collider):
		return Vector3.INF
	return hit.position


static func standing(c: Node,f: Fighter) -> Vector3:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.state in ["rising","down"]:
		return Vector3.INF
	if f is Creature:
		var p: VoxelPart = Ground.lowest(f)
		if not is_instance_valid(p):
			return Vector3.INF
		var spot := foot(c,p.global_position)
		return spot if spot.is_finite() and p.global_position.y-spot.y<=p.half_ext.length()+0.23 else Vector3.INF
	if f.in_air() or not f.on_ground:
		return Vector3.INF
	return foot(c,f.torso.global_position)


static func linked(c: Node,a: Vector3,b: Vector3,quota: int,depth: float) -> bool:
	if not a.is_finite() or not b.is_finite() or absf(a.y-b.y)>0.34:
		return false
	if a.distance_squared_to(b)<0.004:
		return true
	var step := a.direction_to(b)
	var start := a+UP*0.17
	var stop := b+UP*0.17
	var space: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
	for count: int in quota+1:
		var obs := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,stop,c.MASK))
		if obs.is_empty():
			break
		if count>=quota or not _rock(obs.collider):
			return false
		var reverse := space.intersect_ray(PhysicsRayQueryParameters3D.create(stop,obs.position-step*0.057,c.MASK))
		if reverse.is_empty() or reverse.collider!=obs.collider or reverse.position.distance_to(obs.position)>depth:
			return false
		start = reverse.position+step*0.013
	# Some arenas use one shape for the entire floor. Check between
	# contacts so a lip of timber or a missing tile still cuts the line.
	var n := ceili(a.distance_to(b)/0.34)
	for i in range(1,n):
		var at := a.lerp(b,float(i)/n)
		var point := foot(c,at+UP*0.046)
		if not point.is_finite() or absf(point.y-at.y)>0.29:
			return false
	return true


static func loose(c: Node,a: Vector3,r0: float,r1: float,dir: Vector3,width: float,seen: Dictionary) -> void:
	if seen.size()>=16:
		return
	for p: SolidPieces.Piece in c.court.solid.pieces:
		if p.state!=SolidPieces.LOOSE or p.energy or p.mass_kg>4.5 or seen.has(p.id) or absf(p.pos.y-a.y)>0.44:
			continue
		var offset := (p.pos-a).slide(UP)
		var gap := offset.length() if dir.is_zero_approx() else offset.dot(dir)
		if gap<r0-0.15 or gap>r1+0.15 or (not dir.is_zero_approx() and offset.slide(dir).length()>width):
			continue
		var point := foot(c,p.pos)
		if not linked(c,a,point,1,1.37):
			continue
		seen[p.id] = true
		p.vel = (p.vel+UP*1.82+offset.normalized()*0.63).limit_length(3.1)
		c.note("hopped",p.id)
		if seen.size()>=16:
			break


static func track(out: Array,q: Dictionary,t: float,ring: bool) -> void:
	var n := 31 if ring else 13
	for i: int in n:
		var u := float(i)/n
		var axis: Vector3 = q.d.rotated(UP,u*TAU) if ring else q.d
		var side := axis.cross(UP)
		var at: Vector3 = q.a+axis*float(q.now)+UP*0.061
		if not ring:
			at += side*(u-0.5)*float(q.w)*2.0-axis*(u-0.5)*(u-0.5)*0.93
		var h := 0.081+0.073*sin(i*2.83+t*9.61)
		var lip := at+UP*h
		Ink.line(out,at-axis*0.29,lip,0.087,CLAY)
		Ink.line(out,lip,lip+side*0.128,0.062,MINT if i%3 else SKY,1.07)
		if i%2==1:
			out.append(VoxelShape.cube(lip+UP*h*1.22-axis*0.14,0.069,OCHRE,0.16))
		if i%4==0:
			Ink.line(out,lip-axis*0.26,lip-axis*0.49+side*0.16,0.046,SKY,1.02)
