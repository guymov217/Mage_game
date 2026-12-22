extends RefCounted
## Optional co-op panel. Every sample stands alone. Only a currently
## visible creature and its already drawn ground circle can be published.
## Never call beasts.capture() here: that advances scar replication.
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
const MASK := VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE
const AREA := Rect2(-11.0, -10.2, 22.0, 20.4)
const KINDS := ["alchemy_toad", "living_bell", "glyph_moth", "mirror_double", "forgotten_lecturer", "moth_mother"]
const PHASES := ["battle", "rest", "entry"]
const HEADER := 2 # wave and phase
const ROW := 12 # kind, height (dm), body xz, circle radius and centre xz (cm)
const LIMIT := HEADER + 4 * ROW


static func _inside(p: Vector2) -> bool:
	return absf(p.x) <= AREA.end.x and absf(p.y) <= AREA.end.y


static func _visible(cam: MagisterCam, at: Vector3, cover: Array[Node], body: Creature = null, in_frame := true) -> bool:
	# Match BeastView's body, rubble, smoke and spell occlusion on the
	# authority. Never move, select or recompute a player's camera.
	if in_frame and not cam.is_position_in_frustum(at):
		return false
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, at, MASK, cam.own_rids())
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and not (body != null and hit.collider is VoxelPart and hit.collider.fighter == body):
		return false
	for field in cover:
		if field.obscures(cam.global_position, at):
			return false
	return true


static func _circle(cam: MagisterCam, mark: Vector2, cover: Array[Node], a: Creature) -> bool:
	# A wizard's own feet often lie just below the screen. Require a
	# clear centre AND a visible tooth of BeastMarks' actual perimeter.
	var centre := Vector3(mark.x, 0.075, mark.y)
	var body := a if a.cid == "living_bell" else null
	if not _visible(cam, centre, cover, body, false):
		return false
	for axis: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		if _visible(cam, centre + axis * float(a.memory.radius), cover):
			return true
	return false


static func capture(m: DuelMatch, area: Rect2) -> PackedByteArray:
	var data := PackedByteArray()
	if area != AREA or m.opts.arena != "courtyard" or not m.opts.coop or m.opts.teams \
			or not m.opts.get("dedicated", false) or m.opts.get("replica", false) or m.opts.get("ranked", false) \
			or m.score.size() not in [2,3,4] or m.round_i != 1 or m.phase != "fight" or m.decided or m.court.rules.over:
		return data
	var rules: Variant = m.coop_rules
	if rules == null or rules.stage not in PHASES or rules.wave < 1 or rules.wave > 10:
		return data
	data.append(rules.wave)
	data.append(PHASES.find(rules.stage))
	if rules.stage != "battle" or rules.beasts.active.is_empty():
		return data
	var cover: Array[Node] = [m.court.matter]
	for field in m.court.get_node("DuelSpells").get_children():
		if field.has_method("obscures") and not field.is_queued_for_deletion():
			cover.append(field)
	for a: Creature in rules.beasts.active:
		if data.size() >= LIMIT or not is_instance_valid(a) or not a.alive or a.cid not in KINDS:
			continue
		var p := a.pos()
		if not p.is_finite() or p.y < 0 or p.y > 12 or not _inside(Vector2(p.x,p.z)):
			continue
		var seen := false
		var warning := false
		var s := a.memory
		var mark := Vector2.ZERO
		var active := float(s.warn_until) > m.clock
		if active:
			mark = Vector2(s.aim.x, s.aim.z)
			active = _inside(mark)
		for seat in m.score.size():
			var cam := m.cams[seat] as MagisterCam
			if m.is_out(seat) or not is_instance_valid(cam) or not cam.is_inside_tree() \
					or not is_instance_valid(cam.wizard) or cam.wizard != m.wizard(seat) or not _visible(cam, p, cover, a):
				continue
			seen = true
			# Require the same live viewpoint for the public ground mark.
			if not active:
				break
			if _circle(cam, mark, cover, a):
				warning = true
				break
		if not seen:
			continue
		var off := data.size()
		data.resize(off + ROW)
		data[off] = KINDS.find(a.cid)
		data[off + 1] = roundi(p.y * 10)
		data.encode_s16(off + 2, roundi(p.x * 100))
		data.encode_s16(off + 4, roundi(p.z * 100))
		data.encode_u16(off + 6, roundi(s.radius * 100) if warning else 0)
		data.encode_s16(off + 8, roundi(mark.x * 100) if warning else 0)
		data.encode_s16(off + 10, roundi(mark.y * 100) if warning else 0)
	return data


static func _xz(data: PackedByteArray, off: int) -> Vector2:
	return Vector2(data.decode_s16(off), data.decode_s16(off + 2)) / 100.0


## Feed has already checked scene, roster and score types.
static func valid(packet: Dictionary) -> bool:
	var data: Variant = packet.wave
	if not packet.coop or packet.teams or packet.arena != "courtyard" or packet.area != AREA \
			or packet.round != 1 or not packet.has("scene") or not data is PackedByteArray \
			or data.size() < HEADER or data.size() > LIMIT or (data.size() - HEADER) % ROW != 0:
		return false
	var number: int = data[0]
	if number < 1 or number > 10 or data[1] >= PHASES.size():
		return false
	var phase: String = PHASES[data[1]]
	if (phase != "battle" and data.size() != HEADER) or (phase == "entry" and number != 1) \
			or (phase == "rest" and number == 10) or packet.score.count(number if phase == "rest" else number - 1) != packet.score.size():
		return false
	var boss := false
	for off in range(HEADER, data.size(), ROW):
		if data[off] >= KINDS.size() or data[off+1] > 120 or not _inside(_xz(data, off + 2)):
			return false
		var cid: String = KINDS[data[off]]
		if cid in Beasts.BOSSES:
			if boss or number != (5 if cid == "forgotten_lecturer" else 10):
				return false
			boss = true
		var radius: int = data.decode_u16(off + 6)
		var point := _xz(data, off + 8)
		if radius == 0:
			if point != Vector2.ZERO:
				return false
		else:
			var metres := float(Beasts.CAST_RADIUS[cid]) if cid in Beasts.CAST_RADIUS else Tuning.f(Beasts.RADII[cid])
			if radius != roundi(metres * 100) or not _inside(point):
				return false
	return true


static func read(data: PackedByteArray) -> Dictionary:
	var enemies := []
	for off in range(HEADER, data.size(), ROW):
		var p := _xz(data, off + 2)
		enemies.append({"kind":data[off], "pos":Vector3(p.x, data[off+1] / 10.0, p.y),
			"radius":data.decode_u16(off + 6) / 100.0, "at":_xz(data, off + 8)})
	return {"wave":data[0], "phase":PHASES[data[1]], "enemies":enemies}
