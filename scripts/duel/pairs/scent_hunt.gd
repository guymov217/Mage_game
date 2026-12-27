extends RefCounted
## Priority only at target acquisition. Never change a hunter's distance,
## eligible set, sight, cooldown or its already announced attack.
const DYE := &"blood_scent"


static func marked(f: Fighter, owner: Fighter = null, seat := -1) -> bool:
	if not is_instance_valid(f) or not f.has_meta(DYE):
		return false
	var c: Variant = f.get_meta(DYE)
	if not is_instance_valid(c) or not is_instance_valid(c.source) or not c.source.alive:
		return false
	if owner != null and owner != c.source:
		return false
	if seat >= 0 and c.source.slot != seat:
		return false
	return c.trails_here(f)


static func prefer(next: Fighter, owner: Fighter, last: Fighter, gap: float, prior: float, seat := -1) -> bool:
	if not is_instance_valid(last) or not is_finite(prior):
		return gap < prior
	var first := marked(next, owner, seat)
	if first != marked(last, owner, seat):
		return first
	return gap < prior
