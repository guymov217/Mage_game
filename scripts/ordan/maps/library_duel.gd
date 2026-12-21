extends Courtyard
## A real duel in the Great Library. The hall owns its scenery and hazards.
## Only this parent owns the duel simulation, camera, casters and HUD.
var hall: GreatLibrary


func build(headless_: bool) -> void:
	_stage_duel(headless_)
	name = "LibraryDuel"
	hall = GreatLibrary.new()
	hall.trial_room = trial_room
	hall.seats = group_size
	hall.open_arena = open_arena
	add_child(hall)
	hall.build(headless_, false)
	spawns = hall.spawns
	cam = hall.cam
	floor_body = hall.floor_body
	asset = hall.asset
	structure = hall.structure
	ward = hall.ward
	fountain = hall.cistern
	water = hall.water
	columns = hall.cases
	low_walls = hall.tables
	screens = hall.props
	# Keep the chips, holes and falling cover authoritative on a dedicated
	# server too. Warm the same models as the rendered hall before combat.
	for b: Breakable in hall.props:
		b.solid_rubble = true
		if headless and GreatLibrary.warm_chunks:
			Breakable.warm(b.model, true)
	if not headless:
		_on_ground_layer(floor_body)
		structure.draw.add_layer_to_cells(ids("floor"), Fx.GROUND_LAYER)
	sound = SoundDirector.attach(self)


func party_spawns(count: int) -> void:
	assert(count == hall.seats)
	hall.place_spawns()


## The upper galleries and the racks behind the parapet are dressing.
## Sample only the nave so a damaged outer wall cannot admit a player
## behind the library, and preserve return options along both side lanes.
func _return_bounds() -> Rect2:
	var half := Vector2(0.5 * Tuning.f("lib.size_x_m"), Tuning.f("lib.nave_half_z_m"))
	return Rect2(-half, 2.0 * half)


func safe_return(point: Vector3) -> bool:
	var margin := Tuning.f("open.return_margin_m")
	return _return_bounds().grow(-margin).has_point(Vector2(point.x, point.z)) \
		and (trial_room or point.length() > Tuning.f("lib.cistern_r_m") + margin) and super.safe_return(point)


func spawn_duelists(room_looks: Array = []) -> void:
	super.spawn_duelists(room_looks)
	hall.light_duelists(wizards)
