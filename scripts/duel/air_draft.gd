extends RefCounted
## Steam in practice can belong to a quenched surface or a combined
## spell. Both retain ownership of their normal cleanup and artwork.
const Mix := preload("res://scripts/spells/spell_mix.gd")


static func _nearest(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	return a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(p, a, b)


## For a point gust pass the same position twice. Only the original Air
## Mark also disperses powder and blizzards, via its existing point test.
static func clear(court: Courtyard, start: Vector3, end: Vector3, radius: float, powders := false) -> void:
	if not start.is_finite() or not end.is_finite() or not is_finite(radius) or radius < 0.0:
		return
	for cloud: Dictionary in court.matter.clouds:
		if cloud.kind == "steam" and _nearest(cloud.centre, start, end).distance_to(cloud.centre) <= radius + float(cloud.radius):
			cloud.t = cloud.life
			cloud.density = 0.0
	for child in court.get_node("DuelSpells").get_children():
		if not child is Mix or child.is_queued_for_deletion():
			continue
		if child.kind not in ["steam_cloud", "steam_lane"]:
			if powders and child.kind in ["blizzard", "grit"]:
				child.disperse_cloud(start, radius)
			continue
		for field: Dictionary in child.active:
			if float(field["until"]) <= child.age or field.shape not in ["cloud", "corridor", "vortex"]:
				continue
			# Use the actual rising volume, as in SpellMix.field_obscures.
			var rise := Vector3.UP * Mix.Look.steam_lift(child.age - float(field.born), child.cfg)
			var at: Vector3 = field.at + rise
			var near := _nearest(at, start, end)
			if field.shape == "corridor" and (field.at as Vector3).distance_squared_to(field.to) > 0.00001:
				if start.is_equal_approx(end):
					at = _nearest(start, at, field.to + rise)
				else:
					var pair := Geometry3D.get_closest_points_between_segments(start, end, at, field.to + rise)
					near = pair[0]
					at = pair[1]
			if at.distance_to(near) <= radius + float(field.radius):
				field["until"] = child.age
