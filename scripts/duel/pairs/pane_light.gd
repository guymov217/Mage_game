extends RefCounted
## Only BotEyes uses this query. The original collision shape continues
## to stop projectiles, feet and the room's physical line of sight.
const CLEAR := &"ord_clear_pane"
const UP := Vector3.UP
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")


static func visible(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D) -> bool:
	# Rays started just inside a convex shape ignore it. Never exclude
	# a whole compound body. Its back course may still be opaque.
	var start := ray.from
	var dir := start.direction_to(ray.to)
	for i in 12:
		var h := space.intersect_ray(ray)
		if h.is_empty():
			return true
		var b := h.collider as Breakable
		if not is_instance_valid(b):
			return false
		var shape := b.shape_owner_get_owner(b.shape_find_owner(int(h.shape))) as CollisionShape3D
		if not is_instance_valid(shape) or not shape.has_meta(CLEAR):
			return false
		if ray.to.distance_to(h.position) <= 0.003:
			return true
		ray.from = h.position + dir * 0.003
	return false


static func panel(c: Node, q: Dictionary, serial: int) -> Dictionary:
	# Use the same dimensions and orientation for clearance, glass,
	# collision and the gold frame. Never erect a wall over a mover.
	var tall: bool = c.spec.form == "raise"
	var size := Vector3(0.75, 2.56, 0.73) if tall else Vector3(0.88, float(c.cfg.pane_m), 0.147)
	var d: Vector3 = c.flat_aim()
	var basis := Basis.looking_at(d)
	var a: Vector3 = q.at
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.ZERO]:
		var foot := Path._floor(c, a + basis * (side * size * 0.41))
		if not foot.is_finite() or absf(foot.y - a.y) > 0.091:
			return {}
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size + Vector3(0.044, 0.025, 0.044)
	query.shape = box
	query.collision_mask = Path.SOLID
	query.transform = Transform3D(basis, a + UP * (size.y * 0.5 + 0.036))
	if not c.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() or not c.pane_slot():
		return {}
	var shape := BoxShape3D.new()
	shape.size = size
	var b := Breakable.make(c, "", "glass", a, basis.get_euler().y, shape, UP * size.y * 0.5, [], {}, false, 2.0)
	b.has_chunk_model = false
	b.pid = 111000000 + posmod(int(c.cast_id), 1000000) * 16 + serial
	b.whole_shape.set_meta(CLEAR, c.get_instance_id())
	b.set_meta(CLEAR, c.get_instance_id())
	return {"b":b, "q":q, "at":a + UP * size.y * 0.5, "a":a, "size":size,
		"d":d, "side":basis.x, "born":c.age, "cells":[], "own":true, "range":size.y * 0.5 + 0.24}


## Draw the inlay on both skins of the opaque voxel core. A burst of
## colour at the centre plane disappears when seen from the other side.
static func _lens(out: Array, a: Vector3, x: Vector3, normal: Vector3, h: float, t: float) -> void:
	var eye := a + UP * h * 0.56
	var tip := a + UP * h * 0.92
	var root := a + UP * h * 0.16
	for sign_: int in [-1, 1]:
		var corner := eye + x * (0.365 * sign_)
		Etch.line(out, root, corner, 0.105, Etch.SKY, 0.95)
		Etch.line(out, corner, tip, 0.112, Etch.WHITE, 1.06)
		out.append(VoxelShape.cube(corner + normal * 0.014, 0.123, Etch.GOLD, 0.95))
	# A vertical pupil and a single specular point travelling up a facet.
	Etch.line(out, eye - UP * h * 0.135, eye + UP * h * 0.177, 0.105, Etch.SKY, 0.88)
	out.append(VoxelShape.cube(eye + normal * 0.014, 0.14, Etch.WHITE, 1.21))
	var flash := (eye - x * 0.365).lerp(tip, 0.52 + sin(t * 2.45) * 0.38)
	out.append(VoxelShape.cube(flash + normal * 0.014, 0.124, Etch.TEAL, 1.19))


static func _runoff(out: Array, a: Vector3, x: Vector3, normal: Vector3, h: float, t: float) -> void:
	# Low wave crests above a dark sill. They climb toward the reinforced
	# high end, with only the small foam highlights moving along them.
	for j in 3:
		var bright := roundi(3.0 + 2.9 * sin(t * 1.85 - j * 1.54))
		for i in 7:
			var u := float(i - 3) / 3.0
			var crest := h * (0.124 + 0.151 * j + 0.038 * u) + 0.033 * sin(4.4 * u - j * 0.71)
			var pos := a + x * (0.37 * u) + UP * crest
			var foam := i == bright
			out.append(VoxelShape.cube(pos + normal * (0.012 if foam else 0.0), 0.123 if foam else 0.111,
				Etch.WHITE if foam or j == 2 else Etch.TEAL, 1.03 if foam else 0.84))
	var foot := a - x * 0.38 + UP * h * 0.535
	var cap := a + x * 0.38 + UP * h * 0.686
	Etch.line(out, foot, cap, 0.107, Etch.BLUE, 0.52)
	out.append(VoxelShape.cube(cap, 0.127, Etch.GOLD, 0.92))


static func show(out: Array, pane: Dictionary, t: float, run := false) -> void:
	var side: Vector3 = pane.side
	if not pane.own:
		for cell: Dictionary in pane.cells:
			var a: Vector3 = cell.at
			out.append(VoxelShape.cube(a, 0.271, Etch.SKY, 0.43, 0.19, 0.96))
			Etch.line(out, a - side * 0.092 + UP * 0.049, a + side * 0.083 + UP * 0.147, 0.042, Etch.WHITE)
		return
	var b: Breakable = pane.b if is_instance_valid(pane.b) else null
	if pane.has("split") or b == null or b.broken or b.is_queued_for_deletion() or not b.is_inside_tree():
		return
	if not is_instance_valid(b.whole_shape) or b.whole_shape.disabled or b.whole_shape.is_queued_for_deletion():
		return
	var size: Vector3 = pane.size
	var a: Vector3 = pane.a
	var d: Vector3 = pane.d
	# Identical body grid, dimensions and cap locations on each order.
	# Cool cut facets converge on the eye. Runoff darkens toward the bed.
	var width := size.x * 0.204
	var rows := ceili(size.y / 0.18)
	for y in rows:
		var level := (y + 0.5) / float(rows)
		for x in 5:
			var point := a + side * ((x - 2) * size.x * 0.2) + UP * (0.09 + 0.18 * y)
			var dist := absf(level - 0.56) * 2.6 + absi(x - 2) * 0.48
			var tint := Color("274374") if dist < 0.94 else Color("467ec4")
			if run:
				tint = Color("195c78") if level < 0.5 else Color("75d4c9")
			var facet := 0.052 * ((x + y) % 3)
			out.append(VoxelShape.cube(point, width, tint, 0.38 + facet, 0.172, 0.92))
	var span := side * size.x * 0.5
	for sign_: int in [-1, 1]:
		var edge := a + sign_ * span
		Etch.line(out, edge, edge + UP * size.y, 0.086, Etch.BLUE)
		Etch.line(out, edge + UP * size.y, a + UP * size.y, 0.094, Etch.TEAL if run else Etch.SKY)
		Etch.line(out, edge, a, 0.081, Etch.GOLD)
		if size.z > 0.3:
			for j: int in [-1, 1]:
				var end := edge + d * j * size.z * 0.48
				Etch.line(out, end, end + UP * size.y, 0.105, Etch.TEAL)
		# VoxelShape cubes are world-aligned. Follow their face even at
		# 45 degrees and inset the tracery so it stays seated on the panel.
		var normal := d * sign_
		var face := a + normal * (width * 0.5 * (absf(d.x) + absf(d.z)) - 0.012)
		if run:
			_runoff(out, face, span * 2.0, normal, size.y, t)
		else:
			_lens(out, face, span * 2.0, normal, size.y, t)
