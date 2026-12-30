extends "res://scripts/duel/pairs/clutter_walker.gd"
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")


func _enemy(f: Fighter) -> bool:
	return super(f) and Garden.still_opposed(pilot,f)


func seize(who: Fighter) -> void:
	var previous := pilot
	super(who)
	if not dead and previous!=pilot:
		pair.release_clock(self)


func step(dt: float) -> void:
	if not dead and is_instance_valid(pair) and not pair.retired and is_instance_valid(pilot) and pilot.alive and pair.age<minf(finish_at,unbind_at):
		var clock: Dictionary = pair.clocks.get(get_instance_id(),{})
		if not clock.is_empty() and clock.spent and is_instance_valid(foe) and _enemy(foe) and pair.brushes(foe,global_position,reach)!=null:
			jammed = 0.0
			return
	super(dt)
