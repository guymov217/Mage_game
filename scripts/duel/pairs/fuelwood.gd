extends "res://scripts/duel/pairs/measured_cast.gd"
## Fire before Size. More fabric means more fuel at this exact point.
## The real prop fire owns ignition and charring. Only its extra volume
## is ours to remove. Raised planks are cover, not repeated damage zones.
var embers := {}
var timbers := []
const GROWN_PACE := 0.83
const TimberPath := preload("res://scripts/duel/pairs/open_grave_exit.gd")
var _board_serial := 0
var _board_slot: SpellFx
var _board_reserved := false
var lit_props := {}


func received(f: Fighter, p: VoxelPart, at: Vector3, _d: Vector3, k: float) -> void:
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet"):
		note("damp")
		return
	var heat := float(cfg.heat) * (Tuning.f("combo.payload_share") * load_k(k) if distance_body else k * k)
	heat = minf(heat, 0.78)
	if f is Creature:
		if is_instance_valid(Matter.current):
			Matter.current.add_part(p, "heat", heat)
	elif not ClothLayer.ignite(f, p, at, heat):
		Fire.add_spot(p, "fire", Tuning.f("matter.burn_spot_s") * heat, at)
	embers[f.get_instance_id()] = {"p":p, "f":f, "lp":p.to_local(at), "end":age + Tuning.f("matter.burn_spot_s") * heat}
	note("fuel", heat)
	cue("impact_floor", at)


func _stride_limit(q: Dictionary) -> float:
	return GROWN_PACE if q.k > 1.0 else 1.0


func on_size(q: Dictionary, _dt: float) -> void:
	if q.k > 1.0 and q.f != source and not q.f is Creature:
		q.f.slow(0.051, GROWN_PACE)


func _catch(b: Breakable, at: Vector3, k: float) -> void:
	if not is_instance_valid(b) or b.broken or b.kind not in ["wood","paper","straw","cloth"] or not is_instance_valid(Matter.current):
		return
	if lit_props.has(b.pid) or b.has_meta(&"measured_palisade") or lit_props.size() >= int(cfg.damage_n):
		return
	var m := Matter.current
	var prev := float(m.surface.fires.get(b.pid, {}).get("life", 0.0))
	m.surface.contact(m, b, at, 0.69, 0.0)
	if not m.surface.fires.has(b.pid) or not m.prop_state(b).burning:
		return
	var fire: Dictionary = m.surface.fires[b.pid]
	var duration := Tuning.f("matter.burn_spot_s") * (Tuning.f("combo.payload_share") if distance_body else k * k)
	fire.life = maxf(prev, duration)
	lit_props[b.pid] = b
	note("burning_prop", b.pid)
	if not distance_body and k > 1.0:
		var box := Growth.box_of(b)
		var base := box.get_center() + UP * box.size.y * 0.5
		if box.size.length() < 4.1 and box.size.y >= 0.16 and box.size.y < 1.84:
			_timber(base, clampf(box.size.y * (k - 1.0), 0.22, 0.83), clampf(box.size.x * k, 0.41, 1.72), b)


func world_contact(at: Vector3, prop: Breakable, _k: float) -> void:
	_catch(prop, at, step_k())


func _around(at: Vector3, radius: float, burning_only: bool) -> void:
	if not is_instance_valid(Matter.current):
		return
	for b: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(b) or b.broken or b.kind not in ["wood","paper","straw","cloth"] or not court.is_ancestor_of(b):
			continue
		if b.global_position.distance_to(at) > radius + 2.3 or (burning_only and not Matter.current.surface.fires.has(b.pid)):
			continue
		var box := Growth.box_of(b)
		var nearest := at.clamp(box.position, box.end)
		if nearest.distance_to(at) > radius:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at, nearest, MASK, [b.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			_catch(b, nearest, step_k())


func _wall_room() -> bool:
	if _board_reserved:
		return is_instance_valid(_board_slot) and not _board_slot.done and not _board_slot.is_queued_for_deletion()
	_board_reserved = true
	_board_slot = SpellFx.new()
	_board_slot.name = "FuelwoodScreen"
	add_child(_board_slot)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null:
		spells._track_wall(ev.slot, _board_slot)
	return true


func _timber(foot: Vector3, height: float, width: float, host: Breakable = null) -> void:
	if timbers.size() >= int(cfg.damage_n) or not sees(foot + UP * 0.059, foot + UP * height):
		return
	for f: Fighter in Growth.bodies():
		if is_instance_valid(f) and is_instance_valid(f.torso) and flat_gap(f, foot) < width * 0.56 + 0.37:
			return
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, 0.31)
	var yaw := atan2(flat_aim().x, flat_aim().z)
	# Test the oriented solid at the moment it rises. A torso or centre
	# ray alone misses crossed limbs, side walls and loose rolling cover.
	# Lift only the lower face a hair to clear the supporting floor.
	var space := PhysicsShapeQueryParameters3D.new()
	var trial := BoxShape3D.new()
	trial.size = box.size + Vector3(0.034, -0.026, 0.034)
	space.shape = trial
	space.transform = Transform3D(Basis(UP, yaw), foot + UP * (height * 0.5 + 0.013))
	space.collision_mask = TimberPath.SOLID
	space.margin = 0.0
	if not get_world_3d().direct_space_state.intersect_shape(space, 1).is_empty():
		return
	if host == null and not _wall_room():
		return
	var b := Breakable.make(court, "", "wood", court.to_local(foot + UP * height * 0.5), yaw, box, Vector3.ZERO, [], {}, false, 0.55)
	# Breakable.all shrinks when a plank crumbles. Fire, charring and
	# wetness use persistent prop ids, so never reuse that array index.
	b.pid = 130000000 + posmod(int(cast_id), 1000000) * 32 + _board_serial
	_board_serial += 1
	b.local_box = AABB(-box.size * 0.5, box.size)
	b.has_chunk_model = false
	b.set_meta(&"measured_palisade", true)
	b.set_meta(&"cover", true)
	timbers.append({"b":b, "at":foot, "h":height, "w":width, "born":age, "end":age + float(cfg.zone_s) * step_k(), "old":host, "free":host == null})
	note("palisade", b)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["wall","raise"]:
		_timber(q.at, (1.77 if spec.form == "raise" else 1.26) * step_k(), float(cfg.panel_m))
	elif spec.form == "nova":
		_around(q.at + UP * 0.66, q.r, true)
	q.end = age + 0.17


func burst() -> void:
	super()
	if not distance_body:
		_around(ev.tip + flat_aim() * 1.63, 1.82, false)


func _ash(q: Dictionary) -> void:
	timbers.erase(q)
	if is_instance_valid(q.b) and not q.b.broken:
		q.b.collision_layer = 0
		q.b.away()
	note("spent_wood")


func upkeep(_dt: float) -> void:
	for q: Dictionary in timbers.duplicate():
		if age >= float(q.end) or not is_instance_valid(q.b) or q.b.broken or (q.free and not _wall_room()) or (not q.free and (not is_instance_valid(q.old) or q.old.broken or not is_instance_valid(Matter.current) or not Matter.current.prop_state(q.old).burning)):
			_ash(q)
	for id: int in embers.keys():
		var q: Dictionary = embers[id]
		if age >= float(q.end) or not is_instance_valid(q.p) or q.p.severed or q.p.missing:
			embers.erase(id)


func reverse_at(at: Vector3, r: float) -> void:
	for q: Dictionary in timbers.duplicate():
		if at.distance_to(q.at + UP * q.h * 0.5) < r + q.h * 0.5:
			_ash(q)


func water(at: Vector3, r: float) -> void:
	disperse(at, r)
	reverse_at(at, r)
	for b: Breakable in lit_props.values():
		if is_instance_valid(b) and not b.broken and is_instance_valid(Matter.current):
			var box := Growth.box_of(b)
			if at.distance_to(at.clamp(box.position, box.end)) <= r:
				Matter.current.surface.contact(Matter.current, b, at, 0.0, 1.0)
	for id: int in embers.keys():
		var q: Dictionary = embers[id]
		if is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at) <= r + 0.24:
			Matter.douse_part(q.p)
			embers.erase(id)
			note("doused")


func extra() -> bool:
	return not timbers.is_empty() or not embers.is_empty()


func stop_all() -> void:
	if is_instance_valid(_board_slot) and not _board_slot.done:
		_board_slot.finish_now()
	for q: Dictionary in timbers.duplicate():
		_ash(q)
	embers.clear()


func details(out: Array) -> void:
	for q: Dictionary in timbers:
		if is_instance_valid(q.b):
			Dial.logs(out, q, flat_aim().cross(UP), 0.0 if quiet else age)
	for q: Dictionary in embers.values():
		if is_instance_valid(q.p):
			Dial.tongue(out, q.p.to_global(q.lp), 0.39, 0.0 if quiet else age)
