extends "res://scripts/duel/pairs/ice_floor.gd"

var ridden := {}

# Only the first continuous crossing costs traction. Leaving,
# jumping or stepping on a ledge gets it back for good this cast.
func under(f: Fighter) -> Array:
	var id := f.get_instance_id()
	if ridden.has(id) and not riders.has(id):
		return []
	if f.ground_level > 0.0 and not f is Creature:
		var k := key_of(f.torso.global_position)
		if cells.has(k) and f.ground_level > float(cells[k].y) + float(cast.height):
			return []
	return super(f)

func _off(id: int) -> void:
	ridden[id] = true
	super(id)
