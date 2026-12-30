extends RefCounted
## Collapse visits mouths in the same room. Only Space owners receive an
## Arcane contact. In particular, a nearby non-portal spell keeps running.
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE


static func clear(court: Courtyard,a: Vector3,b: Vector3,r: float) -> bool:
	if not b.is_finite() or b.distance_to(a)>r:
		return false
	var ray := PhysicsRayQueryParameters3D.create(a,b+UP*0.052,MASK)
	return court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func _points(row: Variant,points: Array) -> void:
	if row is Vector3:
		points.append(row)
	elif row is Dictionary:
		for key: String in ["at","exit","base","to"]:
			if row.get(key) is Vector3:
				points.append(row[key])
		if row.get("to") is Vector3 and row.has("h"):
			points.append(row.to+UP*float(row.h))
		elif row.get("to") is Vector3 and row.has("stain"):
			points.append(row.to+UP*Tuning.f("space.drop_height_m"))


static func silence(court: Courtyard,own: Node,a: Vector3,r: float) -> void:
	var home := court.get_node_or_null("UniquePairs")
	if not is_instance_valid(home):
		return
	for other: Node in home._alive():
		if other==own or other.retired or not "space" in [other.spec.subject,other.spec.payload]:
			continue
		# Keep each existing door's arcane cleanup and ownership rules.
		# Route a point contact at a visible mouth, never an arena-wide pulse.
		var candidates := []
		if other.has_method(&"fold_mouths"):
			candidates.append_array(other.fold_mouths())
		for slot: String in ["trap","gate","origin"]:
			if slot in other:
				_points(other.get(slot),candidates)
		for slot: String in ["marks","fields","gates","wells","graves","seams_out","waiting","routes","field"]:
			if slot in other and other.get(slot) is Array:
				for q: Variant in other.get(slot):
					_points(q,candidates)
		for slot: String in ["cuffs","announced","pulls","mouths"]:
			if slot in other and other.get(slot) is Dictionary:
				for q: Variant in other.get(slot).values():
					_points(q,candidates)
		for p: Vector3 in candidates:
			if not other.retired and clear(court,a,p,r):
				other.arcane(p+UP*0.045,0.061)


static func native(court: Courtyard,a: Vector3,r: float) -> bool:
	var magic := court.get_node_or_null("PartyMagic")
	if magic==null or not is_instance_valid(magic.lab):
		return false
	var changed := false
	var fold: Node = magic.lab.fold
	if is_instance_valid(fold) and fold.stage=="warning" and clear(court,a,fold.mouth,r):
		fold._end("closed")
		changed = true
	var doors: Node = magic.lab.portals
	if is_instance_valid(doors):
		for q: Dictionary in doors.gates.duplicate():
			if clear(court,a,q.at,r) and doors.dispel(q.at):
				changed = true
	return changed
