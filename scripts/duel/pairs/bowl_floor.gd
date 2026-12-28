extends "res://scripts/duel/pairs/ice_floor.gd"
## The grip lease lasts for the same one grant that pulls the body.
## Normal ice's global slip and extra creature stagger would bypass
## immunity and catch allies at the edge of the bowl.


# Match the live boot counters of the ordinary floor. Both the grip
# lease and the swing integrator consult this same footprint.
func under(f: Fighter) -> Array:
	if f.has_meta(&"even_sole") or preload("res://scripts/duel/pairs/salt_ground.gd").boots(cast, f):
		return []
	return super(f)


func grow(dt: float) -> void:
	super(dt)
	const Salt := preload("res://scripts/duel/pairs/salt_ground.gd")
	var salt_active := cast.is_inside_tree() and cast.get_tree().has_group(Salt.GROUP)
	for k: Vector2i in cells.keys():
		if float(cells[k].t) >= life or (salt_active and Salt.here(cast, place(k))):
			cells.erase(k)


func ride(dt: float) -> void:
	grow(dt)
	for id: int in riders.keys():
		if not cast.swings.has(id) or not is_instance_valid(riders[id]) or under(riders[id]).is_empty():
			_off(id)
	for id: int in cast.swings:
		var f: Fighter = cast.swings[id].f
		if not is_instance_valid(f) or f.has_meta(ON) or under(f).is_empty() or cast.swings[id].well.dry:
			continue
		riders[id] = f
		f.set_meta(ON, cast.cast_id)
		f.mods.accel = float(f.mods.get("accel", 1.0)) * grip
		cast.note("slips", f)


func _off(id: int) -> void:
	var f: Variant = riders.get(id)
	if is_instance_valid(f) and f.get_meta(ON, -1) == cast.cast_id:
		super(id)
	else:
		riders.erase(id)


func let_go() -> void:
	pours.clear()
	super()
