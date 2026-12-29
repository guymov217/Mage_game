extends RefCounted
## Only a deliberate, positioned stitch can be fooled. Untargeted
## healing, a whole-room cure and the blood debt system stay intact.
static func spend(f: Fighter,at: Vector3) -> bool:
	if not is_instance_valid(f) or not f.alive or not at.is_finite() or not f.has_meta(&"ord_false_wound"):
		return false
	var veil: Variant = f.get_meta(&"ord_false_wound")
	return is_instance_valid(veil) and bool(veil.take_stitch(f,at))
