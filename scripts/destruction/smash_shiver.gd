extends Node
## A blow a prop stood: it rocks on its foot for a moment and the small things on top of it hop and come back down. What is
## drawn moves; what blocks does not. (A child of the prop: it goes with it.)
const LAST := 0.55

var prop: Breakable
var look: Node3D
var axis := Vector3.RIGHT
var power := 0.0
var age := 0.0
var hops: Array = []   # [node, height, spin axis, when, middle, its own place]
var base := Transform3D.IDENTITY


static func start(b: Breakable, at: Vector3, dir: Vector3, power_: float) -> void:
	var old := b.get_node_or_null(^"Shiver")
	if old != null:
		old.settle()
		old.free()
	var s: Node = new()
	s.name = "Shiver"
	s.set(&"prop", b)
	s.set(&"look", b._root if is_instance_valid(b._root) else b.visual)
	if not is_instance_valid(s.get(&"look")):
		s.free()
		return
	var d := (b.global_basis.inverse() * Vector3(dir.x, 0, dir.z)).slide(Vector3.UP)      # (it may lean as it walks)
	s.set(&"axis", Vector3.UP.cross(d.normalized()) if d.length() > 0.05 else Vector3.RIGHT)
	s.set(&"power", power_)
	s.set(&"base", (s.get(&"look") as Node3D).transform)
	b.add_child(s)
	s.call(&"_find_hops", b.to_local(at))


func _find_hops(at: Vector3) -> void:
	var top := -INF
	var litres := 0.0
	for c: Dictionary in prop._chunks:
		if c.alive:
			top = maxf(top, (c.node as MeshInstance3D).mesh.get_aabb().end.y)
			litres += float(c.litres)
	for i in prop._chunks.size():
		var c: Dictionary = prop._chunks[i]
		if not c.alive or c.ground or float(c.litres) > litres * 0.1:
			continue
		var a: AABB = (c.node as MeshInstance3D).mesh.get_aabb()
		if a.end.y < top - 0.35:
			continue
		var near := exp(-(c.c as Vector3).distance_to(at) / 1.2)
		hops.append([c.node, (0.02 + 0.07 * near) * power, Vector3(sin(i * 2.4), 0.0, cos(i * 2.4)), (c.c as Vector3).distance_to(at) * 0.05, c.c, (c.node as Node3D).transform])


func _process(dt: float) -> void:
	age += dt
	if age >= LAST or not is_instance_valid(look) or prop.broken:
		settle()
		queue_free()
		return
	var a := 0.022 * power * exp(-7.0 * age) * sin(age * 52.0)
	look.transform = Transform3D(Basis(axis, a), Vector3.ZERO) * base
	for h: Array in hops:
		if not is_instance_valid(h[0]) or (h[0] as Node).get_parent() != look:
			continue
		var t := clampf((age - float(h[3])) / 0.3, 0.0, 1.0)
		var up := 4.0 * t * (1.0 - t)
		var pivot: Vector3 = h[4]
		var turn := Basis(h[2], 0.22 * up * power)
		(h[0] as Node3D).transform = Transform3D(turn, pivot - turn * pivot + Vector3.UP * float(h[1]) * up) * (h[5] as Transform3D)


func settle() -> void:
	if is_instance_valid(look):
		look.transform = base
		for h: Array in hops:
			if is_instance_valid(h[0]) and (h[0] as Node).get_parent() == look:
				(h[0] as Node3D).transform = h[5]
