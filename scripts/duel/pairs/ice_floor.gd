extends "res://scripts/duel/pairs/floor_zone.gd"
## FLOOR ICE. The same cells as any floor matter, and slippery: whoever stands on it, its maker too, can neither start nor stop. A push
## sends him gliding. Fire melts it, a heavy blow breaks it, dirt and wind-blown grit change nothing. Its owner calls ride() each step and
## let_go() when it leaves the tree.
const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const ON := &"pair_ice"              # which ice he is on: two sheets one over the other are no more slippery than one
var grip := 0.1
var life := 5.0
var riders := {}                     # id -> body


func pour(at: Vector3, r: float) -> void:
	if preload("res://scripts/duel/pairs/liquid_delay.gd").holds(cast, at):
		return
	if not preload("res://scripts/duel/pairs/salt_ground.gd").here(cast, at):
		super(at, r)


func _reach(k: Vector2i) -> void:
	super(k)
	if cells.has(k) and (preload("res://scripts/duel/pairs/salt_ground.gd").here(cast, place(k)) or preload("res://scripts/duel/pairs/liquid_delay.gd").holds(cast, place(k))):
		cells.erase(k)


func under(f: Fighter) -> Array:
	if is_instance_valid(f) and f.has_meta(&"stone_soles"):
		return []
	return super(f)


func ride(dt: float) -> void:
	grow(dt)
	for k: Vector2i in cells.keys():
		if preload("res://scripts/duel/pairs/salt_ground.gd").here(cast, place(k)) or float(cells[k].t) > life * (0.8 + 0.35 * float(int(cells[k].n) % 97) / 97.0):
			cells.erase(k)
	for f: Fighter in cast.Growth.bodies():
		var id := f.get_instance_id()
		var on: bool = f.alive and is_instance_valid(f.torso) and not f.has_meta(&"even_sole") and not f.in_air() and not under(f).is_empty() and not preload("res://scripts/duel/pairs/salt_ground.gd").boots(cast, f)
		if on and not riders.has(id) and not f.has_meta(ON):
			riders[id] = f
			f.set_meta(ON, cast.cast_id)
			f.mods.accel = float(f.mods.get("accel", 1.0)) * grip
			cast.note("slips", f)
			if f is Creature:        # (a beast has no soles to slip on: it loses its stride and goes on the way it was going)
				var k: float = cast.home.room.yields(f)
				f.stagger = maxf(f.stagger, float(cast.cfg.slip_s) * cast.home.room.dazes(f))
				f.torso.apply_central_impulse(f.torso.linear_velocity.slide(UP).limit_length(1.5) * f.torso.mass * k)
		elif not on and riders.has(id):
			_off(id)


func _off(id: int) -> void:
	var f: Variant = riders[id]
	riders.erase(id)
	if is_instance_valid(f):
		f.remove_meta(ON)
		f.mods.accel = float(f.mods.accel) / grip


func let_go() -> void:
	for id: int in riders.keys():
		_off(id)
	cells.clear()


func melt(at: Vector3, r: float) -> bool:
	var hit := around(at, r)
	for k: Vector2i in hit:
		cells.erase(k)
	return not hit.is_empty()


## Thick glass flush with the floor: big pale plates, white cracks between them, one bright edge where it is still running out.
func paint(out: Array) -> void:
	for k: Vector2i in cells:
		var c: Dictionary = cells[k]
		var n := int(c.n)
		var t := float(c.t)
		var plate := (floori(k.x / 3.0) * 7 + floori(k.y / 3.0) * 13) & 3
		var seam := posmod(k.x, 3) == 0 and n % 5 < 3 or posmod(k.y, 3) == 0 and n % 5 > 2
		var up := minf(1.0, t * 9.0) * clampf((life * 1.1 - t) * 2.0, 0.0, 1.0)
		var tint: Color = Color("f2fdff") if seam or t < 0.12 else (Ice.ICE[plate] as Color).lerp(Color("dff6fc"), 0.35)
		out.append(VoxelShape.cube(place(k) + UP * (-0.075 + 0.012 * plate), CELL * 1.03 * up, tint, 0.0, 1.0, 1.0))
