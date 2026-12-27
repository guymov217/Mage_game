extends RefCounted
## A cloak belongs to the lamp, not the level. Two gusts can cover the
## same fixture. Only its last owner removes the cloak. The map's flicker
## and the destruction rider keep writing their own energy throughout.
const Drift := preload("res://scripts/duel/pairs/sunmote_drift.gd")
const KEY := &"snuffer_cloak"


static func fixtures(court: Courtyard) -> Array:
	var found := []
	for lamp: OmniLight3D in Drift.fixtures(court):
		var label := String(lamp.name)
		if lamp.light_negative or label.begins_with("WizardKey") or label.begins_with("LessonFill"):
			continue
		var mount := lamp.get_parent()
		if mount == court or mount is GreatLibrary or mounted(lamp, court):
			found.append(lamp)
	# The two lanterns above the courtyard gates cast a cone.
	for light: SpotLight3D in court.find_children("GateSpill*", "SpotLight3D", true, false):
		found.append(light)
	return found


static func mounted(light: Light3D, court: Courtyard) -> bool:
	var mount := light.get_parent()
	return mount != court and (mount.get_parent() is Breakable or mount.get_parent() in court.perimeter)


static func claim(lamp: Light3D, owner_id: int, court: Courtyard) -> bool:
	if lamp.has_meta(KEY):
		var existing: Dictionary = lamp.get_meta(KEY)
		existing.holders[owner_id] = true
		return true
	if not lamp.is_visible_in_tree() or lamp.light_energy <= 0.0:
		return false
	var state := {"holders": {}, "caps": []}
	state.holders[owner_id] = true
	lamp.set_meta(KEY, state)
	lamp.visible = false
	if mounted(lamp, court):
		# ac_torch is a sibling of the lamp. Dim only this rider's ember
		# override. All torches share the same original voxel material.
		for mi: MeshInstance3D in lamp.get_parent().find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			for slot in mi.mesh.get_surface_count():
				var asset := mi.mesh.surface_get_material(slot)
				if asset == null or asset.resource_name.get_slice("@", 0) != "ember":
					continue
				var lit := mi.get_surface_override_material(slot) as ShaderMaterial
				if lit == null:
					continue
				var ash := lit.duplicate() as ShaderMaterial
				ash.set_shader_parameter("emission", 0.0)
				ash.set_shader_parameter("flicker", 0.0)
				mi.set_surface_override_material(slot, ash)
				state.caps.append([mi, slot, lit, ash])
	return true


static func release(lamp: Light3D, owner_id: int) -> void:
	if not is_instance_valid(lamp) or not lamp.has_meta(KEY):
		return
	var state: Dictionary = lamp.get_meta(KEY)
	state.holders.erase(owner_id)
	if not state.holders.is_empty():
		return
	lamp.remove_meta(KEY)
	for cap: Array in state.caps:
		if not is_instance_valid(cap[0]):
			continue
		var mi := cap[0] as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > cap[1] \
				and mi.get_surface_override_material(cap[1]) == cap[3]:
			mi.set_surface_override_material(cap[1], cap[2])
	lamp.visible = true
