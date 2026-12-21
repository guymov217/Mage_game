extends Node
## A late debris budget eviction used to leave an expired, typed heap in
## _heap_at. The next scheduled merge then attempted to add to null.
var t


func _piece(holder: Node) -> RigidBody3D:
	var p := RigidBody3D.new()
	p.freeze = true
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	p.add_child(collider)
	holder.add_child(p)
	Breakable.pieces.append(p)
	return p


func test_late_merge_reuses_the_cell_not_the_retired_body() -> void:
	var old_quiet := Breakable.quiet
	var old_current := Debris.current
	var count := Breakable.pieces.size()
	var stage := Node3D.new()
	add_child(stage)
	var d := Debris.attach(stage)
	d.set_physics_process(false)
	var key := Vector2i(3, -6)
	for quiet in [true, false]:
		Breakable.quiet = quiet
		var old := d._heap_at(key)
		Breakable.pieces.erase(old)
		d._sink(old)
		t.check(d.heaps.is_empty(), "budget retirement removes a heap before deferred exit")
		var member := _piece(stage)
		d._merge_todo.append([key, [member]])
		d._merge_step()
		var fresh := d._existing_heap(key)
		t.check(is_instance_valid(fresh) and fresh != old and fresh.get_meta("heap_n") == 1, "new cell owns the collision")
		await get_tree().process_frame
		fresh.queue_free()
		await get_tree().process_frame
		t.check(d.heaps.is_empty(), "external removal also unregisters")
		var expired := _piece(stage)
		d._merge_todo.append([key, [expired]])
		Breakable.pieces.erase(expired)
		d._sink(expired)
		d._merge_step()
		t.check(d.heaps.is_empty(), "an evicted pending member cannot create an empty heap")
		t.check(d._merge_todo.is_empty(), "queue drains")
	stage.queue_free()
	await get_tree().process_frame
	Breakable.quiet = old_quiet
	Debris.current = old_current
	t.eq(Breakable.pieces.size(), count, "no stale global registration")
