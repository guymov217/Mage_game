extends "res://scripts/duel/pairs/coal_well.gd"
## The ball collapses where it actually stopped. Nothing orbits a cursor.
var _drew := {}
var _harvested := 0


func bolt() -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("fire", budget, _land, Hearth.flight.bind(calm), ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.can_sever = false
	cue("fire_wave", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")) and not _impact(hit.fighter, hit.part, hit.at, hit.dir, 1.0):
		return
	var at: Vector3 = hit.at + hit.normal * 0.13
	if hit.get("floor", false):
		at += UP * 0.24
	# Keep the actual impact height, including a wall strike.
	_point(at - UP * 0.86, float(cfg.bolt_m), 0.82, 0.0)
	if not marks.is_empty():
		marks.back()["contact"] = at
	note("collapsed", at)


func opened(q: Dictionary) -> void:
	if q.has("contact"):
		q.mid = q.contact
	var floor_at := ground(q.mid)
	if floor_at.is_finite():
		q.at = floor_at
	if spec.form == "raise":
		q["drift"] = flat_aim()
		var closest := float(cfg.seek_m)
		for f: Fighter in others():
			if not ready_for(f) or not sees(q.mid, f.torso.global_position):
				continue
			var v: Vector3 = f.torso.global_position - q.mid
			if v.length() < closest:
				closest = v.length()
				q.drift = v.slide(UP).normalized()


func cooling(q: Dictionary, dt: float) -> void:
	if q.has("drift"):
		var next: Vector3 = q.mid + (q.drift * float(cfg.drift_mps) + UP * 0.29) * dt
		if sees(q.mid, next):
			q.mid = next
			q.at = next - UP * 0.86
	q.hot = clampf((float(q.end) - age) * 2.82, 0.0, 1.0)


func scene(q: Dictionary) -> void:
	# Pull spent matter. Never turn a prop, pickup or a second spell's
	# live missile into a new hit. Spread a small work budget across bays.
	if _harvested != Engine.get_physics_frames():
		_harvested = Engine.get_physics_frames()
		_drew.clear()
	for p: SolidPieces.Piece in court.solid.pieces:
		if _drew.size() >= int(cfg.rubble_n):
			break
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.energy or p.hits < 1 or p.mass_kg > 8.0 or _drew.has(p.id):
			continue
		var delta: Vector3 = q.mid - p.pos
		if delta.length() > float(cfg.radius_m) or delta.length() < 0.14 or not sees(p.pos, q.mid):
			continue
		_drew[p.id] = true
		var pull := delta.normalized()
		p.vel = p.vel.move_toward(pull * 2.24 + pull.cross(UP) * 0.83, 1.38)
		p.state = SolidPieces.LOOSE
		note("debris", p.id)
	for rock: Variant in Breakable.pieces:
		if _drew.size() >= int(cfg.rubble_n):
			break
		if not is_instance_valid(rock) or not rock is Breakable.Piece or rock.freeze or rock.is_queued_for_deletion():
			continue
		if rock.get_parent() != court or rock.has_meta(&"hour_debris") or _drew.has(rock.get_instance_id()):
			continue
		var toward: Vector3 = q.mid - rock.global_position
		if toward.length() > float(cfg.radius_m) or toward.length() <= 0.21:
			continue
		var ray := PhysicsRayQueryParameters3D.create(rock.global_position, q.mid, MASK, [rock.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			_drew[rock.get_instance_id()] = true
			rock.apply_central_impulse(toward.normalized() * minf(0.87 * rock.mass, 2.25))
			note("debris", rock.get_instance_id())


func water(at: Vector3, r: float) -> void:
	super(at, r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			splash(p.pos, p.vel.cross(UP).normalized() + UP * 0.51, 14, 3.4, 0.076, [Hearth.SMOKE, Hearth.WHITE], 0.68)
			cue("steam_hiss", p.pos)
			note("quenched", p.pos)
