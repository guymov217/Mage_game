extends "res://scripts/duel/pairs/razor.gd"
## Earth then Blades. A flint nodule splits at the point of contact. Short
## edges skip out LOW, leaving room to jump. Only metal can start a fire.
const Stone := preload("res://scripts/duel/pairs/flint_art.gd")
var waves := []               # each spoke is lost to the first obstacle in its path
var flashes := []
var blocks := []
var _cuts := {}
var _lit := {}
var _sparks := 0
var _cut_scale := 1.0


func release_look() -> Dictionary:
	return {"chunks": [Stone.SOIL, Stone.BASALT], "sparks": [Stone.SILVER], "light": Stone.QUARTZ, "n": 14}


func busy() -> bool:
	return super() or not waves.is_empty() or not flashes.is_empty() or not blocks.is_empty()


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": [Stone.BASALT, Stone.SILVER, Stone.QUARTZ], "size": 0.061, "fill": 0.085,
		"top": 0.37, "climb_s": 0.13, "burn_s": 0.11, "linger_s": 0.49}


func bolt() -> void:
	var p := throw_body("earth", budget, _break_rock, Stone.nodule.bind(by_size("rock_m")))
	if p != null:
		p.hits = p.bounces + 1  # spend its one body hit below, along with the chips
		p.can_sever = false
		cue("rock_roll", ev.tip)


func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"turned") or p.pos.distance_to(at) > r or not sees(at, p.pos):
			continue
		var side := 1.0 if p.vel.cross(at - p.pos).y >= 0.0 else -1.0
		p.vel = p.vel.rotated(UP, side * float(cfg.wind_rad))
		p.set_meta(&"turned", true)
		splash(p.pos, UP, 7, 1.4, 0.06, [Stone.SOIL, Stone.QUARTZ])
		note("deflected", p.pos)


## Earth stops the low skips by actual collision. It cannot blunt or turn
## the intact Earth body as it can the parent class's flying blade.
func felt(_school: String, _at: Vector3, _r: float, _energy: float, _from: Vector3) -> void:
	pass


func _prepare(h: HitEvent) -> void:
	h.set_meta(&"pair", "earth+blades")
	h.can_sever = false
	if h.kind == "blunt":
		h.set_meta(&"depth_k", float(cfg.crater_k))
	else:
		# Fighter.apply_hit caps a normal edge at 30 cm times body scale,
		# before depth_k and its one-voxel minimum. Stay on the first blade step.
		var cap := float(Tuning.arr("blades.cut_depth_cm")[0]) / (30.0 * _cut_scale)
		h.set_meta(&"depth_k", minf(by_size("depth"), cap))
		h.set_meta(&"bone_safe", true)


func _break_rock(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var k := minf(1.0, p.mass_kg * float(hit.speed) / maxf(budget, 0.001))
	_impact(hit, hit.dir, k, float(cfg.range_m))


## A lottery stone has one paid owner. Neither the nodule nor any
## low chip, burning spark or fence may use an ally as its target.
func _allied_roll(f: Fighter) -> bool:
	if get_meta(&"rolled_receipt", "") != "chaos+blades":
		return false
	if f is Creature:
		return int(f.memory.get("summoner", -1)) == source.slot
	return friend(f)


func others() -> Array:
	var targets := super.others()
	if get_meta(&"rolled_receipt", "") == "chaos+blades":
		return targets.filter(func(f: Fighter): return not _allied_roll(f))
	return targets


func _impact(hit: Dictionary, way: Vector3, k: float, reach: float) -> void:
	var f: Fighter = hit.get("fighter")
	var at: Vector3 = hit.at
	var normal: Vector3 = hit.get("normal", hit.get("n", -way))
	if f != null:
		var part: VoxelPart = hit.part
		if not home.can_hit(f) or f == source or _allied_roll(f) or DuelDodge.passing(f) or warded(f, way, at, "earth"):
			return
		var first := not struck.has(f.get_instance_id())
		if blow(f, part, at, way, budget * k * float(cfg.rock_k), "earth", "blunt") != null:
			if first:
				pay_off(f, way, float(cfg.recoil_mps), _flash(), "earth")
			note("crater", part)
		_plate(f, part, at)
	else:
		var b := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(b) and ClashSound.is_metal(b.kind):
			_spark(at + normal * 0.035)
		note("cover", at)
	# Drop the chips onto the near side. A wall between the impact and the
	# floor must not become a way to cast through it.
	var above := at + normal * float(cfg.stand_off_m)
	var foot := ground(above)
	if foot.is_finite() and sees(above, foot + UP * float(cfg.chip_high_m)):
		_scatter(foot, reach, k)
	cue("rock_knock", at)
	splash(at, -way, 12, 3.4, 0.078, [Stone.SOIL, Stone.BASALT, Stone.SILVER])


func burst() -> void:
	_scatter(feet_point(), float(cfg.burst_m), 1.0)


func nova() -> void:
	fan = feet_point()
	_scatter(fan, float(cfg.nova_m), float(cfg.nova_k))


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(sleeve):
		return
	coat = 0.0
	if h.school == "metal":
		_spark(sleeve.global_position)
	_scatter(feet_point(), float(cfg.coat_m), 1.0)
	note("burst_coat", sleeve.global_position)


## Seven solid knapped slabs. Stepping into one chips that slab out.
## A metal shot can deliberately set it off from the other side.
func wall() -> void:
	lasting = true
	var n := int(cfg.wall_n)
	var half := spec.radius_m * float(cfg.wall_k)
	var width := half * 2.0 / (n - 1)
	var facing := flat_aim()
	for foot: Vector3 in row(n, half):
		var height := float(cfg.wall_high_m) * (0.9 + 0.1 * cos(blocks.size() * 2.1))
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, height, float(cfg.wall_thick_m))
		var holder := CollisionShape3D.new()
		holder.shape = shape
		var body := StaticBody3D.new()
		body.collision_layer = VoxelPart.LAYER_WORLD
		body.collision_mask = 0
		body.add_child(holder)
		add_child(body)
		body.global_transform = Transform3D(Basis.looking_at(facing, UP), foot + UP * height * 0.5)
		blocks.append({"body": body, "foot": foot, "height": height, "width": width})
	if not blocks.is_empty():
		court.solid.contacted.connect(_on_wall)
		cue("chunk_rise", blocks[blocks.size() >> 1].foot)


func _on_wall(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or (p.school != "metal" and not ClashSound.is_metal(p.mat)):
		return
	for block: Dictionary in blocks:
		if hit.get("collider") == block.body:
			_split(block)
			_spark(hit.at + (hit.normal as Vector3) * 0.04)
			note("striker", hit.at)
			return


func _split(block: Dictionary) -> void:
	block.body.collision_layer = 0
	block.body.queue_free()
	blocks.erase(block)
	_scatter(block.foot, float(cfg.wall_m), 1.0)
	note("split", block.foot)


func _wall_step() -> void:
	for f: Fighter in others():
		if DuelDodge.passing(f) or struck.has(f.get_instance_id()):
			continue
		var best := float(cfg.wall_half_m)
		var block := {}
		for b: Dictionary in blocks:
			var gap := flat_gap(f, b.foot)
			if gap <= best and brushes(f, b.foot + UP * float(cfg.chip_high_m), best) != null:
				best = gap
				block = b
		if not block.is_empty():
			_split(block)


func _scatter(at: Vector3, reach: float, k: float, turn := 0.0) -> void:
	if not at.is_finite() or k <= 0.0:
		return
	var axes := []
	for i in int(cfg.chip_n):
		axes.append(flat_aim().rotated(UP, TAU * (i + turn) / int(cfg.chip_n)))
	waves.append({"foot": at, "axis": axes, "r": 0.0, "reach": reach, "k": k, "hit": {}, "lift": float(cfg.chip_high_m)})
	cue("stone_burst", at)
	cue("stone_whistle", at)
	note("ring", at)


## The spaces between adjacent chips share an edge. Test the nearest
## point of the part, including a large beast's skin. A spent sector
## cannot reach another body. An obstacle between two spokes still blocks.
func _skim(w: Dictionary, f: Fighter, prev: float) -> void:
	var id := f.get_instance_id()
	if w.hit.has(id) or int(_cuts.get(id, 0)) >= int(cfg.blade_cap) or DuelDodge.passing(f) or blocked.has(id):
		return
	var centre: Vector3 = w.foot + UP * float(w.lift)
	var lip := float(cfg.chip_span_m)
	var best := float(w.r) + lip
	var p: VoxelPart
	var at := Vector3.INF
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		var point := part.to_global(part.to_local(centre).clamp(-part.half_ext, part.half_ext))
		var gap := centre.distance_to(point)
		if gap < best and gap + lip >= prev and absf(point.y - centre.y) <= lip:
			p = part
			at = point
			best = gap
	if p == null or not sees(centre, at):
		return
	var dir := (at - centre).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var axis: Array = w.axis
	var sector := -1
	var align := cos(PI / axis.size()) - 0.00001
	for i in axis.size():
		var dot_ := dir.dot(axis[i])
		if dot_ >= align:
			sector = i
			align = dot_
	if sector < 0:
		return
	axis[sector] = Vector3.ZERO
	w.hit[id] = true
	var before := left_for(f)
	_cut_scale = maxf(1.0, f.S)
	_slice(f, p, at, dir, float(cfg.chip_k) * float(w.k), -PI / 6.0)
	if left_for(f) < before:
		_cuts[id] = int(_cuts.get(id, 0)) + 1
		_plate(f, p, at)
		note("skim", p)


func _travel(w: Dictionary, dt: float, metal: Array) -> void:
	var prev := float(w.r)
	var start: Vector3 = w.foot + UP * float(w.lift)
	w.r = minf(float(w.reach), prev + dt * float(cfg.chip_mps))
	w.lift = float(cfg.chip_high_m) + float(cfg.hop_m) * absf(sin(PI * float(w.r) / float(cfg.hop_span_m)))
	var centre: Vector3 = w.foot + UP * float(w.lift)
	var space := get_world_3d().direct_space_state
	for i in w.axis.size():
		var d: Vector3 = w.axis[i]
		if d == Vector3.ZERO:
			continue
		var a := start + d * prev
		var b: Vector3 = centre + d * w.r
		var ray := PhysicsRayQueryParameters3D.create(a, b, MASK)
		ray.hit_from_inside = true
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			w.axis[i] = Vector3.ZERO
			var prop := SolidPieces.breakable_of(hit.collider)
			if is_instance_valid(prop) and ClashSound.is_metal(prop.kind):
				_spark(hit.position - d * 0.04)
			note("stopped", hit.position)
			continue
		for slug: SolidPieces.Piece in metal:
			var pts := Geometry3D.get_closest_points_between_segments(a, b, slug.prev, slug.pos)
			if pts[0].distance_to(pts[1]) <= slug.radius + float(cfg.chip_span_m) and sees(pts[0], pts[1]):
				w.axis[i] = Vector3.ZERO
				_spark(pts[0])
				break
	for f: Fighter in others():
		_skim(w, f, prev)
	if w.r >= w.reach:
		waves.erase(w)


func _plate(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if f is Creature or not p.has_meta(&"armor"):
		return
	for row_: Array in f._armor_near(p, p.to_local(at), float(cfg.spark_armor_m)):
		var armor: Dictionary = row_[0]
		if ClashSound.is_metal(armor.mat) and not Fighter._cosmetic(armor.id):
			_spark(p.to_global(armor.pts[row_[1]]))
			return


## One chance per wearer. A missing or soaked patch cannot be set alight
## by repeated chips drying it, and this never burns exposed skin.
func _spark(at: Vector3) -> void:
	if _sparks >= int(cfg.spark_max):
		return
	_sparks += 1
	flashes.append({"at": at, "born": age})
	cue("brand_clang", at)
	note("sparks", at)
	for f: Fighter in others():
		var id := f.get_instance_id()
		if f is Creature or _lit.has(id) or blocked.has(id) or DuelDodge.passing(f):
			continue
		var p := brushes(f, at, Tuning.f("combo.flint.spark_radius_m"))
		if p == null:
			continue
		var surf := ClothLayer.surface(p)
		if surf == null:
			continue
		var near_face := p.to_local(at).clamp(-p.half_ext, p.half_ext)
		var cell := surf.lay.nearest(ClothLayer._snap(surf, near_face), Tuning.f("cloth.ignite_m"))
		if cell < 0 or surf.opened(cell) or not surf.is_cloth(cell) or surf.wet_of(cell) >= Tuning.f("cloth.wet_stop"):
			continue
		var point := p.to_global(surf.lay.pos[cell])
		if at.distance_to(point) > Tuning.f("combo.flint.spark_radius_m") or not sees(at, point) or home.soaked(point):
			continue
		if ClothLayer.ignite(f, p, point, float(cfg.heat)):
			_lit[id] = p
			note("lit", p)


func water(at: Vector3, r: float) -> void:
	for p: VoxelPart in _lit.values():
		if is_instance_valid(p) and p.global_position.distance_to(at) <= r and sees(at, p.global_position):
			ClothLayer.douse(p)
			note("doused", p)


func work(dt: float) -> void:
	flashes = flashes.filter(func(s): return age - float(s.born) < float(cfg.spark_s))
	if retired or age > spec.duration_s:
		for block: Dictionary in blocks:
			block.body.queue_free()
		blocks.clear()
		hunt = Vector3.INF
	if not blocks.is_empty() and age >= float(cfg.arm_s):
		_wall_step()
	if hunt.is_finite() and age >= float(cfg.split_s):
		_scatter(hunt, float(cfg.raise_m), 1.0)
		hunt = Vector3.INF
	if fan.is_finite() and age >= float(cfg.second_s):
		_scatter(fan, float(cfg.nova_m), float(cfg.nova_k), 0.5)
		fan = Vector3.INF
	if sprung() != null:
		_scatter(trap.at, maxf(float(cfg.range_m), float(trap.r)), 1.0)
		trap.clear()
	saw = stream(dt)
	if not saw.is_empty() and not saw.hit.is_empty() and age >= _next:
		_next = age + float(cfg.beat_s)
		_impact(saw.hit, saw.dir, float(cfg.beam_k), float(cfg.beam_ring_m))
	if not waves.is_empty():
		var metal := court.solid.live().filter(func(p): return p.in_flight() and (p.school == "metal" or ClashSound.is_metal(p.mat)))
		for w: Dictionary in waves.duplicate():
			_travel(w, dt, metal)


func hazard(at: Vector3) -> Vector3:
	for b: Dictionary in blocks:
		if near_flat(b.foot, at, float(cfg.wall_half_m)):
			return b.foot
	if hunt.is_finite() and near_flat(hunt, at, float(cfg.raise_m)):
		return hunt
	for w: Dictionary in waves:
		if near_flat(w.foot, at, float(w.reach)) and (at - (w.foot as Vector3)).slide(UP).length() >= float(w.r):
			return w.foot
	return super(at)


func paint(out: Array) -> void:
	Stone.paint(self, out)


func glows() -> Array:
	return [] if flashes.is_empty() else [{"at": flashes.back().at, "e": 1.8, "c": Stone.WHITE, "r": 1.4}]
