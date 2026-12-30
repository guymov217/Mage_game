extends RefCounted
## A fixed exit for matter. This never transports a fighter. Both the
## aperture and the lane must exist on preview and when the chime ends.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const UP := Vector3.UP


static func clear(c: Node, spot: Vector3, mouth: Vector3, radius := 0.34) -> bool:
	if c.retired or not spot.is_finite() or not mouth.is_finite() or radius < 0.01:
		return false
	var rule: Dictionary = Tuning.value("lab.snatch")
	if c.ev.tip.distance_to(spot) > float(rule.range_m) or not Path._stand(c, spot):
		return false
	var flat := (mouth - spot).slide(UP)
	var offset := flat.length()
	var height := mouth.y - spot.y
	if offset < 0.17:
		if height < 2.0 or height > 3.0:
			return false
	else:
		if offset < 1.999 or offset > 3.001 or height < 0.14 or height > 2.45:
			return false
		var base := Vector3(mouth.x, spot.y, mouth.z)
		if not Path._stand(c, base):
			return false
	var aperture := SphereShape3D.new()
	aperture.radius = minf(radius, maxf(height - 0.064, 0.08))
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = aperture
	test.collision_mask = Path.WORLD
	test.transform = Transform3D(Basis.IDENTITY, mouth)
	if not c.get_world_3d().direct_space_state.intersect_shape(test, 1).is_empty():
		return false
	var chest := spot + UP * minf(0.92, height)
	if not c.sees(mouth, chest):
		return false
	var side := Vector3.RIGHT if offset < 0.17 else flat.normalized().cross(UP)
	for d: Vector3 in [side, -side]:
		var edge := d * minf(0.32, radius)
		if not c.sees(mouth + edge, chest + edge):
			return false
	return true


static func rolled(c: Node,spot: Vector3,mouth: Vector3) -> Vector3:
	if c.get_meta(&"rolled_receipt","")!="space+chaos" or not c.ev.has_meta(&"ord_rolled_mouth"):
		return mouth
	var card: Dictionary = c.ev.get_meta(&"ord_rolled_mouth")
	var settings: Dictionary = Tuning.value("lab.lucky_exit")
	var axis: Vector3 = c.flat_aim()
	var side := axis.cross(UP)*float(card.flip)
	match card.side:
		"above":
			return spot+UP*float(settings.top_m)
		"below":
			return spot+side*float(settings.side_m)+UP*float(settings.floor_m)
		"behind":
			return spot+axis*float(settings.side_m)+UP*float(settings.side_h)
	return spot+side*float(settings.side_m)+UP*float(settings.side_h)


static func gate(c: Node, spot: Vector3, mouth: Vector3, radius := 0.34) -> Dictionary:
	mouth = rolled(c,spot,mouth)
	if not clear(c, spot, mouth, radius):
		return {}
	var dir := (spot - mouth).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = -UP
	var g := {"at":spot, "exit":mouth, "dir":dir, "born":c.age, "due":float(c.age) + Tuning.f("combo.space_exit_telegraph_s"),
		"r":radius, "passes":0}
	c.cue("charge_hum_rise", mouth)
	c.note("exit", mouth)
	return g


static func pass_once(c: Node, g: Dictionary) -> bool:
	if g.is_empty() or float(c.age) < float(g.due) or int(g.passes) >= mini(2, int(Tuning.value("lab.snatch").pass_limit)):
		return false
	if not clear(c, g.at, g.exit, g.r):
		return false
	g.passes = int(g.passes) + 1
	return true


static func guarded(c: Node, f: Fighter, g: Dictionary, at: Vector3, school: String) -> bool:
	var d := (at - (g.exit as Vector3)).normalized()
	return bool(c.warded(f, g.dir if d.is_zero_approx() else d, at, school))
