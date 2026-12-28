extends "res://scripts/duel/pairs/kiln_cast.gd"
## Stone wins only the occupied floor disc. School Lab keeps its original
## tile ledger so a mirrored S can lift it to reveal glass underneath.
const Kiln := preload("res://scripts/duel/alchemy_floor.gd")
const WOOD := &"stone_span"
const GRIP := &"stone_soles"
var _feet := {}
var _lab: Node


func bead_born(p: SolidPieces.Piece) -> void:
	_lab = home.lab()
	if not is_instance_valid(_lab) or not Kiln.accepts(ev) or ev.slot != 0:
		return
	if not is_instance_valid(_lab.kiln):
		_lab.kiln = Kiln.new()
		_lab.add_child(_lab.kiln)
	_lab.last_body = p
	ev.set_meta(&"ord_paving", p.cast)


func pave(p: SolidPieces.Piece, hit: Dictionary) -> bool:
	if not is_instance_valid(_lab) or not is_instance_valid(_lab.kiln) or ev.get_meta(&"ord_paving", -1) != p.cast:
		return false
	_lab.kiln.land(p, hit, "earth", spec.power)
	if _lab.kiln.last.get("result", "") == "stone":
		for school: String in ["alchemy", "earth"]:
			_lab.reacted.emit(school, hit.at, float(share.get(school, 0.0)))
		note("paving", hit.at)
		_rough(hit.at, Tuning.f("alchemy.disc_m"))
	return true


func imbue() -> void:
	super()
	_grip(source)


func _grip(f: Fighter) -> void:
	var id := f.get_instance_id()
	if f.has_meta(GRIP):
		return
	f.set_meta(GRIP, get_instance_id())
	_feet[id] = f
	note("grip", id)


func _release_sole(id: int) -> void:
	var f: Fighter = _feet[id] if is_instance_valid(_feet[id]) else null
	if f != null and f.get_meta(GRIP, 0) == get_instance_id():
		f.remove_meta(GRIP)
	_feet.erase(id)


func _stands(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not court.is_ancestor_of(f):
		return false
	if f == source and coat > 0.0:
		return true
	if f.in_air():
		return false
	for q: Dictionary in fields:
		if flat_gap(f, q.at) <= float(q.radius) and absf(f.torso.global_position.y - q.at.y) < 2.3 and sees(q.at + UP * 0.22, f.torso.global_position):
			return true
	return false


func _rough(a: Vector3, r: float) -> void:
	for c: Node in home._alive():
		if not is_instance_valid(c) or c == self or c.retired:
			continue
		if c.get("ice") != null and c.ice.melt(a, r):
			note("stone_over_ice", a)
		if spec.form == "nova" and c.get("trap") is Dictionary and not c.trap.is_empty():
			var foot: Vector3 = c.trap.at
			if a.distance_to(foot) <= r and sees(a + UP * 0.11, foot + UP * 0.11):
				c.trap.clear()
				note("buried", foot)
	if spec.form == "nova":
		for item: Node in court.get_children():
			if item is RuneTrap and item.state == "wait" and item.global_position.distance_to(a) <= r and sees(a + UP * 0.15, item.global_position + UP * 0.15):
				item.put_out("stone")
				note("buried", a)
	if not home.water_floor.take(a, r).is_empty():
		note("dry", a)


func nova() -> void:
	_point(feet_point(), Tuning.f("alchemy.disc_m"), 0.69, 0.12)
	super()


func placed(q: Dictionary) -> void:
	q.radius = Tuning.f("alchemy.disc_m")
	q.hard = true
	q["dust"] = true
	q["next_dry"] = age + 0.16
	_rough(q.at, float(q.radius))
	note("paving", q.at)
	if spec.form in ["wall", "raise", "beam", "nova", "burst", "rune"]:
		var a: Vector3 = q.at + UP * 0.72
		var d := flat_aim()
		for path: Array in [[a, q.at - UP * 0.14], [a - d * 0.83, a + d * 1.02]]:
			var ray := PhysicsRayQueryParameters3D.create(path[0], path[1], MASK)
			var h := get_world_3d().direct_space_state.intersect_ray(ray)
			if not h.is_empty():
				var b := SolidPieces.breakable_of(h.collider)
				if is_instance_valid(b):
					contact_prop(b, h.position, h.normal)


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	super(q, dt, read)
	if read and age >= float(q.next_dry) and q.dust:
		q.next_dry = age + 0.18
		for c: Node in home._alive():
			if is_instance_valid(c) and c != self and not c.retired and c.get("ice") != null:
				c.ice.melt(q.at, float(q.radius))


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in fields:
		if q.dust and at.distance_to(q.at) <= r + float(q.radius):
			q.dust = false
			q.end = minf(float(q.end), age + 0.16)
			note("swept", q.at)
			splash(q.at, flat_aim(), 12, 2.24, 0.06, Wheel.ROCK)


func contact_prop(b: Breakable, at: Vector3, normal: Vector3) -> void:
	if b.kind != "wood" or b.broken or b.has_meta(WOOD) or b.has_meta(&"soft_course") or slabs.size() >= 3:
		return
	var size := b.local_box.size
	if size.is_zero_approx() and is_instance_valid(b.whole_shape) and b.whole_shape.shape is BoxShape3D:
		size = (b.whole_shape.shape as BoxShape3D).size
	var thin := size.y < minf(0.76, maxf(size.x, size.z) * 0.34)
	var fail := thin and maxf(size.x, size.z) > Tuning.f("combo.fossil.span_m") and is_instance_valid(b.structure) and b.node >= 0
	if fail:
		var g := b.structure.graph
		fail = b.node < g.size() and not g.grounded[b.node] and g.alive[b.node] and b.carrying and b.structure.state[b.node] == Structure.SLEEP
	var k := clampf(float(Breakable.KINDS.stone.density) / float(Breakable.KINDS.wood.density), 1.0, 3.0)
	var s := {"b":b, "at":at, "n":normal, "size":size, "r":Tuning.f("alchemy.disc_m"), "end":age + float(cfg.patch_s),
		"before":b.kind, "k":k, "fail":fail, "due":age + float(cfg.creak_s), "spent":false}
	slabs.append(s)
	b.set_meta(WOOD, get_instance_id())
	b.kind = "stone"
	b.hp_max *= k
	b.hp *= k
	note("overload" if fail else "reinforced", at)
	cue("rock_knock", at)


func clear_slab(q: Dictionary) -> void:
	if is_instance_valid(q.b) and q.b.get_meta(WOOD, 0) == get_instance_id():
		q.b.remove_meta(WOOD)
		if not q.spent and not q.b.broken and q.b.kind == "stone":
			q.b.kind = q.before
			q.b.hp_max /= float(q.k)
			q.b.hp /= float(q.k)


func after(dt: float) -> void:
	super(dt)
	for id: int in _feet.keys():
		if not is_instance_valid(_feet[id]) or not _stands(_feet[id]):
			_release_sole(id)
	if not fields.is_empty():
		for f: Fighter in Growth.bodies():
			if _stands(f):
				_grip(f)
	for q: Dictionary in slabs:
		if not q.fail or q.spent or age < float(q.due):
			continue
		var b: Breakable = q.b
		if b.broken or not is_instance_valid(b.structure) or b.structure.state[b.node] != Structure.SLEEP or b.kind != "stone":
			continue
		# Commit the extra load through the ordinary support graph. It owns the
		# warning, fall, collision damage, child supports and debris limits.
		q.spent = true
		b.structure._creak(b.node)
		b._lost(Structure.CAUSE_CHIPPED)
		note("gave_way", q.at)


func finish_floor() -> void:
	for id: int in _feet.keys():
		_release_sole(id)


func undo_floor(at: Vector3, r: float) -> void:
	if coat > 0.0 and is_instance_valid(source) and source.torso.global_position.distance_to(at) < r + 1.06:
		coat = 0.0
		if _feet.has(source.get_instance_id()):
			_release_sole(source.get_instance_id())


func details(out: Array) -> void:
	for q: Dictionary in slabs:
		if not is_instance_valid(q.b) or q.b.broken:
			continue
		var n: Vector3 = q.n if not q.n.is_zero_approx() else UP
		var side := n.cross(UP).normalized() if absf(n.y) < 0.89 else flat_aim()
		var across := n.cross(side)
		for i in range(-5, 6):
			for j in range(-4, 5):
				if i*i + j*j > 26:
					continue
				var p: Vector3 = q.at + side * (i * 0.21 + (j % 2) * 0.08) + across * j * 0.218 + n * 0.052
				var seam: bool = q.fail and absi(i + j % 2) <= 1
				out.append(VoxelShape.cube(p, 0.212, Wheel.GOLD if seam else Wheel.ROCK[absi(i+j)%3], 0.79 if seam else 0.41))
	for id: int in _feet.keys():
		if not is_instance_valid(_feet[id]) or _feet[id] is Creature:
			continue
		for a: Vector3 in RuneTrap.feet_of(_feet[id]):
			for i in 8:
				var p := a + flat_aim().rotated(UP, i * TAU / 8.0) * 0.119 + UP * 0.047
				out.append(VoxelShape.cube(p, 0.091, Wheel.ROCK[i % 3], 0.46))
	for q: Dictionary in fields:
		var t := age - float(q.t)
		if q.dust and t <= 0.65:
			for i in 23:
				var d := Vector3.RIGHT.rotated(UP, i * TAU / 23.0 + t)
				var p: Vector3 = q.at + d * (t * 2.21) + UP * absf(sin(2.49 * i + t * 5.17)) * (0.6 - t * 0.68)
				out.append(VoxelShape.cube(p, 0.058, Wheel.ROCK[i % 4], 0.81))
