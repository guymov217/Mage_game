extends "res://scripts/duel/pairs/sluice.gd"
## The crest travels along the terrain, not a straight shot at the chest.
## It has no grapple or control claim. Stepping above it is a real escape.
const TideCells := preload("res://scripts/creatures/creature_trace.gd")
const Stock := preload("res://scripts/duel/pairs/wash_stock.gd")
const Surf := preload("res://scripts/duel/pairs/washdown_art.gd")
var waves := []
var taken := {}
var wake := []
var basin := Vector3.INF
var _next := 0.0
var _wall_tick := 0.0
var _got := {}


func release_look() -> Dictionary:
	return {"chunks": Surf.FLOW, "sparks": Surf.SALT, "n": 14, "light": Surf.SALT[1]}


func start() -> void:
	super()
	lasting = true


func lane_length() -> float:
	return Tuning.f("combo.arcane_water.lane_m")


func _wash(from: Vector3, aim: Vector3, far: float, wide: float, k := 1.0, sender := 0) -> void:
	if not from.is_finite() or retired:
		return
	var d := aim.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	var w := {"pos": from, "dir": d, "start": from, "left": far, "wide": wide, "k": k, "sender": sender,
		"age": 0.0, "scan": 0.0, "gear": [], "spines": [], "patch": {}, "visited": {}, "trail": [from]}
	waves.append(w)
	note("spilled", from)


func bolt() -> void:
	_wash(feet_point(), flat_aim(), lane_length(), float(cfg.lane_width_m))
	cue("rain_blown", ev.tip)


func burst() -> void:
	var a := feet_point()
	for i in range(-1, 2):
		_wash(a, flat_aim().rotated(UP, i * deg_to_rad(float(cfg.fan_deg))), float(cfg.fan_m), 0.87, 0.69)
	cue("rain_blown", a)


func beam() -> void:
	super()
	cue("steam_hiss", ev.tip)


func nova() -> void:
	var a := feet_point()
	var n := int(cfg.ring_n)
	for i in n:
		_wash(a, flat_aim().rotated(UP, TAU * i / n), float(cfg.ring_m), 1.12)
	cue("mud_splat", a)


func wall() -> void:
	posts = row(int(cfg.post_n), spec.radius_m * float(cfg.wall_k))
	if not posts.is_empty():
		_wall_tick = 0.15
		cue("rain_blown", posts[posts.size() >> 1])


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("orb_seat", at)


func raise() -> void:
	basin = spot_ahead()
	if basin.is_finite():
		cue("orb_seat", basin)


func _spill(impact: bool) -> void:
	var near_dir := flat_aim()
	var nearest := float(cfg.basin_m)
	for f: Fighter in others():
		if not viable(f):
			continue
		var gap := flat_gap(f, basin)
		if gap < nearest and sees(basin + UP * 0.4, f.torso.global_position):
			nearest = gap
			near_dir = basin.direction_to(f.torso.global_position)
	if not impact and nearest >= float(cfg.basin_m):
		return
	var flat := near_dir.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	for i in range(-1, 2):
		_wash(basin, flat.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * i), float(cfg.fan_m), 0.95, 0.83)
	splash(basin + UP * 0.57, UP, 19, 3.42, 0.061, Surf.SALT, 0.45)
	cue("brand_clang", basin)
	note("broken", basin)
	basin = Vector3.INF


func sleeve(f: Fighter, _p: VoxelPart, _from: Vector3) -> void:
	var a := feet_point()
	_wash(a, a.direction_to(f.torso.global_position), float(cfg.reach_m) + 0.48, 1.04, 1.0, f.get_instance_id())


func _floor(a: Vector3, b: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a + UP * 0.245, b + UP * 0.245, MASK)
	q.hit_from_inside = true
	var ex: Array[RID] = []
	for i in 6:
		q.exclude = ex
		var obstruction := space.intersect_ray(q)
		if obstruction.is_empty():
			break
		var rock := obstruction.collider as Breakable.Piece
		if rock == null or rock.mass > float(cfg.stock_kg) or rock.has_meta(&"cover") or i == 5:
			return Vector3.INF
		ex.append(rock.get_rid())
	# Loose fragments are cargo, not a stair. Reject an absent floor and
	# sharp changes of level so a ledge or a jump defeats this wave.
	var ray := PhysicsRayQueryParameters3D.create(b + UP * 0.3, b - UP * 0.42, VoxelPart.LAYER_WORLD)
	var surface := space.intersect_ray(ray)
	if surface.is_empty() or (surface.normal as Vector3).y < 0.71 or absf((surface.position as Vector3).y - a.y) > float(cfg.step_m):
		return Vector3.INF
	return surface.position


func _low(f: Fighter, w: Dictionary, depth: float) -> VoxelPart:
	if not f is Creature and f.in_air():
		return null
	var top := float(cfg.crest_m)
	var dir: Vector3 = w.dir
	var side := dir.cross(UP)
	var at: Vector3 = w.pos
	var max_y := top if f is Creature else float(cfg.land_m)
	for point: Vector3 in Growth.feet(f):
		var d := point - at
		if d.y < -0.38 or d.y > max_y or absf(d.dot(dir)) > depth or absf(d.dot(side)) > float(w.wide):
			continue
		if not sees(at + UP * top * 0.67, point + UP * 0.18):
			continue
		var p := brushes(f, at + UP * 0.28, maxf(depth, float(w.wide)) + 0.14) if f is Creature else leg(f)
		if is_instance_valid(p) and not p.missing and not p.severed:
			return p
	return null


## The centre of a little hanging limb may sit lower than a much taller
## torso, while that torso's bottom is the part the water actually meets.
## Sweep the crest against posed live cells. Neither a proxy box nor a
## shadow can pay for an impact. The ray stops at a real cell or cover.
func _crest_contact(a: Creature, w: Dictionary, depth: float) -> Dictionary:
	var at: Vector3 = w.pos
	var dir: Vector3 = w.dir
	var side := dir.cross(UP)
	var top := float(cfg.crest_m)
	var wide := float(w.wide)
	var radius := minf(top*0.25, minf(wide,depth)*0.5)
	var bounds := a.torso.global_transform * AABB(-a.torso.half_ext,a.torso.half_ext*2.0)
	if radius<=0.0 or bounds.position.y>at.y+top or bounds.end.y<at.y:
		return {}
	var near := at.clamp(bounds.position,bounds.end)
	if (near-at).slide(UP).length_squared()>wide*wide+depth*depth:
		return {}
	var count := maxi(2,ceili(wide/radius))
	var travel := dir*(depth-radius)
	for level: float in [top-radius,radius]:
		for index: int in count:
			var off := lerpf(-wide+radius,wide-radius,float(index)/float(count-1))
			var start := at+UP*level+side*off-travel
			var hit := TideCells.actor(a,start,travel*2.0,radius)
			if hit.is_empty():
				continue
			var p := hit.collider as VoxelPart
			var point: Vector3 = hit.position
			if not is_instance_valid(p) or p.missing or p.severed or point.y<at.y-0.001 or point.y>at.y+top+0.001:
				continue
			if sees(at+UP*top*0.67,point):
				return hit
	return {}


func _sweep(w: Dictionary) -> bool:
	for f: Fighter in others():
		if not viable(f):
			continue
		var id := f.get_instance_id()
		if (int(w.sender) != 0 and id != int(w.sender)) or w.visited.has(id) or (struck.has(id) and spec.form != "beam"):
			continue
		var depth := float(cfg.depth_m) + (0.34 if f is Creature else 0.0)
		var p := _low(f, w, depth)
		var contact := {}
		if not is_instance_valid(p) and f is Creature and f.parts.size()>1:
			contact = _crest_contact(f as Creature,w,depth)
			p = contact.get("collider") as VoxelPart
		if not is_instance_valid(p):
			continue
		w.visited[id] = true
		var d: Vector3 = w.dir
		var point: Vector3 = contact.position if not contact.is_empty() else p.to_global(p.to_local(w.pos + UP * 0.33).clamp(-p.half_ext, p.half_ext))
		if warded(f, d, point, spec.subject):
			return false
		if hit_water(f, p, point, d, float(w.k), float(cfg.recoil_mps)):
			note("swept", id)
			if int(w.sender) != 0:
				note("returned", id)
			splash(point, d + UP, 9, 2.74, 0.072, Surf.SALT, 0.36)
	return true


func _flow(w: Dictionary, dt: float) -> void:
	w.age += dt
	if spec.form == "bolt" and float(w.age) < float(cfg.mouth_s):
		return
	var delta := minf(float(w.left), float(cfg.glide_mps) * dt)
	var prior: Vector3 = w.pos
	var next := _floor(prior, prior + w.dir * delta)
	if not next.is_finite():
		_end(w, true)
		return
	w.pos = next
	w.left -= delta
	if not _sweep(w):
		_end(w, false)
		return
	if float(w.age) >= float(w.scan):
		w.scan = float(w.age) + float(cfg.scan_s)
		Stock.scan(self, w)
		w.trail.append(next)
		wake.append({"at": next, "born": age})
	Stock.move(self, w, dt)
	if float(w.left) <= 0.001:
		_end(w, true)


func _end(w: Dictionary, pour: bool) -> void:
	Stock.move(self, w, 0.0, true)
	waves.erase(w)
	var a: Vector3 = w.pos
	if pour or not w.patch.is_empty():
		if not w.patch.is_empty():
			deposit(a, maxf(float(cfg.pool_m), float(w.patch.r)), float(w.patch.left), w.patch)
			note("dumped", a)
		elif ponds.size() < (2 if spec.form == "wall" else 1):
			deposit(a, float(cfg.pool_m), float(cfg.pool_s))
		splash(a, UP, 7, 1.67, 0.063, Surf.FLOW, 0.37)


func _dam() -> void:
	var d := flat_aim()
	var centre: Vector3 = posts[posts.size() >> 1]
	if age >= _wall_tick and not _got.has("spilled"):
		_got.spilled = true
		for i: float in [-1.0, 1.0]:
			_wash(centre, d * i, float(cfg.moat_m), 1.12, 0.66)
	for a: Vector3 in posts:
		for f: Fighter in others():
			if not viable(f) or struck.has(f.get_instance_id()) or flat_gap(f, a) > float(cfg.post_m):
				continue
			var dir := d if d.dot(f.torso.global_position - a) >= 0.0 else -d
			var p := _low(f, {"pos": a, "dir": dir, "wide": cfg.post_m}, float(cfg.post_m))
			if p != null and hit_water(f, p, p.global_position, dir, 1.0, float(cfg.recoil_mps)):
				note("swept", f.get_instance_id())


func advance(dt: float) -> void:
	if held >= 0.0:
		var q := stream(dt)
		if not q.is_empty() and age >= _next:
			_next = age + float(cfg.wash_s)
			_wash(feet_point(), q.dir, lane_length(), float(cfg.lane_width_m), 0.32)
	if basin.is_finite():
		if age >= spec.duration_s:
			basin = Vector3.INF
		elif age >= float(cfg.basin_s):
			_spill(false)
	if not posts.is_empty():
		_dam()
	var victim := sprung()
	if victim != null:
		var low := Growth.lowest(victim)
		var at: Vector3 = trap.at
		if is_instance_valid(low) and sees(at + UP * 0.31, low.global_position):
			_wash(at, at.direction_to(low.global_position), float(cfg.fan_m), float(trap.r) + 0.31)
		trap.clear()
	for w: Dictionary in waves.duplicate():
		_flow(w, dt)
	while not wake.is_empty() and age - float(wake.front().born) >= float(cfg.wet_s):
		wake.pop_front()


func wet_at(at: Vector3) -> bool:
	for q: Dictionary in wake:
		if absf(at.y - q.at.y) < 0.38 and (at - (q.at as Vector3)).slide(UP).length() <= float(cfg.trail_m):
			return true
	return false


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	for foot: Vector3 in posts:
		if near_flat(at, foot, float(cfg.post_m)):
			return foot
	for w: Dictionary in waves:
		if near_flat(at, w.pos, float(w.wide)):
			return w.pos
	return Vector3.INF


func _stop(at: Vector3, r: float, freeze: bool) -> void:
	if retired:
		return
	var met := false
	for w: Dictionary in waves.duplicate():
		var delta: Vector3 = at - w.pos
		if absf(delta.y) > r + float(cfg.crest_m) or delta.slide(UP).length() > float(w.wide) + r or not sees(at, w.pos + UP * 0.31):
			continue
		met = true
		if freeze:
			if ice == null:
				make_ice(float(cfg.ice_s))
			for q: Vector3 in w.trail:
				ice.pour(q, float(cfg.trail_m))
			ice.pour(w.pos, float(w.wide))
		_end(w, false)
	for a: Vector3 in posts.duplicate():
		var near := Geometry3D.get_closest_point_to_segment(at, a, a + UP * float(cfg.post_h))
		if at.distance_to(near) <= r:
			met = true
			posts.erase(a)
			if freeze:
				if ice == null:
					make_ice(float(cfg.ice_s))
				ice.pour(a, float(cfg.trail_m))
	if basin.is_finite() and basin.distance_to(at) <= r + 0.58:
		met = true
		basin = Vector3.INF
	if not trap.is_empty() and trap.at.distance_to(at) <= r:
		met = true
		trap.clear()
	if coat > 0.0 and source.torso.global_position.distance_to(at) <= r:
		coat = 0.0
		met = true
	if met:
		held = -1.0
		note("frozen" if freeze else "swallowed", at)
		cue("ice_crack" if freeze else "orb_seat", at)


func cold(at: Vector3, r: float) -> void:
	_stop(at, r, true)


func flame(at: Vector3, r: float) -> void:
	melt(at, r)


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school == "space":
		_stop(at, r, false)
	elif basin.is_finite() and school != "ice" and basin.distance_to(at) < r + 0.62 and (energy > 0.0 or school in ["blades", "earth", "metal"]):
		_spill(true)


func running() -> bool:
	return not waves.is_empty() or basin.is_finite() or not wake.is_empty()


func clean_up() -> void:
	for w: Dictionary in waves:
		Stock.release(self, w)
	waves.clear()
	wake.clear()
	basin = Vector3.INF


func _exit_tree() -> void:
	clean_up()
	super()


func paint(out: Array) -> void: Surf.paint(out, self)
func glows() -> Array: return Surf.glow(self)
