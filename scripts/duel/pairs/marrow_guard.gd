extends "res://scripts/duel/pairs/rib_walker.gd"
## The body is the cover. Feet, rising hands and an attached slug
## have separate world positions and share one real summon slot.
const Anatomy := preload("res://scripts/duel/pairs/rib_walker_art.gd")
var quarry: Fighter
var grip_part: VoxelPart
var anchor := Vector3.INF
var lead := {}
var chain: Node
var used_hand := false
var release_at := INF
var shot := false


func pursue(point: Vector3, dt: float, speed: float, reach: float) -> bool:
	var toward := (point-global_position).slide(UP)
	if toward.length_squared() > 0.0001:
		face = toward.normalized()
	var chest := global_position+UP*1.07
	if chest.distance_to(point) <= reach and clear_to(point):
		return true
	if toward.length() <= 0.08:
		return false
	# Banking round a corner is allowed. The frame never passes through
	# a wall, crosses a pit or grabs through the far face of cover.
	for turn: float in [0.0, 0.97, -0.97]:
		var d := face.rotated(UP,turn)*minf(speed*dt,toward.length())
		var foot := floor_at(global_position+d+0.24*d.normalized())
		if not foot.is_finite() or absf(foot.y-global_position.y)>0.16:
			continue
		if test_move(global_transform,d):
			continue
		move_and_collide(d)
		stride += d.length()*5.8
		break
	return false


func pose(out: Array, clock: float, role: int) -> PackedVector3Array:
	# The expanded necromancy rig accepts a Role and supplies the exact
	# wrist pair. The original walker has the same landmarks but no return.
	var rig: Script = Anatomy
	var draw: Callable = Anatomy.body
	if rig.get_script_constant_map().has("Role"):
		return draw.call(out,self,clock,role)
	draw.call(out,self,clock,false)
	var arm := global_position + UP*1.1*growth + face*(0.51+0.45*curl)*growth
	var spread := face.cross(UP)*(0.66-0.49*curl)*growth
	return PackedVector3Array([arm-spread,arm+spread])
