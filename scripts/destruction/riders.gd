class_name Riders
extends RefCounted
## Things that ride on a block (docs/tech/destruction.md section 3.1): a torch on a wall stone, a fill light under a
## ceiling slab, a lantern's light. A rider is a child of its block's Breakable (kept in the meta "riders"); when the
## block falls whole it moves onto the falling body (`move_to`) and keeps burning; when the block bursts or goes, its
## riders drop: a torch's flame goes out in sparks and its light fades over room.light_fade_s (never a pop).

## `n` (a Node3D at `at`, world, turned `yaw`) rides on `b`.
static func attach(b: Breakable, n: Node3D, at: Vector3, yaw: float) -> void:
	b.add_child(n)
	n.global_position = at
	n.global_rotation = Vector3(0.0, yaw, 0.0)
	var list: Array = b.get_meta("riders", [])
	list.append(n)
	b.set_meta("riders", list)


## The riders of `b` move onto `body` (a FallingBlock or a FallingShaft), where they were.
static func move_to(b: Breakable, body: Node3D) -> void:
	var list: Array = b.get_meta("riders", [])
	if list.is_empty():
		return
	for n in list:
		if is_instance_valid(n):
			var xf: Transform3D = (n as Node3D).global_transform
			(n as Node).get_parent().remove_child(n)
			body.add_child(n)
			(n as Node3D).global_transform = xf
	b.set_meta("riders", [])


## The riders of `b` go with it: lights fade out, flames end in sparks.
static func drop(b: Breakable) -> void:
	var list: Array = b.get_meta("riders", [])
	if list.is_empty():
		return
	b.set_meta("riders", [])
	var holder: Node = b._pieces_of if is_instance_valid(b._pieces_of) else b.get_parent()
	for n in list:
		if not is_instance_valid(n):
			continue
		var nd := n as Node3D
		var xf := nd.global_transform
		nd.get_parent().remove_child(nd)
		holder.add_child(nd)
		nd.global_transform = xf
		fade(nd)


## Every light under `n` fades out over room.light_fade_s, then `n` goes; sparks where it was.
static func fade(n: Node3D) -> void:
	if Fx.current != null and is_instance_valid(Fx.current) and not Fx.current.headless and not Breakable.quiet:
		Fx.current.burst("sparks", n.global_position, 14, Vector3.DOWN, 0.6)
	var lights: Array = n.find_children("*", "Light3D", true, false)
	if n is Light3D:
		lights.append(n)
	if lights.is_empty() or not n.is_inside_tree():
		n.queue_free()
		return
	var tw := n.create_tween()
	tw.set_parallel(true)
	for l in lights:
		tw.tween_property(l, "light_energy", 0.0, Tuning.f("room.light_fade_s"))
	tw.chain().tween_callback(n.queue_free)
