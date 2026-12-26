extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice then Levitation. The shard leaves the clothes weightless.
## A real sleeve or hem can freeze to a wall. Jump rips the robe.
const Bond := preload("res://scripts/duel/pairs/robe_anchor.gd")
const Shelf := preload("res://scripts/duel/pairs/thin_shelf.gd")
const Art := preload("res://scripts/duel/pairs/frost_weld_art.gd")
var lifted: Array = []
var loose: Array = []
var landings: Array = []
var shelf: Shelf
var stream_at := {}
var pulse := Vector3.INF
var base := Vector3.INF
var _next := 0.0


func release_look() -> Dictionary:
	return {"chunks": Art.SHARD, "sparks": [Art.SILK, Art.WHITE], "light": Art.ICE, "shape": "shard", "n": 21}


func busy() -> bool:
	return shelf != null or base.is_finite() or not lifted.is_empty() or not landings.is_empty() or not loose.is_empty()


func bolt() -> void:
	var p := throw_body("ice", budget * float(cfg.hit_k), _arrive, Art.arrow, ev.tip, ev.aim_dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.mass_kg = float(cfg.shard_kg)
		p.heat = -1.0
		p.g = 0.0
		p.g_after = 0.0
		p.can_sever = false
	cue("shard_out", ev.tip)


func _arrive(p: SolidPieces.Piece, h: Dictionary) -> void:
	if retired or not h.get("first", false) or h.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	splash(h.at, h.normal, 18, 2.8, 0.074, Art.SHARD, 0.34, 0.88)
	cue("ice_crack", h.at)
	if p.ward_hit:
		note("ward")
	elif h.get("fighter") != null:
		_hit(h.fighter, h.part, h.at, h.dir)
	else:
		home.scar.mark(h.at, 0.34, "frost")


func burst() -> void:
	pulse = ev.tip
	_scatter(pulse, float(cfg.burst_m), true)


func nova() -> void:
	pulse = feet_point() + UP * 0.71
	_scatter(pulse, float(cfg.nova_m), false)


func beam() -> void:
	super()
	cue("charge_hum_rise", ev.tip)


func wall() -> void:
	base = spot_ahead()
	lasting = base.is_finite()
	if lasting:
		cue("ice_grow", base)


func raise() -> void:
	wall()


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func imbue() -> void:
	set_coat(_shed)
	_up(source, flat_aim())
	cue("snow_glint", source.torso.global_position)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	if not is_instance_valid(p):
		return
	coat = 0.0
	for a: Bond in lifted:
		if a.f == source:
			a.release()
	note("shed")
	splash(p.global_position, UP, 12, 1.8, 0.074, Art.SHARD)


func _up(f: Fighter, dir: Vector3) -> void:
	var a := Bond.new()
	if a.lift(self, f, dir):
		lifted.append(a)


func _hit(f: Fighter, part: VoxelPart, at: Vector3, direction: Vector3) -> void:
	if f == source or not is_instance_valid(part) or part.severed or part.missing or not home.can_hit(f) or DuelDodge.passing(f):
		return
	var dir := flat_aim() if direction.is_zero_approx() else direction.normalized()
	if warded(f, dir, at, "ice"):
		return
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "beam":
		return
	if spec.form == "beam":
		for q: Bond in lifted:
			if q.f == f:
				q.beam_due = age + float(cfg.beam_s) * 1.6
	var k := float(cfg.beam_k if spec.form == "beam" else cfg.hit_k)
	var h := blow(f, part, at, dir, budget * k, "ice", "stab")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.cut_m) * (1.0 if first else 0.33))
	if not f is Creature:
		ClothLayer.frost(f, part, at, 0.95)
	if is_instance_valid(Matter.current):
		Matter.current.add_part(part, "cold", k)
	if first:
		var away := dir.slide(UP).normalized()
		pay_off(f, flat_aim() if away.is_zero_approx() else away, float(cfg.recoil_mps), Art.dust(), "ice")
		_up(f, dir)


func _in_reach(origin: Vector3, point: Vector3, reach: float, fan: bool) -> bool:
	if origin.distance_to(point) > reach:
		return false
	if fan and flat_aim().angle_to((point - origin).slide(UP)) > deg_to_rad(float(cfg.fan_deg)):
		return false
	return sees(origin, point)


func _scatter(origin: Vector3, reach: float, fan: bool) -> void:
	cue("ice_grow", origin)
	for row_: Array in near(origin, reach):
		var p: VoxelPart = row_[2]
		var way := origin.direction_to(p.global_position)
		if not fan or flat_aim().angle_to(way.slide(UP)) <= deg_to_rad(float(cfg.fan_deg)):
			_hit(row_[0], p, p.global_position, way)
	for p: SolidPieces.Piece in court.solid.live():
		if loose.size() >= int(cfg.loose_max):
			return
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.mass_kg > float(cfg.mass_kg) or p.energy or p.has_meta(&"water_globe") or p.has_meta(&"frost_lift"):
			continue
		if _in_reach(origin, p.pos, reach, fan):
			p.state = SolidPieces.LOOSE
			p.ground = false
			p.hits = maxi(1, p.hits)
			p.set_meta(&"frost_lift", self)
			_carry_loose(p.pos, p, null)
	for v: Variant in Breakable.pieces:
		if loose.size() >= int(cfg.loose_max):
			return
		if not is_instance_valid(v) or not v is Breakable.Piece or v.has_meta(&"frost_lift") or not court.is_ancestor_of(v):
			continue
		var rock := v as Breakable.Piece
		if rock.mass > float(cfg.mass_kg) or rock.collision_layer == 0 or rock.has_meta(&"cover") or rock.has_meta(&"volley"):
			continue
		if _in_reach(origin, rock.global_position + UP * 0.03, reach, fan):
			rock.set_meta(&"frost_lift", self)
			rock.freeze = false
			rock.sleeping = false
			rock.still = 0.0
			rock.set_physics_process(false)
			_carry_loose(rock.global_position, null, rock)


func _carry_loose(at: Vector3, p: SolidPieces.Piece, rock: Breakable.Piece) -> void:
	var goal := at + UP * Tuning.f("levitation.max_drift_m")
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, goal, VoxelPart.LAYER_WORLD))
	if not h.is_empty():
		goal = h.position - UP * 0.17
	loose.append({"p": p, "rock": rock, "goal": goal, "at": at, "stick": not h.is_empty(), "end": age + Tuning.f("levitation.hang_s")})
	note("debris", loose.size())


func _loose(q: Dictionary, dt: float) -> void:
	var p: SolidPieces.Piece = q.p
	var stone: Breakable.Piece = q.rock if is_instance_valid(q.rock) else null
	if p != null and p.state != SolidPieces.GONE:
		q.at = p.pos
	elif is_instance_valid(stone):
		q.at = stone.global_position
	else:
		_put_back(q)
		return
	var up := clampf((float(q.goal.y) - float(q.at.y)) * 6.0, -0.62, float(cfg.lift_mps))
	if p != null:
		p.vel = UP * (up + p.g * dt)
	else:
		var speed := UP * (up + 9.81 * dt)
		stone.apply_central_impulse((speed - stone.linear_velocity).limit_length(0.42) * stone.mass)
	if age >= float(q.end):
		_put_back(q)


func _put_back(q: Dictionary) -> void:
	loose.erase(q)
	if is_instance_valid(q.rock):
		var rock: Breakable.Piece = q.rock
		rock.remove_meta(&"frost_lift")
		rock.still = 0.0
		# A piece normally fixes itself at seven seconds. Let it
		# complete this one fall before resuming its usual retirement.
		rock.age = minf(rock.age, 5.6)
		rock.linear_velocity = Vector3.DOWN * 0.36
		rock.set_physics_process(true)
	if q.p != null:
		var p: SolidPieces.Piece = q.p
		p.remove_meta(&"frost_lift")
		p.vel = Vector3.DOWN * 0.38
		p.g = SolidPieces.rf("fly.gravity")
		p.g_after = 0.0


func _shelf() -> void:
	var raised := spec.form == "raise"
	var foot := base
	base = Vector3.INF
	var height := float(cfg.shelf_h if raised else cfg.wall_y)
	var top := foot + UP * height
	var dir := flat_aim()
	var width := float(cfg.shelf_m if raised else cfg.wall_span_m)
	var depth := float(cfg.shelf_depth_m if raised else cfg.wall_depth_m)
	var seam := Vector3.INF
	# Scan for a vertical face only. A wall receives a proper usable
	# ledge. In the open the same ice can only hang for its own time.
	if raised:
		var search := float(cfg.shelf_radius_m)
		for i in 12:
			var edge := top + flat_aim().rotated(UP, TAU * i / 12.0) * search
			var query := PhysicsRayQueryParameters3D.create(top, edge, VoxelPart.LAYER_WORLD)
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider is AnimatableBody3D or absf(float(hit.normal.y)) > 0.22:
				continue
			search = top.distance_to(hit.position)
			seam = hit.position
			dir = -(hit.normal as Vector3).slide(UP).normalized()
		if seam.is_finite():
			top = seam - dir * (depth * 0.5 + 0.02)
	var centre := foot + UP * 0.94
	var reach := float(cfg.shelf_radius_m) if raised else float(cfg.wall_touch_m)
	# The pressure at the birth of the shelf still reaches a target
	# before the new physical support can screen the ray to it.
	for row_: Array in near(centre, reach):
		var p: VoxelPart = row_[2]
		_hit(row_[0], p, p.global_position, centre.direction_to(p.global_position))
	var s := Shelf.new()
	if not s.build(self, top, Basis.looking_at(dir, UP), Vector3(width, float(cfg.shelf_thick_m), depth), "ledge" if raised else "rising"):
		return
	shelf = s
	shelf.anchor = seam
	note("shelf", top)
	cue("ice_grow", top)


func _deck(dt: float) -> void:
	if age >= shelf.expires:
		shelf.drop()
	if shelf.falling:
		if shelf.descend(dt):
			splash(shelf.top, UP, 19, 2.8, 0.081, Art.SHARD)
			shelf = null
		return
	if shelf.role == "rising" and not shelf.anchor.is_finite():
		var delta := UP * float(cfg.wall_lift_mps) * dt
		if not shelf.move(delta, dt):
			shelf.anchor = shelf.top
			note("fixed", shelf.top)
			cue("ice_grow", shelf.top)
	else:
		shelf.move(Vector3.ZERO, dt)


func fallen(a: Bond) -> void:
	if not is_instance_valid(a.f) or a.f == source or not a.f.alive or a.f is Creature:
		return
	var high := a.f.torso.global_position.y
	if high - a.start.y >= float(cfg.fall_m):
		landings.append({"f": a.f, "high": high, "until": age + 1.55, "fast": 0.0})


func _landing(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or age > float(q.until) or not home.can_hit(q.f):
		landings.erase(q)
		return
	var f: Fighter = q.f
	var pos := f.torso.global_position
	var height := float(q.high) - pos.y
	q.fast = maxf(float(q.fast), -f.torso.linear_velocity.y)
	var shin := leg(f)
	if not is_instance_valid(shin):
		return
	var floor_ := ground(shin.global_position, 1.0)
	if not floor_.is_finite() or shin.low_y() - floor_.y > 0.14 or height < float(cfg.fall_m) or float(q.fast) < 2.35:
		return
	landings.erase(q)
	var gain := clampf(height / float(cfg.landing_cap_m), 0.0, 1.0)
	var h := blow(f, shin, shin.global_position, Vector3.DOWN, budget * gain * float(cfg.landing_k), "gravity", "blunt")
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		note("fall", height)
		cue("impact_floor", floor_)
		splash(floor_, UP, 10, 1.45, 0.052, Art.SHARD)


func work(dt: float) -> void:
	if retired:
		return
	if base.is_finite() and age >= float(cfg.wall_arm_s):
		_shelf()
	if shelf != null:
		_deck(dt)
	stream_at = stream(dt)
	if not stream_at.is_empty() and age >= _next:
		_next = age + float(cfg.beam_s)
		var h: Dictionary = stream_at.hit
		if not h.is_empty() and h.get("fighter") != null:
			_hit(h.fighter, h.part, stream_at.to, stream_at.dir)
	var f := sprung(true)
	if f != null:
		var centre: Vector3 = trap.at + UP * 0.22
		var p := brushes(f, centre, float(trap.r) + 0.33)
		if p != null and sees(centre, p.global_position):
			trap.clear()
			_hit(f, p, p.global_position, centre.direction_to(p.global_position))
			splash(centre, UP, 21, 3.8, 0.091, Art.SHARD)
	for a: Bond in lifted.duplicate():
		a.step(dt)
		if a.done:
			lifted.erase(a)
	for q: Dictionary in loose.duplicate():
		_loose(q, dt)
	for q: Dictionary in landings.duplicate():
		_landing(q)


func _end_at(at: Vector3, r: float, thaw: bool) -> void:
	for a: Bond in lifted:
		if not a.done and is_instance_valid(a.f) and (a.at.distance_to(at) <= r or brushes(a.f, at, r) != null):
			a.release()
			note("thawed" if thaw else "grounded", at)
	for q: Dictionary in loose.duplicate():
		if at.distance_to(q.at) <= r + 0.17:
			_put_back(q)
	if shelf != null and shelf.closest(at).distance_to(at) <= r:
		if thaw:
			shelf.close()
			shelf = null
			note("thawed", at)
		else:
			shelf.drop()
	if base.is_finite() and base.distance_to(at) <= r + 0.49:
		base = Vector3.INF
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "gravity":
		_end_at(at, r, false)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.state = SolidPieces.GONE
			cue("steam_hiss", p.pos)
			note("melted", p.pos)
	_end_at(at, r, true)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, trap.r):
		return trap.at
	if base.is_finite() and near_flat(base, at, float(cfg.shelf_radius_m)):
		return base
	return Vector3.INF


func ice_points() -> Array:
	return [shelf.top] if shelf != null else []


func paint(out: Array) -> void:
	Art.paint(self, out)


func retire() -> void:
	super()
	for a: Bond in lifted:
		a.release()
	for q: Dictionary in loose.duplicate():
		_put_back(q)
	if shelf != null:
		shelf.close()
		shelf = null
	lifted.clear()
	landings.clear()
	trap.clear()
	stream_at.clear()
	coat = 0.0
	held = -1.0
	base = Vector3.INF


func _exit_tree() -> void:
	retire()
	super()
