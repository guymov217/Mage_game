extends RefCounted
## The grip is the invariant point of both the collision boxes and the wood.
## Never resize a RigidBody transform or feed transformed points to the pen.
var f: Fighter
var wizard: Wizard
var rod: Weapon
var tiny := false
var born := 0.0
var end := 0.0
var seen := -1.0
var focus := 0.0
var k := 1.0
var original := {}
var boxes := []
var ink: WandTrace
var ink_basis := Basis.IDENTITY


func begin(c: Node, body: Fighter, w: Wizard, span: float, down: bool) -> void:
	f = body
	wizard = w
	born = c.age
	end = born + span
	tiny = down
	f.set_meta(&"aq_wand_scale", c.get_instance_id())
	if f is Creature:
		if f.moves == null and f.cfg.has("reach"):
			original = {"range":f.cfg.reach}
		return
	rod = w.held_wand()
	original = {"mass":rod.mass, "reach":rod.reach, "version":rod.vox_ver}
	for child in rod.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D and child.has_meta("box"):
			boxes.append([child, child.position, child.shape.size])


func live(c: Node) -> bool:
	if not is_instance_valid(f) or not f.alive or not f.is_inside_tree() or f.is_queued_for_deletion() or c.age >= end:
		return false
	if f.get_meta(&"aq_wand_scale", 0) != c.get_instance_id():
		return false
	return f is Creature or (is_instance_valid(wizard) and is_instance_valid(rod) and wizard.held_wand() == rod
		and rod.holder == f and rod.vox_ver == original.version and not rod.is_queued_for_deletion() and rod.is_inside_tree())


func anchor() -> Vector3:
	return f.part_target("head") if f is Creature else rod.to_global(rod.grip_main)


func tip() -> Vector3:
	if f is Creature:
		return anchor() + f.torso.global_basis.z * 0.48 * k
	return wizard.tip()


func touches(at: Vector3, r: float) -> bool:
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, anchor(), tip())) <= r or f.torso.global_position.distance_to(at) <= r


func advance(c: Node, dt: float) -> void:
	var cfg: Dictionary = c.cfg
	var rising := smoothstep(0.0, float(cfg.rise_s), c.age - born)
	var fade := smoothstep(0.0, float(cfg.fall_s), end - c.age)
	var strength := rising * fade * clampf(c.spec.power * Tuning.f("combo.payload_share"), 0.0, 1.0)
	if c.spec.form == "beam":
		var watching: bool = seen == c.age and c.held >= 0.0
		focus = move_toward(focus, 1.0 if watching else 0.0, dt / float(cfg.ray_s))
		strength *= lerpf(1.0, float(cfg.second), focus)
		if focus >= 1.0 and not c.told.has("second"):
			c.note("second")
	if f is Creature:
		# Keep the telegraph and damage intact. A heavy jaw falls short,
		# a small one reaches slightly farther. No new attack or stun.
		var delta := float(cfg.boss_k if f.boss else cfg.beast_k) * strength
		k = 1.0 + (delta if tiny else -delta)
		f.set_meta(&"aq_jaw", k)
		if original.has("range"):
			f.cfg.reach = float(original.range) * k
		return
	k = lerpf(1.0, float(cfg.twig if tiny else cfg.staff), strength)
	var wide := sqrt(k)
	var stretch := Basis.from_scale(Vector3(wide, k, wide))
	var xf := Transform3D(stretch, rod.grip_main - stretch * rod.grip_main)
	rod.set_meta(&"aq_grip", xf)
	rod.mass = float(original.mass) * lerpf(1.0, float(cfg.light if tiny else cfg.heavy), strength)
	rod.reach = float(original.reach) * k
	for box: Array in boxes:
		if is_instance_valid(box[0]):
			box[0].position = xf * box[1]
			box[0].shape.size = stretch * box[2]
	var current := wizard.conduct.drawing_trace() if is_instance_valid(wizard.conduct) else null
	if current != ink:
		_clear_ink()
		if is_instance_valid(current):
			ink = current
			ink_basis = ink.basis
	if is_instance_valid(ink):
		# Resize the glyph plane together, including thread endpoint and sparks.
		ink.basis = ink_basis.scaled(Vector3.ONE * k)


func _clear_ink() -> void:
	if is_instance_valid(ink) and ink.shrink < 0.0:
		ink.basis = ink_basis
	ink = null


func restore() -> void:
	_clear_ink()
	if is_instance_valid(f):
		f.remove_meta(&"aq_wand_scale")
		if f is Creature:
			f.remove_meta(&"aq_jaw")
			if original.has("range"):
				f.cfg.reach = original.range
	if not is_instance_valid(rod):
		return
	rod.remove_meta(&"aq_grip")
	if rod.vox_ver == original.version:
		rod.mass = original.mass
		rod.reach = original.reach
	for box: Array in boxes:
		if is_instance_valid(box[0]):
			box[0].position = box[1]
			box[0].shape.size = box[2]
