extends "res://scripts/duel/pairs/rib_walker.gd"
## A frozen likeness that stands, glides and falls: one solid block, as tall as it is drawn. It is spell matter, not a servant:
## only the one that is raised to stand guard counts among a wizard's summons.
var tall := 2.3
var wide := 0.5


func size_to(high: float, across: float) -> void:
	tall = high
	wide = across


func _height(k: float) -> void:
	growth = k
	shape.size = Vector3(wide, maxf(0.04, k * tall * 0.94), wide)
	shell.position = UP * (shape.size.y * 0.5 + 0.024)


var stands_s := -1.0


## (rib_walker's own step, with this block's own time on its feet)
func step(dt: float) -> bool:
	if dead:
		return false
	var old := float(pair.age) - born
	if old >= (stands_s if stands_s > 0.0 else float(pair.cfg.life_s)):
		retire()
		return false
	if growth < 1.0:
		_height(clampf(old / float(pair.cfg.rise_s), 0.04, 1.0))
		return false
	var under := floor_at(global_position)
	if not under.is_finite():
		retire()
		return false
	if global_position.y - under.y > 0.03:
		move_and_collide(Vector3.DOWN * minf(global_position.y - under.y, dt * 3.6))
	return true


func room_for(cast: Node3D, foot: Vector3) -> bool:
	if not foot.is_finite():
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide + 0.06, tall * 0.92, wide + 0.06)
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, foot + UP * (tall * 0.46 + 0.06))
	q.collision_mask = MASK | VoxelPart.LAYER_BODY
	return cast.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func pass_by(f: Fighter) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			add_collision_exception_with(p)
