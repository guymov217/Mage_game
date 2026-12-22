extends RefCounted
## Optional miniature for the existing public gallery frame. Each sample is
## self-contained so a late join or a lost datagram never needs a keyframe.
## No resource paths, identifiers, aim points, strokes or fighter transforms.
const SCHOOLS := ["fire","water","earth","air","ice","lightning","telekinesis"]
const MAX_COVER := 30
const MAX_SHOTS := 8
const HEADER := 2  # cover count, shot count
const POSE := 3    # torso elevation (cm), visible facing (1/256 turn)
const PROP := 8    # xz (cm), yaw, width/height/depth (5 cm), width 0 = pillar
const SHOT := 13   # two observed xyz (cm), school index. Equal points = bolt
const LIMIT := HEADER + 8*POSE + MAX_COVER*PROP + MAX_SHOTS*SHOT


static func _cm(value: float) -> int:
	return clampi(roundi(value*100.0), -32767, 32767) if is_finite(value) else 0


static func _angle(value: float) -> int:
	return posmod(roundi(value*256.0/TAU), 256) if is_finite(value) else 0


## The Library can have 46 props. Keep the eight obstacles inside the
## nave ahead of the scenery behind the parapet. Wall racks share an xz
## footprint across two storeys, so include both levels before the rail.
## This only prioritizes existing public shapes within the same budget.
static func _cover(m: DuelMatch) -> Array:
	var props := m.court.columns + m.court.low_walls
	if m.opts.arena=="library" and m.court.get("hall") is GreatLibrary:
		var hall := m.court.get("hall") as GreatLibrary
		props.append_array(hall.nave_props)
		for item in hall.props:
			if is_instance_valid(item) and item.model in ["lib_shelf_wall","lib_shelf_gallery","lib_shelf_end"]:
				props.append(item)
	props.append_array(m.court.screens)
	return props


static func capture(m: DuelMatch) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(LIMIT)
	data.fill(0)
	var at := HEADER
	for slot in m.score.size():
		var w := m.wizard(slot)
		data.encode_s16(at, _cm(w.f.torso.global_position.y) if is_instance_valid(w.f.torso) else 0)
		data[at+2] = _angle(w.face_yaw)
		at += POSE
	# These three short lists omit the thousands of masonry pieces. Library
	# tables and cases also occur in its general props list, so deduplicate.
	var seen := {}
	for prop in _cover(m):
		if not is_instance_valid(prop) or prop.broken or seen.has(prop):
			continue
		var collider: CollisionShape3D = prop.whole_shape
		var extent: Vector3
		var centre: Vector3
		var yaw: float
		if is_instance_valid(collider):
			if collider.disabled or not collider.is_inside_tree():
				continue
			var shape := collider.shape
			if shape is BoxShape3D:
				extent = shape.size
			elif shape is CylinderShape3D:
				extent = Vector3(0, shape.height, 2*shape.radius)
			else:
				continue
			centre = collider.global_position
			yaw = collider.global_rotation.y
		elif m.opts.arena=="library" and prop.model=="lib_bookcase" and prop.is_inside_tree() \
				and prop._assembled and not prop._chunks.is_empty():
			# LibraryDuel swaps a chipped case's single box for individual
			# chunks on the first blow. Report the standing case's envelope
			# from its actual tilted foot until it breaks. No chip data.
			extent = GreatLibrary.CASE_SIZE
			centre = prop.global_transform * (Vector3.UP*extent.y*0.5)
			yaw = prop.global_rotation.y
		else:
			continue
		seen[prop] = true
		data.encode_s16(at, _cm(centre.x))
		data.encode_s16(at+2, _cm(centre.z))
		data[at+4] = _angle(yaw)
		for k in 3:
			data[at+5+k] = 0 if extent[k]==0 else clampi(roundi(extent[k]*20), 1, 255)
		at += PROP
		data[0] += 1
		if data[0] == MAX_COVER:
			break
	var director := m.court.get_node_or_null("VfxDirector") as VfxDirector
	if director != null:
		for fx: SpellFx in director.effects:
			if not is_instance_valid(fx) or fx.done or fx.school not in SCHOOLS or not fx.has_meta("spell_form"):
				continue
			var a: Vector3
			var b: Vector3
			if fx is BeamFx and fx.front>0.0 and fx.phase not in ["charge","tail"]:
				a = fx.tip()
				b = a + fx.beam_dir * fx.front
			elif fx.form=="bolt" and fx.phase=="travel" and is_instance_valid(fx._body):
				a = fx._body.global_position
				b = a
			else:
				continue
			if not a.is_finite() or not b.is_finite():
				continue
			for k in 3:
				data.encode_s16(at+2*k, _cm(a[k]))
				data.encode_s16(at+6+2*k, _cm(b[k]))
			data[at+12] = SCHOOLS.find(fx.school)
			at += SHOT
			data[1] += 1
			if data[1] == MAX_SHOTS:
				break
	data.resize(at)
	return data


static func valid(data: Variant, seats: int) -> bool:
	if not data is PackedByteArray or data.size()<HEADER or data[0]>MAX_COVER or data[1]>MAX_SHOTS:
		return false
	var at := HEADER + seats*POSE
	if data.size()!=at+data[0]*PROP+data[1]*SHOT:
		return false
	for i in data[0]:
		if data[at+6]==0 or data[at+7]==0:
			return false
		at += PROP
	for i in data[1]:
		if data[at+12]>=SCHOOLS.size():
			return false
		at += SHOT
	return true


static func _point(data: PackedByteArray, at: int) -> Vector3:
	return Vector3(data.decode_s16(at),data.decode_s16(at+2),data.decode_s16(at+4))*0.01


static func read(data: PackedByteArray, seats: int) -> Dictionary:
	var frame := {"poses":[],"cover":[],"shots":[]}
	var at := HEADER
	for i in seats:
		frame.poses.append(Vector2(data.decode_s16(at)*0.01, data[at+2]*TAU/256.0))
		at += POSE
	for i in data[0]:
		var base := Vector3(data.decode_s16(at),0,data.decode_s16(at+2))*0.01
		var extent := Vector3(data[at+5],data[at+6],data[at+7])*0.05
		frame.cover.append([base, data[at+4]*TAU/256.0, extent])
		at += PROP
	for i in data[1]:
		frame.shots.append([_point(data,at),_point(data,at+6),SCHOOLS[data[at+12]]])
		at += SHOT
	return frame
