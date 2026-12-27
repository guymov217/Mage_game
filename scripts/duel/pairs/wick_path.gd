extends RefCounted
## Wizard hats are cloth, not another VoxelPart. Burn their actual
## fine cells from top to brim, then move to Fire on the scalp.
const MARK := &"lit_hat"
const UP := Vector3.UP


static func seat(f: Fighter) -> Dictionary:
	if f is Creature or not ClothLayer.on():
		return {}
	var cloth := ClothLayer.hat_surface(f)
	if cloth == null or not cloth.live() or cloth.hat.flown:
		return {}
	if cloth.hat.has_meta(MARK):
		return {"busy": true}
	var rows := {}
	for i in cloth.n:
		if cloth.opened(i) or not cloth.is_cloth(i):
			continue
		var p: Vector3 = cloth.lay.pos[i]
		if p.y <= f.head.half_ext.y or ClothLayout.region(cloth.lay.cl[i]) == ClothLayout.R_HAT_BRIM:
			continue
		var level := roundi(p.y * 1000)
		if not rows.has(level):
			rows[level] = {"y": p.y, "cells": PackedInt32Array(), "sum": Vector3.ZERO}
		rows[level].cells.append(i)
		rows[level].sum += p
	if rows.is_empty():
		return {}
	var deck := rows.values()
	deck.sort_custom(func(a, b): return a.y > b.y)
	var first: Dictionary = deck[0]
	var hat := cloth.hat
	var local: Vector3 = first.sum / first.cells.size()
	# The snap from the lens tilts the hat. A following physical blow
	# can still knock it off. Do not mask any actual lost plate.
	hat.hold_t = maxf(hat.hold_t, 0.19)
	return {"hat": hat, "cloth": cloth, "rows": deck, "height": float(first.y), "index": -1,
		"local": local, "at": f.head.to_global(local), "burning": PackedInt32Array(), "gone": 0}


static func clear(w: Dictionary) -> void:
	if not is_instance_valid(w.get("hat")):
		return
	var hat: WizardHat = w.hat
	if int(hat.get_meta(MARK, -1)) == int(w.id):
		hat.remove_meta(MARK)
	var cloth: ClothSurface = w.cloth
	if cloth.live():
		for idx: int in w.burning:
			cloth.set_flag(idx, ClothSurface.BURN, false)


static func toss(c: Node, w: Dictionary) -> void:
	var hat: WizardHat = w.hat
	if not hat.flown:
		hat.fly()
		if is_instance_valid(hat.body_):
			var d: Vector3 = w.f.torso.linear_velocity.slide(UP).normalized()
			if d.is_zero_approx():
				d = c.flat_aim()
			hat.body_.linear_velocity = d * float(c.cfg.throw_mps) + UP * float(c.cfg.toss_up_mps)
			hat.body_.angular_velocity = d.cross(UP) * 8.7
		c.cue("release_blades", w.at)
		c.note("thrown_hat", w.at)


static func advance(w: Dictionary, dt: float, speed: float) -> bool:
	var cloth: ClothSurface = w.cloth
	w.height -= speed * dt
	var next := int(w.index) + 1
	while next < w.rows.size() and float(w.rows[next].y) >= float(w.height):
		if not w.burning.is_empty():
			w.gone += cloth.open_all(w.burning, false)
		var step: Dictionary = w.rows[next]
		w.burning = PackedInt32Array()
		w.local = step.sum / step.cells.size()
		for i: int in step.cells:
			if cloth.opened(i):
				continue
			# Keep the brim and its visible ring. Only the cone above
			# the crown is spent by the wick.
			cloth.set_char(i, 0.87)
			cloth.set_flag(i, ClothSurface.BURN)
			w.burning.append(i)
		w.index = next
		next += 1
	w.at = w.f.head.to_global(w.local)
	return float(w.height) > float(w.f.head.half_ext.y) and (next < w.rows.size() or float(w.height) > float(w.rows.back().y) - float(cloth.lay.fsz))
