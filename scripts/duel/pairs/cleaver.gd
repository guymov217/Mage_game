extends "res://scripts/duel/pairs/razor.gd"
## Blades then Earth. The edge passes first. Its heavy back follows it into the
## same slit, then falls away as a loose stone the next wizard can throw.
const Flint := preload("res://scripts/duel/pairs/cleaver_art.gd")
var waiting := []                     # back, anchored to the moving cut until impact
var falling := []                     # real chunks not yet in reach
var laid := []                        # available to Quarry / Throughshot, either seat
var _before := {}                     # a single cast cannot both crack and break one bone
var _scattered := false
var _dropped := 0
var _next_drop := 0.0
var _tail := {}                     # a separate visible stone per projectile


func start() -> void:
	court.hits.landed.connect(_knocked)
	super()


func busy() -> bool:
	return super() or not waiting.is_empty() or not falling.is_empty() or not laid.is_empty() or age < _next_drop


func release_look() -> Dictionary:
	return {"chunks": Flint.ROCK, "sparks": [Art.GOLD], "light": Art.GOLD, "shape": "block", "n": 12}


func _drawing() -> Callable:
	var stone := _tail
	return func(t: float, speed: float, turn: float, span: float) -> Array:
		return Flint.flying(t, speed, turn, span, stone.attached)


func _impact_colors() -> Array: return Flint.ROCK


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": Flint.ROCK, "fill": 0.075, "size": 0.059, "climb_s": 0.08,
		"burn_s": 0.1, "linger_s": 0.53, "top": 0.78}


func _prepare(h: HitEvent) -> void:
	# The tuning already steps depth down one class. The stone does the bone
	# work, so the shallow edge itself can neither break nor sever.
	h.can_sever = false
	h.set_meta(&"bone_safe", true)


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	_tail = {"attached": true}
	var n := thrown.size()
	super(at, way, k, turn, speed)
	if thrown.size() > n:
		thrown.back().set_meta(&"spine", _tail)
	if turn == 0.0:
		cue("rock_roll", at)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	_scattered = p.has_meta(&"no_back")
	super(p, hit, k, turn)
	if not _scattered and hit.get("first", false) and not p.ward_hit and not hit.get("curtain", false) and not hit.get("body", false):
		_drop(hit.at, hit.get("normal", UP))
	_scattered = false


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not is_instance_valid(f) or not is_instance_valid(p):
		return
	if spec.form == "nova":
		p = leg(f)
		if p == null:
			return
		at = p.global_position
		way = fan.direction_to(at)
		if not sees(fan, at):
			return
	var free := left_for(f)
	var J := minf(k * budget, free)
	var earth := float(share.get("earth", 0.0))
	var stone := J * earth / maxf(0.001, earth + float(share.get("blades", 0.0)))
	var was := p.fracture
	super(f, p, at, way, (J - stone) / maxf(0.001, budget), turn)
	if left_for(f) >= free or _scattered or stone <= 0.05:
		return
	# Reserve now. A gust can spoil this share, never refund it to a later tooth.
	_given[f.get_instance_id()] = budget - left_for(f) + minf(stone, left_for(f))
	var d := way.normalized() if way.length_squared() > 0.001 else flat_aim()
	var entry := at if f is Creature else _comes_in(p, at, d)
	if not _before.has(p):
		_before[p] = was
	waiting.append({"part": p, "f": f, "local": p.to_local(entry), "way": p.global_basis.inverse() * d,
		"J": stone, "due": age + float(cfg.thud_s), "turn": turn, "last": entry})
	note("edge", p)


func work(dt: float) -> void:
	super(dt)
	for b: Dictionary in waiting.duplicate():
		if not is_instance_valid(b.part) or not is_instance_valid(b.f):
			waiting.erase(b)
			continue
		var p: VoxelPart = b.part
		if p.severed or p.missing or not home.can_hit(b.f):
			waiting.erase(b)
			continue
		var at := p.to_global(b.local)
		if at.distance_to(b.last) > 0.6 or not sees(b.last, at):
			waiting.erase(b)
			_drop(b.last, UP)
			continue
		b.last = at
		if age >= float(b.due):
			waiting.erase(b)
			_thud(b, p, at)
	_tend_chunks()


func _thud(b: Dictionary, p: VoxelPart, at: Vector3) -> void:
	var f: Fighter = b.f
	var way: Vector3 = (p.global_basis * b.way).normalized()
	var J := float(b.J)
	var h := HitEvent.new()
	h.caster_id = source.slot if is_instance_valid(source) else -1
	h.school = "earth"
	h.kind = "blunt"
	h.spell_name = spec.name
	h.point = at
	h.normal = -way
	h.velocity = way * float(cfg.strike_mps)
	h.mass_kg = J / float(cfg.strike_mps)
	h.can_sever = false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"pair", "blades+earth")
	h.set_meta(&"stone_back", cast_id)
	h.set_meta(&"bone_safe", true)     # one explicit, depth-limited check in _knocked
	h.set_meta(&"depth_k", float(cfg.back_depth))
	if not home.room.strike(self, f, h, J) and is_instance_valid(HitQueue.current):
		HitQueue.current.push(h, f, p, J, at, cast_id, way)
	cue("rock_knock", at)
	splash(at, -way, 10, 2.8, 0.047, Flint.ROCK)
	note("thud", p)
	_drop(at, -way)


## Test the living voxels, not just the limb's name. A padded thigh or shoulder
## takes the blunt hit and keeps the bone. Sturdy-arm grace remains Fighter's.
func _knocked(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if int(h.get_meta(&"stone_back", -1)) != cast_id or res.is_empty() or res.get("clot", false) or f is Creature or not f.alive:
		return
	if p.severed or p.missing or p.fractured or p.fracture != int(_before.get(p, -1)):
		return
	if not (p.part_name.begins_with("shin") or p.part_name.begins_with("forearm")):
		note("padded", p)
		return
	var local := p.to_local(h.point)
	for i in p.voxels_within(local, float(cfg.skin_m)):
		if i >= p.bone.size() or p.bone[i] == 0:
			continue
		var was := p.fracture
		var dir := p.global_basis.inverse() * h.velocity.normalized()
		f._fracture(p, local, h.momentum(), res, was + 1, dir)
		if p.fracture > was:
			cue("bone_crack", h.point)
			note("cracked" if was == 0 else "broken", p)
		return
	note("padded", p)


## During the wind-up air can knock the stone off one blade. During the
## follow-through it can still get between the stone and the actual limb.
func gust(at: Vector3, radius: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"no_back") and p.pos.distance_to(at) <= radius and sees(at, p.pos):
			p.set_meta(&"no_back", true)
			var spine: Dictionary = p.get_meta(&"spine", {})
			spine.attached = false
			_scatter(p.pos)
	for b: Dictionary in waiting.duplicate():
		if at.distance_to(b.last) <= radius and sees(at, b.last):
			waiting.erase(b)
			_scatter(b.last)


func _scatter(at: Vector3) -> void:
	splash(at, UP, 16, 4.1, 0.069, Flint.ROCK)
	cue("stone_burst", at)
	note("scattered", at)


func _drop(at: Vector3, out: Vector3) -> void:
	if _dropped >= int(cfg.back_count) or (spec.form != "burst" and _dropped > 0):
		return
	_dropped += 1
	var size := float(cfg.back_size)
	var b := RigidBody3D.new()
	b.mass = float(cfg.back_mass)
	b.collision_layer = VoxelPart.LAYER_DEBRIS
	b.collision_mask = MASK
	b.continuous_cd = true
	b.angular_damp = 2.8
	b.linear_damp = 0.75
	b.set_meta(&"kind", "stone")
	b.set_meta(&"razor_back", cast_id)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.25, 0.8, 0.9) * size
	cs.shape = box
	b.add_child(cs)
	add_child(b)
	b.global_position = at + out * size * 0.69 + UP * size * 0.3
	b.angular_velocity = Vector3(0.4, 0.2, -1.0) * float(cfg.spin)
	b.linear_velocity = out.slide(UP) * 0.32 + UP * 0.42
	if DisplayServer.get_name() != "headless":
		Flint.stone(b, size)
	falling.append({"body": b, "at": b.global_position, "from": age, "end": age + float(cfg.rock_s)})
	_next_drop = age + float(cfg.thud_s)
	note("dropped", _dropped)


func _tend_chunks() -> void:
	for s: Dictionary in falling + laid:
		if not is_instance_valid(s.body):
			falling.erase(s)
			laid.erase(s)
			continue
		var b: RigidBody3D = s.body
		s.at = b.global_position
		if b.has_meta(&"mixed_throw"):
			if laid.has(s):
				laid.erase(s)
				falling.append(s)
			continue
		if retired or age >= float(s.end) or b.global_position.y < -5.0:
			falling.erase(s)
			laid.erase(s)
			b.queue_free()
			continue
		if falling.has(s) and age - float(s.from) >= float(cfg.ready_s) and b.linear_velocity.length_squared() < 0.18:
			falling.erase(s)
			laid.append(s)
			if not b.is_in_group(&"ammo"):
				b.add_to_group(&"ammo")
			note("loose", s.at)


## Both seats can lift a fallen back. Its original body disappears as it is
## handed to the next paid launch, before any further spell can claim it.
func take_cleaver_back(s: Dictionary) -> bool:
	if not laid.has(s) or not is_instance_valid(s.body) or s.body.has_meta(&"mixed_throw") or s.body.is_queued_for_deletion():
		return false
	laid.erase(s)
	if s.body.is_in_group(&"ammo"):
		s.body.remove_from_group(&"ammo")
	s.body.queue_free()
	note("reclaimed", s.at)
	return true


func paint(out: Array) -> void:
	Flint.paint(self, out)


func glows() -> Array:
	return []
