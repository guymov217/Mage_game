extends RefCounted
## A skull guard is material worn on the head, not a costume name.
## A soft WizardHat can fly off under stone but never acts as a helmet.
const UP := Vector3.UP


static func hat(f: Fighter) -> WizardHat:
	var w := f.get_parent()
	if w is Wizard and is_instance_valid(w.hat) and not w.hat.flown and w.hat.head == f.head:
		return w.hat
	return null


static func helmet(f: Fighter) -> bool:
	if f is Creature or not is_instance_valid(f.head) or f.head.severed or f.head.missing:
		return false
	for ad: Dictionary in f.head.get_meta(&"armor", []):
		if not Fighter._cosmetic(ad.id) and ClashSound.is_metal(ad.mat) and 1 in ad.on:
			return true
	return false


static func soft(f: Fighter) -> bool:
	if hat(f) != null:
		return true
	if not is_instance_valid(f.head):
		return false
	for ad: Dictionary in f.head.get_meta(&"armor", []):
		if ("hood" in String(ad.id) or "hood" in String(ad.mat)) and 1 in ad.on:
			return true
	return false


static func toss(c: Node, f: Fighter, dir: Vector3) -> void:
	var h := hat(f)
	if h == null:
		return
	h.fly()
	if is_instance_valid(h.body_):
		var way := dir.slide(UP).normalized()
		if way.is_zero_approx():
			way = c.flat_aim()
		h.body_.linear_velocity = way * float(c.cfg.hat_kick_mps) + UP * float(c.cfg.hat_lift_mps)
		h.body_.angular_velocity = way.cross(UP) * 7.7 + UP * 3.4
	c.note("hat", h)


static func head(f: Fighter, p: VoxelPart, at: Vector3) -> bool:
	if not f is Creature:
		return p == f.head
	# The collider on a rig can cover more than one section. Use
	# the actual cell so a hit on the throat never dazes the whole rig.
	var tag := String((f as Creature).part_at(at)).to_lower()
	return tag in ["head", "skull", "face", "brow", "snout", "beak"] or tag.begins_with("head_") or tag.ends_with("_head")


static func top(f: Fighter) -> Vector3:
	if f is Creature:
		return (f as Creature).part_target("head")
	return f.head.global_position if is_instance_valid(f.head) and not f.head.severed and not f.head.missing else f.torso.global_position
