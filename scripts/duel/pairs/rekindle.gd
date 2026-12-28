extends "res://scripts/duel/pairs/ember_hour.gd"
## Every tick belongs to a material cell or to a struck piece of world.
## A dry roll can put out the first light without erasing the memory.
var wick := []
var fired_once := {}
var stepped := false
var scrambled := false
var dark_until := -1.0
var saved_coat := 0.0
var kissed := {}
var ash_seen := []
var beam_at := Vector3.INF


func _schedule(q: Dictionary) -> void:
	if scrambled or retired or (q.kind in ["floor", "wall", "post"] and wick.size() >= int(cfg.marks_n)):
		return
	q.due = age + Tuning.f("combo.time.replay_s")
	wick.append(q)
	note("ticking", q.kind)


func _fuel(at: Vector3, r: float) -> void:
	var ball := SphereShape3D.new()
	ball.radius = r
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = ball
	check.transform = Transform3D(Basis.IDENTITY, at)
	check.collision_mask = MASK
	for h: Dictionary in get_world_3d().direct_space_state.intersect_shape(check, 20):
		var b := Growth.fuel_of(h.collider)
		if b == null:
			continue
		var bounds := Growth.box_of(b)
		var a := at.clamp(bounds.position, bounds.end)
		if sees(at, a.lerp(at, 0.08)):
			heat_prop(b, a)


func heat_prop(col: Object, at: Vector3) -> void:
	var b := Growth.fuel_of(col)
	if not is_instance_valid(Matter.current) or b == null or b.broken or kissed.has(b.get_instance_id()):
		return
	kissed[b.get_instance_id()] = true
	Matter.current.contact_prop(b, at, "fire", null, spec.power)
	if Matter.current.prop_state(b).burning:
		_schedule({"kind":"wood", "host":b, "lp":b.to_local(at), "r":0.33, "at":at})
		note("kindled", b)


func _ash(at: Vector3, radius: float, kind := "floor") -> void:
	if not at.is_finite() or home.soaked(at) or ash_seen.size() >= int(cfg.marks_n):
		return
	var ray := PhysicsRayQueryParameters3D.create(at + UP * 0.13, at - UP * 0.18, MASK)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or not floor_hit.collider is Node3D:
		return
	var host := floor_hit.collider as Node3D
	var a: Vector3 = floor_hit.position
	for prior: Dictionary in ash_seen:
		if prior.id == host.get_instance_id() and prior.lp.distance_to(host.to_local(a)) < 0.42:
			return
	ash_seen.append({"id":host.get_instance_id(), "lp":host.to_local(a)})
	home.scar.mark(a, minf(radius, 0.69), "char")
	flash(a + UP * 0.078, minf(radius, 0.56))
	_schedule({"kind":kind, "host":host, "lp":host.to_local(a), "r":radius, "at":a})
	_fuel(a + UP * 0.47, radius)


func touch_down(at: Vector3, _d: Vector3) -> void:
	var spot := ground(at)
	if spot.is_finite():
		_ash(spot, float(cfg.patch_m))


func spring(at: Vector3, radius: float, kind: String) -> void:
	if kind != "wall":
		_ash(at, radius, "post" if kind == "raise" else "floor")


func plume(cone: bool) -> void:
	var n := 7 if cone else 13
	var foot := feet_point()
	var r := float(cfg.burst_m) if cone else float(cfg.nova_m)
	for i in n:
		var turn := deg_to_rad(float(cfg.half_deg)) * (i / 3.0 - 1.0) if cone else TAU * i / n
		var d := flat_aim().rotated(UP, turn)
		for dist: float in ([0.39, 0.81] if cone else [0.72]):
			var at := ground(foot + d * r * float(dist))
			if at.is_finite() and sees(foot + UP * 0.57, at + UP * 0.28):
				_ash(at, float(cfg.patch_m) * 1.14)


func spray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < beat_at:
		return
	beat_at = age + float(cfg.beat_s)
	var hit: Dictionary = jet.hit
	if is_instance_valid(hit.get("fighter")):
		receive(hit.fighter, hit.part, jet.to, jet.dir)
		if blocked.has(hit.fighter.get_instance_id()):
			return
	elif not hit.is_empty():
		heat_prop(hit.get("collider"), jet.to)
	# Project the traced segment onto the actual floor. Never redraw a
	# fresh timer on material already in the path of this Beam.
	if beam_at.is_finite() and beam_at.distance_to(jet.to) < 0.57:
		return
	beam_at = jet.to
	var a: Vector3 = jet.from
	var b: Vector3 = jet.to
	var count := clampi(ceili(a.distance_to(b) / 0.86), 1, 18)
	for i in count:
		var pos := a.lerp(b, (i + 1.0) / count)
		var spot := ground(pos)
		if spot.is_finite() and absf(pos.y - spot.y) < 2.3:
			_ash(spot, float(cfg.patch_m) * 0.87)


func receive(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if dark_until > age:
		return
	var fresh := supports(f)
	super(f, p, at, d)
	if fresh and struck.has(f.get_instance_id()) and spec.form == "wall" and not stepped:
		stepped = true
		for q: Dictionary in line:
			_ash(q.at, float(q.r), "wall")


func _cloth_patch(f: Fighter, p: VoxelPart, at: Vector3, heat: float) -> Dictionary:
	if not ClothLayer.on() or f is Creature:
		return {}
	var surf := ClothLayer.surface(p)
	if surf == null:
		return {}
	var snap := ClothLayer._snap(surf, p.to_local(at))
	# A blunt contact can open a little of the cloth before its fire
	# catches. Use the surviving edge within the actual ignition radius.
	var idx := -1
	var best := INF
	for i in surf.lay.near(snap, Tuning.f("cloth.ignite_m")):
		if surf.opened(i) or not surf.is_cloth(i):
			continue
		var gap: float = surf.lay.pos[i].distance_squared_to(snap)
		if gap < best:
			idx = i
			best = gap
	if idx < 0:
		return {}
	if surf.wet_of(idx) >= Tuning.f("cloth.wet_stop") or surf.has(idx, ClothSurface.FROZEN):
		return {"damp":true}
	# A short front puts the char in the actual surface texture. Keep
	# that cell, even if a roll kills the front before the tick.
	surf.set_char(idx, maxf(surf.char_of(idx), 0.12))
	var c: Vector3 = surf.lay.pos[idx]
	ClothLayer.current._op(f, surf, "ignite", {"c":c, "heat":heat})
	return {"surf":surf, "cell":idx, "lp":c}


func fired(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	if wet_now(f, p):
		note("washed")
		return
	var heat := clampf(spec.power * SpellHits.damage_scale(ev.slot, f), 0.0, 1.14)
	if heat <= 0.0:
		return
	var strength := float(cfg.heat_k) * heat * Tuning.f("combo.payload_share") if q.late else float(cfg.hold_s) / Tuning.f("cloth.burn_s") * heat
	var patch := _cloth_patch(f, p, q.at, strength)
	if patch.has("damp"):
		note("washed")
		return
	if patch.is_empty() and not f is Creature:
		var spot := Fire.add_spot(p, "fire", Tuning.f("matter.burn_spot_s") * strength, q.at)
		if spot.is_empty():
			return
		var picked := p.voxels_within(spot.lp, p.vf * p.part_scale * 0.61, 1)
		if picked.is_empty():
			return
		patch = {"skin":picked[0], "lp":spot.lp}
	if q.late:
		note("caught", p)
		return
	q.merge(patch, true)
	q.kind = "cloth" if patch.has("surf") else "skin"
	q.r = 0.21
	q.heat = heat
	q.host = p
	_schedule(q)
	note("charred", p)


func _position(q: Dictionary) -> Vector3:
	if not is_instance_valid(q.host) or not q.host.is_inside_tree() or q.host.is_queued_for_deletion():
		return Vector3.INF
	if q.kind in ["skin", "cloth"]:
		if not live(q.p) or not is_instance_valid(q.f) or not home.can_hit(q.f):
			return Vector3.INF
		if q.has("surf") and (not q.surf.live() or q.surf.opened(q.cell) or q.surf.char_of(q.cell) <= 0.0):
			return Vector3.INF
		if q.has("skin") and not q.p.alive[q.skin]:
			return Vector3.INF
	elif q.host is Breakable and q.host.broken:
		return Vector3.INF
	return q.host.to_global(q.lp)


func _second(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	var id := f.get_instance_id()
	if fired_once.has(id) or not eligible(f) or wet_now(f, p) or Suture.friendly(self, f):
		note("washed")
		return
	if q.has("surf") and (q.surf.wet_of(q.cell) >= Tuning.f("cloth.wet_stop") or q.surf.has(q.cell, ClothSurface.FROZEN)):
		note("washed")
		return
	fired_once[id] = true
	var k := Tuning.f("combo.payload_share")
	var strength := float(cfg.heat_k) * float(q.heat) * k
	if q.has("surf"):
		ClothLayer.current._op(f, q.surf, "ignite", {"c":q.lp, "heat":strength})
	elif not f is Creature:
		Fire.add_spot(p, "fire", Tuning.f("matter.burn_spot_s") * strength, q.at)
	var h := blow(f, p, q.at, q.dir, budget * float(cfg.hit_k) * k, "fire")
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		eats(h, float(cfg.pit_m) * k)
		var dv := minf(float(home.room.limits().dv_mps), float(cfg.echo_push))
		if f is Creature:
			dv *= clampf(float(home.room.yields(f)), 0.0, 1.0)
		Knockback.push_only(f, dv * Knockback.body_mass(f), q.dir, q.at, "fire")
	flash(q.at, 0.58)
	note("relit", q.at)


func _return(q: Dictionary) -> void:
	var at: Vector3 = q.at
	if q.kind in ["skin", "cloth"]:
		_second(q)
		return
	if q.kind == "wood":
		if is_instance_valid(Matter.current) and float(Matter.current.prop_state(q.host).wet) < Tuning.f("matter.douse_wet"):
			Matter.current.contact_prop(q.host, at, "fire", null, spec.power * Tuning.f("combo.payload_share"))
			if Matter.current.prop_state(q.host).burning:
				flash(at, 0.56)
				note("wood_again")
		return
	if home.soaked(at):
		note("wet_ash")
		return
	var proof := PhysicsRayQueryParameters3D.create(at + UP * 0.102, at - UP * 0.11, MASK)
	var floor_now := get_world_3d().direct_space_state.intersect_ray(proof)
	if floor_now.is_empty() or floor_now.collider != q.host:
		return
	flash(at + UP * 0.091, minf(1.24, float(q.r)))
	note("rose", at)
	if q.kind == "post":
		flash(at + UP * 1.17, 0.7)
	for f: Fighter in others():
		if not supports(f) or not on_bed(f, at, float(q.r)):
			continue
		var p := leg(f)
		var d := at.direction_to(p.global_position)
		if not wet_now(f, p):
			impact_once(f, p, p.global_position, d, true)


func water(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r:
			p.vel = p.vel.rotated(UP, deg_to_rad(float(cfg.air_deg)))
			note("deflected")
	for q: Dictionary in wick:
		if q.at.distance_to(at) <= r and q.kind in ["cloth", "skin"] and is_instance_valid(q.p) and is_instance_valid(Matter.current):
			Matter.current.wet_part(q.p, 1.0)
	if coat > 0.0 and dark_until < 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		saved_coat = coat
		coat = 0.0
		dark_until = age + Tuning.f("combo.time.replay_s") if not scrambled else 0.0
		counters.clear()
		note("doused")
	elif dark_until >= 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		dark_until = 0.0
		coat = 0.0
		counters.clear()
		note("washed")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "chaos":
		return
	var touching := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			touching = true
	if (coat > 0.0 or dark_until > 0.0) and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		touching = true
	for q: Dictionary in wick:
		if q.at.distance_to(at) <= r:
			touching = true
	if touching:
		scrambled = true
		wick.clear()
		dark_until = 0.0
		note("scrambled")


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if dark_until > 0.0 and age >= dark_until:
		dark_until = 0.0
		if is_instance_valid(source) and source.alive and not Wet.wet(self, source) and not scrambled:
			coat = maxf(0.0, saved_coat - Tuning.f("combo.time.replay_s"))
			if coat > 0.0:
				note("coat_back")
				flash(source.torso.global_position, 0.54)
	for q: Dictionary in wick.duplicate():
		q.at = _position(q)
		if not q.at.is_finite():
			wick.erase(q)
			note("lost_ash")
		elif age >= float(q.due):
			wick.erase(q)
			_return(q)
	if stepped or spec.form == "raise":
		if age >= float(cfg.arm_s) and (stepped or not line.is_empty()):
			line.clear()


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in wick:
		if q.kind in ["floor", "wall", "post"] and near_flat(q.at, at, float(q.r)):
			return q.at
	return super(at)


func busy() -> bool:
	return super() or not wick.is_empty() or dark_until > 0.0


func retire() -> void:
	super()
	wick.clear()
	dark_until = 0.0


func paint(out: Array) -> void:
	super(out)
	Lantern.ticks(self, out)


func glows() -> Array:
	return Lantern.burning(self)
