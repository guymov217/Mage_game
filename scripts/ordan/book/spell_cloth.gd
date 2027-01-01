extends Node3D
## A spell's cloth as a thing: what book_paint.gd cuts, and its signs standing up out of their dark seats in the order of the hand.
##   dress(all, size, which, dims, stuff)     all: Paint.cloths(..); which, dims: as in Paint.cut. Its upper left corner lies at the origin
##   begin(whole_s)      the signs stand up, whole after `whole_s` (0.45 at the lectern, 0.25 in battle); lie()   they simply lie there
##   tick(dt) -> Array   moves them; returns which pieces came to lie in this frame (for a sound, a jump of the leaf)
const Paint := preload("res://scripts/ordan/book/book_paint.gd")
static var _made := {}


func dress(all: Array, size: String, which := -1, dims := Vector2i.ZERO, _opts := {}) -> void:
	var node := MeshInstance3D.new()
	var key := "%s %s %d %s" % [all.map(func(c: Dictionary) -> String: return c.key), size, which, dims]
	if not _made.has(key):
		_made[key] = Paint.cut(all, size, which, dims).mesh()
	node.mesh = _made[key]
	node.material_override = VoxelArt.material("cloth@0.25")
	add_child(node)


func begin(_whole_s := 0.45) -> void:
	pass


func lie() -> void:
	pass


func tick(_dt: float) -> Array:
	return []
