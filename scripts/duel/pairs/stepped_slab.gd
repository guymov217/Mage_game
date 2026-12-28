extends "res://scripts/duel/pairs/pressure_gauge.gd"
## A wall slot covers its physical panels, including their second shape.
## Never grow a solid over a player, an animal or an existing obstacle.
const Foundry := preload("res://scripts/duel/pairs/bronze_foundry.gd")
var wall_lease: SpellFx
var reserved := false
var slabs := []
var _slab_serial := 0
var blocks_due := []


func slab(at: Vector3, size: Vector3, icy: bool, span: float, second := false) -> void:
	if not Foundry._space(self, at, size):
		return
	if not reserved:
		reserved = true
		wall_lease = SpellFx.new()
		wall_lease.name = "MeasuredCover"
		add_child(wall_lease)
		var spells := court.get_node_or_null("DuelSpells") as DuelSpells
		if spells != null:
			spells._track_wall(ev.slot, wall_lease)
	if not is_instance_valid(wall_lease) or wall_lease.done or wall_lease.is_queued_for_deletion():
		return
	for q: Dictionary in slabs:
		if is_instance_valid(q.b) and q.b.global_position.distance_to(at) < (float(q.size.x) + size.x) * 0.5:
			return
	var shape := BoxShape3D.new()
	shape.size = size
	var b := Breakable.make(self, "", "ice" if icy else "stone", at, 0.0, shape, UP * size.y * 0.5, [], {}, false, 0.35 if icy else 0.14)
	_slab_serial += 1
	b.pid = 170000000 + posmod(cast_id, 1000000) * 32 + _slab_serial
	var row_ := {"b":b, "at":at, "size":size, "cold":icy, "born":age, "end":age + span, "second":second, "way":Vector3.ZERO}
	slabs.append(row_)
	if spec.form == "wall" and not second:
		b.hit.connect(_slab_hit.bind(row_), CONNECT_ONE_SHOT)
	note("barrier", b)


func _slab_hit(_b: Breakable, _at: Vector3, _j: float, d: Vector3, q: Dictionary) -> void:
	# Complete the ordinary breakage pass first. A shattered panel
	# cannot be used to generate a fresh panel.
	q.way = d.slide(UP).normalized()
	if q.way.is_zero_approx():
		q.way = flat_aim()


func remove_slab(q: Dictionary) -> void:
	slabs.erase(q)
	if is_instance_valid(q.b):
		q.b.collision_layer = 0
		q.b.queue_free()


func _roll(q: Dictionary, dt: float) -> void:
	if not q.second:
		var b: Breakable = q.b
		if not q.cold:
			# Take the old shape out before checking the larger footprint on
			# the next physics step. A foiled expansion leaves the side open.
			remove_slab(q)
			blocks_due.append({"at":q.at, "end":q.end, "due":age + 0.021})
			return
		q.second = true
		q.size = Vector3(0.56, 0.43, 0.56)
		var small := BoxShape3D.new()
		small.size = q.size
		b.whole_shape.shape = small
		b.whole_shape.position.y = small.size.y * 0.5
		q["until"] = age + 0.51
		note("slider", b)
	if not q.cold or age >= float(q.get("until",0.0)):
		q.way = Vector3.ZERO
		return
	var step: Vector3 = q.way * minf(float(cfg.glide_mps) * dt, 0.047)
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = q.b.whole_shape.shape
	test.transform = q.b.whole_shape.global_transform.translated(step + UP * 0.028)
	test.exclude = [q.b.get_rid()]
	test.collision_mask = Loose.MASK
	var floor_at := ground(q.b.global_position + step + UP * 0.08, 0.23)
	if not floor_at.is_finite() or absf(floor_at.y - q.at.y) > 0.065 or not get_world_3d().direct_space_state.intersect_shape(test, 1).is_empty():
		q.way = Vector3.ZERO
		return
	q.b.global_position += step
	q.at = q.b.global_position


func after(dt: float) -> void:
	for q: Dictionary in blocks_due.duplicate():
		if age >= float(q.due):
			blocks_due.erase(q)
			if age < float(q.end):
				slab(q.at, Vector3(0.85, float(cfg.slab_m), 0.85), false, float(q.end) - age, true)
	for q: Dictionary in slabs.duplicate():
		if not is_instance_valid(q.b) or q.b.broken or age >= float(q.end) or not is_instance_valid(wall_lease) or wall_lease.done:
			remove_slab(q)
		elif not q.way.is_zero_approx():
			_roll(q, dt)
	super(dt)


func busy() -> bool:
	return super() or not blocks_due.is_empty() or not slabs.is_empty()


func retire() -> void:
	for q: Dictionary in slabs.duplicate():
		remove_slab(q)
	blocks_due.clear()
	if is_instance_valid(wall_lease) and not wall_lease.done:
		wall_lease.finish_now()
	super()


func reverse_at(at: Vector3, r: float) -> void:
	for q: Dictionary in slabs.duplicate():
		if q.at.distance_to(at) <= r + q.size.y * 0.73:
			remove_slab(q)
	for q: Dictionary in blocks_due.duplicate():
		if q.at.distance_to(at) < r + 0.5:
			blocks_due.erase(q)


func details(out: Array) -> void:
	var painted_wall := spec.form == "wall" and spec.payload == "size" and spec.subject in ["ice", "telekinesis"]
	var ink := DrawGauge.palette(spec.subject)
	for q: Dictionary in slabs:
		var box: Vector3 = q.size
		var n := ceili(box.y / box.x)
		var unit := box.y / n
		for i in n:
			var p: Vector3 = q.at + UP * ((i + 0.5) * unit)
			var w := minf(box.x, unit)
			var k := maxf(0.0, (box.x - w) * 0.5)
			for side: Vector3 in [Vector3(k,0,k),Vector3(-k,0,-k),Vector3(k,0,-k),Vector3(-k,0,k)]:
				out.append(VoxelShape.cube(p + side, w, ink[0] if not q.cold else ink[1], 0.23, 0.72 if q.cold else 1.0, 0.55))
				if k < 0.001:
					break
			if not painted_wall:
				DrawGauge.clamps(out, p, box.x * 0.53, ink[3] if i % 2 else ink[2])
		if painted_wall and out.size() < 670:
			DrawGauge.slab_faces(out, q, quiet, age)
