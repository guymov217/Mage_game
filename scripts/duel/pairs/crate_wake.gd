extends "res://scripts/duel/pairs/caliper_wind.gd"
## Air then Size. Only the first body receives the step. Loose cover
## borrows a reversible, shape-checked step while masonry remains fixed.


func resize_one(b: Node3D, origin: Vector3, way: Vector3) -> void:
	if taken >= int(Tuning.f("combo.air_size.max_props")) or not Haul.clear(self, origin, b.global_position + UP * 0.06, b):
		return
	if not borrow(b, step_k(), float(cfg.step_s) * Tuning.f("combo.payload_share")):
		return
	if reverse and b is Breakable.Piece:
		var body := b as Breakable.Piece
		body.apply_central_impulse((way.slide(UP).normalized() + UP * 0.29) * body.mass * float(cfg.prop_mps))
		note("scattered", body.get_instance_id())


func on_width(origin: Vector3, way: Vector3, near: float, far: float, arc: float, ray: bool) -> void:
	if taken >= int(Tuning.f("combo.air_size.max_props")) or age < shape_next:
		return
	shape_next = age + 0.071
	var stock := []
	for b: Node3D in Loose.objects(self):
		var a := b.global_position + UP * (0.45 if b is Breakable else 0.0)
		var dist := (a - origin).dot(way)
		if dist < near - 0.21 or dist > far + 0.24:
			continue
		var diff := a - (origin + way * dist)
		if diff.slide(UP).length() <= width(dist, arc, ray) + 0.24 and absf(diff.y) <= maxf(1.58, width(dist, arc, ray)):
			stock.append({"b":b, "m":dist})
	stock.sort_custom(func(a, b): return a.m < b.m)
	for item: Dictionary in stock:
		resize_one(item.b, origin, way)


func setup_site(q: Dictionary) -> void:
	for b: Node3D in Loose.objects(self):
		var eye: Vector3 = q.at + UP * 0.34
		if b.global_position.distance_to(eye) < float(q.r) + 0.37:
			var d := eye.direction_to(b.global_position)
			resize_one(b, eye, d if spec.form in ["nova", "rune"] else flat_aim())


func received(_f: Fighter, _p: VoxelPart, at: Vector3, _d: Vector3, k: float) -> void:
	flare(at, k)
