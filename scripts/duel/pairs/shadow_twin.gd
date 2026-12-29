extends "res://scripts/duel/pairs/silent_twin.gd"
## The cast borrows only the real person's shadow flag. It owns neither
## meshes nor materials and must leave every previous shadow mode intact.
const KEY := &"ord_shadow_echo"
var originals := {}


static func offer(owner: Fighter,target: Fighter,origin: Vector3,real: Vector3,serial: int) -> Vector3:
	if serial%2!=0:
		return real
	if is_instance_valid(owner) and owner.has_meta(&"ord_delusion"):
		var illusion: Variant = owner.get_meta(&"ord_delusion")
		if is_instance_valid(illusion):
			var double_at: Vector3 = illusion.private_target(owner,target,origin)
			if double_at.is_finite():
				return double_at
	for f: Fighter in [owner,target]:
		if not is_instance_valid(f) or not f.alive or not f.has_meta(KEY):
			continue
		var lens: Variant = f.get_meta(KEY)
		if is_instance_valid(lens):
			# A hostile peel can distract a marked mage's own seeker.
			# A decoy he raised or wore himself protects him instead.
			if f==owner and lens.source==owner:
				continue
			var at: Vector3 = lens.reflection(f,origin)
			if at.is_finite():
				return at
	return real


func _copy(source: GeometryInstance3D,centre: Vector3) -> void:
	super(source,centre)
	var id := source.get_instance_id()
	if not _pieces.has(id) or _pieces[id].seen!=_stamp or originals.has(id):
		return
	originals[id] = {"mesh":source,"old":source.cast_shadow}
	source.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pose() -> void:
	super()
	# A dropped wand or a blown-off hat leaves the copied silhouette
	# before the spell ends. Release only the objects no longer worn.
	for id: int in originals.keys():
		if not _pieces.has(id) or _pieces[id].seen!=_stamp:
			_release_shadow(id)


func _release_shadow(id: int) -> void:
	var value: Dictionary = originals[id]
	if is_instance_valid(value.mesh) and value.mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		value.mesh.cast_shadow = value.old
	originals.erase(id)


func restore() -> void:
	for id: int in originals.keys():
		_release_shadow(id)


func _exit_tree() -> void:
	restore()
	super()
