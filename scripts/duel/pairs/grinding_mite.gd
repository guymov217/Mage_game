extends CharacterBody3D
## Every shell occupies a real summon slot and a small hittable hull.
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
var pair: Node3D
var dead := false


func hatch(c: Node3D,at: Vector3,queen := false) -> bool:
	if not at.is_finite() or not Slots.enough(c):
		return false
	pair = c
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.21,0.17,0.21)*(2.27 if queen else 1.0)
	hull.shape = box
	add_child(hull)
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = 0
	set_meta(&"raised_by",c.source.get_instance_id())
	c.court.add_child(self)
	global_position = at
	if c.duel==null:
		c.home.room.d.projectiles.register_summon(self)
	c.court.solid.contacted.connect(_contact)
	return true


func _contact(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if not dead and is_instance_valid(pair) and not pair.retired and hit.get("first",false) and hit.get("collider")==self and not p.ward_hit and p.caster!=pair.source:
		retire()


func retire() -> void:
	if dead:
		return
	dead = true
	collision_layer = 0
	if has_meta(&"raised_by"):
		remove_meta(&"raised_by")
	queue_free()
