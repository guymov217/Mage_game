extends Node3D
## Finite water on horizontal surfaces in a unique-pair room. Plain
## Water makes a wet floor for the next spell. No extra hit or control.
## The hand takes the patch OUT, including the time left on it.
const Zone := preload("res://scripts/duel/pairs/floor_zone.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const SEA := [Color("15538f"), Color("236bad"), Color("338ed2"), Color("86e6ff")]
var pools: Array[Dictionary] = []
var cfg: Dictionary
var vox: VoxelShape
var age := 0.0


func _ready() -> void:
	cfg = Tuning.value("lab.lift_water")
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)
	set_process(false)


func ground(at: Vector3, reach: float) -> Vector3:
	if not at.is_finite():
		return Vector3.INF
	var ray := PhysicsRayQueryParameters3D.create(at + UP * 0.14, at - UP * reach, MASK)
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.8:
		return Vector3.INF
	return hit.position


func sees(a: Vector3, b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var ray := PhysicsRayQueryParameters3D.create(a, b, MASK)
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func splash_at(at: Vector3) -> void:
	lay(at, float(cfg.floor_r_m), float(cfg.pool_s))


func lay(at: Vector3, radius: float, seconds: float, carried := {}) -> Dictionary:
	return _lay(at, minf(radius, float(cfg.flat_m)), seconds, carried)


## A rolled water double pours its own tuned footprint. Its tint and
## lifetime still belong to a single entry in the room's shared pool.
func lay_flood(at: Vector3, radius: float, seconds: float) -> Dictionary:
	var flood: Dictionary = Tuning.value("lab.rolled_flood")
	return _lay(at, minf(radius, float(flood.pool_m)), seconds, {})


func _lay(at: Vector3, radius: float, seconds: float, carried: Dictionary) -> Dictionary:
	var floor_ := ground(at, float(cfg.floor_step_m))
	if not floor_.is_finite() or seconds <= 0.0 or radius <= 0.0:
		return {}
	var zone := Zone.new(self, 6.0)
	var r := radius
	preload("res://scripts/duel/pairs/salt_ground.gd").fresh(self, floor_, r)
	zone.pour(floor_, r)
	var s := {"at": floor_, "zone": zone, "r": r, "left": seconds, "charge": float(carried.get("charge", 0.0)),
		"chill": float(carried.get("chill", 0.0)), "grip": float(carried.get("grip", cfg.grip_k))}
	while pools.size() >= int(cfg.pool_max):
		pools.pop_front()
	pools.append(s)
	set_process(vox != null)
	return s


func _covers(at: Vector3, spot: Vector3, r: float) -> bool:
	return absf(at.y - spot.y) <= 0.45 and (at - spot).slide(UP).length() <= r and sees(spot + UP * 0.14, at + UP * 0.14)


func wet_at(at: Vector3) -> bool:
	if preload("res://scripts/duel/pairs/salt_ground.gd").here(self, at):
		return false
	for s: Dictionary in pools:
		if _covers(at, s.at, s.r):
			return true
	return false


func contact(school: String, at: Vector3, r: float) -> void:
	if school not in ["fire", "ice", "lightning"] or pools.is_empty():
		return
	for s: Dictionary in pools.duplicate():
		if not _covers(at, s.at, float(s.r) + r * 0.5):
			continue
		match school:
			"fire": pools.erase(s)
			"ice":
				if not preload("res://scripts/duel/pairs/liquid_delay.gd").holds(self, at):
					s.chill = 0.55
			"lightning": s.charge = 0.7


## The old Water rune releases its original slipperiness exactly once,
## through its own cleanup. A Torrent pool loses both its contact and art.
func take(from: Vector3, reach: float) -> Dictionary:
	var court: Node = get_parent().court
	var chosen := {}
	var owner_: Node
	var high := UP * 0.18
	for s: Dictionary in pools:
		var d := from.distance_to(s.at)
		if d <= reach and sees(from + high, s.at + high):
			chosen = s
			reach = d
	for child in court.get_children():
		if child is RuneTrap and child.school == "water" and not child._puddle.is_empty():
			var d := from.distance_to(child.global_position)
			if d <= reach and sees(from + high, child.global_position + high):
				chosen = child._puddle
				owner_ = child
				reach = d
	var spells := court.get_node_or_null("DuelSpells")
	if spells != null:
		for child in spells.get_children():
			if not child is Mix or child.kind not in ["torrent", "move_pool"]:
				continue
			for patch: Dictionary in child.active:
				var d := from.distance_to(patch.at)
				if patch.shape == "pool" and float(patch.until) > child.age and d <= reach and sees(from + high, patch.at + high):
					chosen = patch
					owner_ = child
					reach = d
	if chosen.is_empty():
		return {}
	if owner_ is RuneTrap:
		var grip := float(owner_.row.params.get("puddle_friction", cfg.grip_k))
		var data := {"at": owner_.global_position, "r": owner_.R, "left": float(chosen.T) - float(chosen.t), "charge": 0.0, "chill": 0.0, "grip": grip}
		owner_._puddle_end()
		return data
	if owner_ is Mix:
		owner_.active.erase(chosen)
		if is_instance_valid(chosen.get("look")):
			chosen.look.queue_free()
		return {"at": chosen.at, "r": chosen.radius, "left": float(chosen.until) - owner_.age, "charge": 0.0, "chill": 0.0, "grip": float(cfg.grip_k)}
	pools.erase(chosen)
	chosen.erase("zone")
	return chosen


func _physics_process(dt: float) -> void:
	if pools.is_empty():
		return
	age += dt
	for s: Dictionary in pools.duplicate():
		s.left -= dt
		if float(s.left) <= 0.0:
			pools.erase(s)
		elif vox != null:
			s.zone.grow(dt)


func _process(_dt: float) -> void:
	var out := []
	for s: Dictionary in pools:
		var zone: Zone = s.zone
		for key: Vector2i in zone.cells:
			var p := zone.place(key)
			if preload("res://scripts/duel/pairs/salt_ground.gd").here(self, p):
				continue
			var n := int(zone.cells[key].n)
			var ripple := sin(age * 4.0 - (p - s.at as Vector3).length() * 10.0)
			var col: Color = SEA[3 if ripple > 0.93 else n % 3]
			if s.has("ord_tint"):
				col = col.lerp(s.ord_tint,0.43+0.13*ripple)
			if float(s.chill) > 0.0:
				col = col.lightened(0.45)
			out.append(VoxelShape.cube(p - UP * (0.082 - 0.012 * ripple), Zone.CELL * 1.04, col, 0.08, 1.0, 1.0))
			if float(s.charge) > 0.0 and (n + floori(age * 11.0)) % 15 == 0:
				out.append(VoxelShape.cube(p + UP * 0.1, 0.068, Color("ffe690"), 1.7))
	vox.set_cubes(out)
	if pools.is_empty():
		set_process(false)
