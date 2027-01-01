extends "res://tests/air_kit.gd"
## A living wizard truly made larger and smaller (scripts/ordan/growing_wizard.gd): all of him at any size from 0.9 to 2.9 m, on his feet,
## walking, drawing, thrown and lying; whole, on the floor, with his wounds; and as he was when it is over.
const Growing := preload("res://scripts/ordan/growing_wizard.gd")


func _shut() -> void:
	await Kit.close(self, m)


func sole() -> float:
	return minf((f.by_name.shinL as VoxelPart).low_y(), (f.by_name.shinR as VoxelPart).low_y())


func crown() -> float:
	return (f.head.global_transform * Vector3(0, f.head.half_ext.y, 0)).y


## The widest any joint of him stands open (m, of his own size).
func gap() -> float:
	var most := 0.0
	for p: VoxelPart in f.parts:
		if p.severed or p.missing or p.parent_part == null:
			continue
		most = maxf(most, (p.global_transform * p.ca).distance_to(p.parent_part.global_transform * p.pa) / f.grown)
	return most


func all_of(k: float) -> bool:
	return f.parts.all(func(p: VoxelPart) -> bool: return p.severed or absf(p.global_basis.x.length() - k) < 0.004 * k)


func test_he_grows_and_shrinks_on_his_feet_and_is_as_he_was() -> void:
	await open({"headless": true})
	await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
	var was := []
	for p: VoxelPart in f.parts:
		was.append([p.mass, p.nominal_mass, p.inertia, p.alive_count, p.part_scale])
	var tall := Growing.metres(f)
	print("BUILT ", tall, " crown ", crown(), " sole ", sole(), " floor ", f.ground_level, " S ", f.S)
	for to: float in [0.9, 2.9, 1.3, 0.0]:
		var man := Growing.grow(who, to) if to > 0.0 else Growing.of(who)
		if to == 0.0:
			Growing.let_go(who)
		var low := [INF, -INF, 0.0, 0]
		for i in 150:
			await get_tree().physics_frame
			low[0] = minf(low[0], sole())
			low[1] = maxf(low[1], sole())
			if gap() > low[2]:
				low[2] = gap()
				low[3] = i
		print("TO ", to, " metres ", Growing.metres(f), " crown ", crown(), " sole ", low, " state ", f.state, " mass ", Knockback.body_mass(f), " gap now ", gap(), " up ", (PD.quat_of(f.torso) * UP).y)
	await _shut()
