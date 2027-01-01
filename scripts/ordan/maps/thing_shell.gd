extends Breakable
## The solid of a social map's special thing (map_thing.gd): one box, cylinder or hull. It is an ordinary prop of the world, so
## every spell, beam, blast and flying table finds it by the way it finds any other, and the blow goes over the wire as any
## other's does; but it has no hit points of its own: each blow bites voxels out of the thing where it landed and is told to the
## board (map_things.gd), which decides whether the thing only comes loose or goes off. It stands or it is away (`stand`), and in
## the open arena it stands again: that is why it is never broken.
const GROUP := &"map_thing"

var thing: Node3D


static func make_for(owner_: Node3D, court: Node3D, shape: Shape3D, at: Transform3D, kind_: String) -> Breakable:
	var b: Breakable = new()
	b.set(&"thing", owner_)
	b.has_chunk_model = false
	_outfit(b, court, "", kind_, Vector3.ZERO, 0.0, shape, Vector3.ZERO, [], {}, false, 1.0)
	b.global_transform = at
	b.name = "Thing%s%d" % [String(owner_.get(&"kind")).capitalize().replace(" ", ""), (owner_.get(&"shells") as Array).size()]
	b.add_to_group(GROUP)
	b.set_meta(&"map_thing", owner_)
	return b


func stand(on: bool) -> void:
	collision_layer = VoxelPart.LAYER_WORLD if on else 0


func standing() -> bool:
	return collision_layer != 0


func struck(at: Vector3, J: float, dir: Vector3) -> bool:
	if J < J_MIN or not standing():
		return false
	hit.emit(self, at, J, dir)   # (DuelWorld: the same bite on every guest)
	_show_blow(at, J, dir)
	thing.board.blow(thing, at, J, dir)
	return true


## A guest's: the bite the host says it took. What the thing does then comes with its own row, never from here.
func told(at: Vector3, J: float, dir: Vector3, _gone_: bool, _crowd := 0) -> void:
	_show_blow(at, J, dir)


func _show_blow(at: Vector3, J: float, dir: Vector3) -> void:
	_dust(at, dir, J, 0.5)
	var now := Time.get_ticks_msec() * 0.001
	if now - _last_sound > 0.15:
		_sound(at, String((KINDS.get(kind, KINDS.stone).snd as Array)[0]), clampf(J / 40.0, 0.35, 0.9))
		_last_sound = now
	thing.bite(at, J, dir)


## Burnt or eaten through: that is a blow it cannot take, and no end of its own.
func collapse(at: Vector3, dir: Vector3, _J: float) -> void:
	hp = hp_max
	thing.board.blow(thing, at, float(Tuning.value("party.things").strong_J), dir)


func burn_away(_i: int) -> void:
	pass


func away() -> void:
	pass
