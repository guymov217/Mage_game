extends RefCounted
## Frost makes iron brittle. Magnetism is only a steering force on
## detached slivers. Never pull the wearer or make a cut through cover.
const UP := Vector3.UP
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Art := preload("res://scripts/duel/pairs/cold_short_art.gd")
var cast: Node3D
var flying: Array = []
var waiting: Array = []
var spent := 0
var _cut := {}


func _init(c: Node3D) -> void:
	cast = c


func burst(at: Vector3, normal: Vector3, owner: Fighter, magnetic: bool) -> void:
	waiting.append({"at": at, "n": normal, "f": owner, "magnetic": magnetic})


static func loose(c: Node3D, p: Variant) -> bool:
	return is_instance_valid(p) and p is Breakable.Piece and p.is_inside_tree() and not p.is_queued_for_deletion() and p.get_world_3d() == c.get_world_3d() \
			and p.is_in_group(&"ammo") and p.get_meta(&"kind", "") in Iron.METAL and not p.has_meta(&"cover") and not p.has_meta(&"mixed_throw") and not p.has_meta(&"volley")


func _nearest(at: Vector3, f: Fighter) -> Vector3:
	var max_m := Tuning.f("combo.disarm_max_m")
	var list := Iron.targets(cast, f)
	var to := Iron.nearest(cast, at, list, max_m)
	if to.is_finite():
		max_m = at.distance_to(to)
	for p: Variant in Breakable.pieces:
		if not loose(cast, p) or p.has_meta(&"cold_sliver"):
			continue
		var end: Vector3 = p.global_position
		var d := at.distance_to(end)
		if d <= 0.14 or d >= max_m:
			continue
		var q := PhysicsRayQueryParameters3D.create(at, end, cast.MASK)
		q.exclude = [p.get_rid()]
		if cast.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			max_m = d
			to = end
	return to


func _scatter(mark: Dictionary) -> void:
	var at: Vector3 = mark.at
	var n: Vector3 = mark.n
	var f: Fighter = mark.f if is_instance_valid(mark.f) else null
	var target := _nearest(at, f) if mark.magnetic else Vector3.INF
	var forward := at.direction_to(target) if target.is_finite() else n
	var cfg: Dictionary = cast.cfg
	cast.cue("ice_crack", at)
	cast.splash(at, n, 14, 3.4, 0.064, Art.METAL, 0.26, 0.85)
	if target.is_finite():
		cast.note("iron", target)
	else:
		cast.note("straight", at)
	for j in int(cfg.shards_n):
		if spent >= int(cfg.limit_n) or not Debris.room():
			break
		var p := Breakable.Piece.new()
		p.mass = float(cfg.chip_kg)
		p.collision_layer = VoxelPart.LAYER_DEBRIS
		p.collision_mask = VoxelPart.LAYER_WORLD
		p.continuous_cd = true
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.074, 0.105, 0.053)
		shape.shape = box
		p.add_child(shape)
		if DisplayServer.get_name() != "headless":
			Art.shard(p, box.size, j)
		p.set_meta(&"kind", "iron")
		p.set_meta(&"litres", 0.16)
		p.set_meta(&"cold_sliver", cast.get_instance_id())
		cast.court.add_child(p)
		p.global_position = at + n * 0.044
		p.angular_velocity = Vector3(-3.0, 6.1, 2.5) * (j + 1)
		var spin := 0.0 if j == 0 else (-0.25 if j % 2 else 0.25)
		var dir := forward.rotated(UP, spin)
		dir = (dir + UP * (0.1 * j if target.is_finite() else 0.62)).normalized()
		p.linear_velocity = dir * float(cfg.shard_mps if target.is_finite() else cfg.drop_mps)
		p.add_to_group(&"ammo")
		Debris.count(p)
		flying.append({"p":p, "f":f, "from":p.global_position, "last":p.global_position, "target":target, "born":cast.age})
		spent += 1
	cast.note("splintered", spent)


func scramble(at: Vector3, r: float) -> void:
	for q: Dictionary in waiting:
		if q.at.distance_to(at) <= r:
			q.magnetic = false
	for q: Dictionary in flying:
		if at.distance_to(q.last) < r:
			q.target = Vector3.INF


func step(dt: float) -> void:
	for q: Dictionary in waiting:
		_scatter(q)
	waiting.clear()
	for q: Dictionary in flying.duplicate():
		if not loose(cast, q.p) or q.p.freeze or cast.age - float(q.born) >= cast.cfg.fly_s:
			flying.erase(q)
			continue
		var b: Breakable.Piece = q.p
		var to := b.global_position
		if not cast.sees(q.last, to):
			flying.erase(q)
			continue
		if q.target.is_finite():
			_rake(q, q.last, to)
			var off: Vector3 = q.target - to
			if off.dot(b.linear_velocity) <= 0.0 or off.length() < 0.093:
				q.target = Vector3.INF
			else:
				b.linear_velocity = b.linear_velocity.lerp(off.normalized() * float(cast.cfg.shard_mps), minf(1.0, dt * 13.0))
		q.last = to


func _rake(q: Dictionary, a: Vector3, b: Vector3) -> void:
	# Only a sliver that moved along the wearer's skin can cut. Bare
	# forward spray, the original stab and another piece cannot double-pay.
	var f: Fighter = q.f if is_instance_valid(q.f) else null
	if f == null or not cast.home.can_hit(f) or _cut.has(f.get_instance_id()) or a.distance_to(b) < 0.002:
		return
	if b.distance_to(q.from) < 0.085:
		return
	var p: VoxelPart = cast.brushes(f, b, float(cast.cfg.rake_m))
	if p == null:
		return
	var at := p.to_global(p.to_local(b).clamp(-p.half_ext, p.half_ext))
	if not cast.sees(a, at):
		return
	var h: HitEvent = cast.blow(f, p, at, a.direction_to(b), cast.budget * float(cast.cfg.rake_k), "metal", "cut")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"depth_k", 0.21)
	_cut[f.get_instance_id()] = true
	cast.note("raked", p)
