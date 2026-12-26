extends RefCounted
## Water stays on real, attached parts. Other spells read Matter directly.
## A personal shower has no collision body and never counts as wet ground.
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")


static func crown(f: Fighter) -> Vector3:
	var p := f.head if is_instance_valid(f.head) and not f.head.missing and not f.head.severed else f.torso
	return p.global_position + Vector3.UP * p.half_ext.y


static func covered(c: Node, at: Vector3) -> bool:
	return not c.sees(at, at + Vector3.UP * float(c.cfg.roof_m))


static func soak(c: Node, f: Fighter) -> void:
	if not c.home.can_hit(f) or not is_instance_valid(Matter.current):
		return
	var key := f.get_instance_id()
	var renew := float(c.age) >= float(c.renew.get(key, -1.0))
	var cloth := not f is Creature and ClothLayer.on()
	var burning := Fire.is_burning(f) or (cloth and ClothLayer.burning(f))
	# Re-wet each second, and quench fresh sparks between downpours.
	# Matter.wet_part also extinguishes the part's normal cloth fire.
	var wet := maxf(Tuning.f("matter.douse_wet"), float(c.cfg.wet) * clampf(float(c.share.get("water", 0.0)) / 0.36, 0.74, 1.0))
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var now := float(Matter.current.read(p).wet)
		if renew or burning or now < Tuning.f("matter.douse_wet"):
			Matter.current.wet_part(p, maxf(0.0, wet - now))
		if renew and cloth:
			ClothLayer.soak(f, p, p.global_position + Vector3.UP * p.half_ext.y, wet)
	if burning:
		if cloth:
			var hat := ClothLayer.hat_surface(f, false)
			if hat != null and hat.live() and not hat.hat.flown and not hat.fronts.is_empty():
				ClothLayer.current._op(f, hat, "out", {})
		c.note("doused", f)
	if renew:
		c.renew[key] = c.age + float(c.cfg.renew_s)
		Contacts.wet(c, f, f.torso.global_position)
		c.note("rain", int(c.told.get("rain", 0)) + 1)
