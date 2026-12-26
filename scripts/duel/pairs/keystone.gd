extends "res://scripts/duel/pairs/prop_drive.gd"
## Animation, Earth. Taking a real load-bearing stone is irreversible.
## Countering its flight never glues the old arch back together.
const Art := preload("res://scripts/duel/pairs/keystone_art.gd")
var fallen := []
var laid := []
var cracks := []


func release_look() -> Dictionary:
	return {"chunks": Art.STONE, "sparks": [Art.GOLD, Art.DUST], "shape": "block", "light": Art.GOLD}


func start() -> void:
	super()
	if prop.is_empty():
		return
	cue("rock_roll", prop.at)
	note("breach", prop.at)
	splash(prop.at, UP, 19, 2.31, 0.104, Art.STONE)


func _busy_payload() -> bool:
	return not fallen.is_empty() or not cracks.is_empty()


func _flight() -> Callable:
	return Art.flying


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": Art.STONE, "climb_s": 0.15, "burn_s": 0.17, "linger_s": 0.66, "top": 0.61,
		"size": 0.081, "fill": 0.16, "run_m": 0.19}


func _payload(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	# The protruding corner tips the struck limb upwards. Use the
	# contact point for torque and debit this impulse to the same cap.
	var spare := left_for(f)
	var j := minf(spare, budget * float(cfg.lift_k) * k) * clampf(float(home.room.yields(f)), 0.0, 1.0)
	if not p.freeze and j > 0.05 and not Knockback.guarded(f):
		var arm := (at - p.global_position).limit_length(0.29)
		p.apply_impulse((UP + d.slide(UP) * 0.42).normalized() * j, arm)
		_given[f.get_instance_id()] = budget - spare + j
		note("tipped", p.part_name)
	if spec.form == "wall":
		_break(at, -d)


func _break(at: Vector3, way: Vector3) -> void:
	splash(at, way, 17, 2.85, 0.092, Art.STONE)
	cracks.append({"at": at, "t": age})
	cue("stone_burst", at)
	# Every delivery extracts just ONE support. The whole spell has
	# one allowance of reusable rubble, even on repeated charges.
	if told.has("gravel"):
		return
	var edge := flat_aim()
	var cap := mini(int(cfg.gravel_n), maxi(0, Breakable.CAP - Breakable.pieces.size() - court.solid.pieces.size()))
	for i in cap:
		var dir := edge.rotated(UP, TAU * i / cap + 0.42)
		var m := float(cfg.rock_m) * (0.86 + rnd(i, 19) * 0.24)
		var start := at + UP * 0.16 + way * 0.17 + dir * 0.21
		var p := court.solid.spawn({"cast": cast_id, "school": "earth", "mat": "stone_chunk", "cls": "stone",
			"mass_kg": float(cfg.rock_kg), "size_m": m, "kind": "blunt", "can_sever": false, "pos": start,
			"vel": dir * (0.97 + 0.38 * rnd(i, 26)) + UP * 0.42, "clash": false,
			"cubes": [VoxelShape.cube(Vector3.ZERO, m, Art.STONE[i % 3], 0.0),
				VoxelShape.cube(UP * m * 0.43 + Vector3.LEFT * m * 0.21, m * 0.68, Art.DUST, 0.0)]})
		if p == null:
			break
		p.state = SolidPieces.LOOSE
		p.hits = p.bounces + 1
		p.set_meta(&"unique_pair", self)
		fallen.append({"piece": p, "at": p.pos, "until": age + float(cfg.rock_s)})
	note("gravel", fallen.size())


func _advance(_dt: float) -> void:
	cracks = cracks.filter(func(x): return age - float(x.t) < 0.27)
	for stone: Dictionary in fallen.duplicate():
		var p: SolidPieces.Piece = stone.piece
		stone.at = p.pos
		if p.state == SolidPieces.GONE or age >= float(stone.until):
			p.state = SolidPieces.GONE
			fallen.erase(stone)
			laid.erase(stone)
		elif p.state == SolidPieces.REST and not laid.has(stone):
			laid.append(stone)
			note("ammo", stone.at)
		elif p.state != SolidPieces.REST:
			laid.erase(stone)


## Shared atomic handoff used by Quarry and Throughshot. A piece cannot
## supply both spells even during the frame when it leaves the floor.
func take_cleaver_back(stone: Dictionary) -> bool:
	if not laid.has(stone) or stone.piece.state != SolidPieces.REST:
		return false
	stone.piece.state = SolidPieces.GONE
	fallen.erase(stone)
	laid.erase(stone)
	note("claimed", stone.at)
	return true


func gust(at: Vector3, radius: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= radius + p.radius:
			p.state = SolidPieces.GONE
			_break(p.pos, UP)
			note("blown_off", p.pos)
	for stone: Dictionary in fallen:
		var p: SolidPieces.Piece = stone.piece
		if p.state in [SolidPieces.LOOSE, SolidPieces.REST] and p.pos.distance_to(at) <= radius + p.radius:
			var dir := (p.pos - at).slide(UP).normalized()
			if dir.is_zero_approx():
				dir = flat_aim().cross(UP)
			p.ground = false
			p.vel = dir * float(cfg.gust_mps) + UP * 1.3
			p.state = SolidPieces.LOOSE
			laid.erase(stone)
			note("scattered", p.pos)


func _drop_payload() -> void:
	for stone: Dictionary in fallen:
		stone.piece.state = SolidPieces.GONE
	fallen.clear()
	laid.clear()
	cracks.clear()


func paint(out: Array) -> void:
	if not prop.is_empty():
		Art.paint(self, out)
