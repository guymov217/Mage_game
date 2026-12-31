extends Node
## What stands loose in the courts a pair can be cast in: model, kind, box, kg by pieces, node in the support graph, place.
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
const Furnish := preload("res://scripts/ordan/maps/party_furnish.gd")


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	for id: String in Arenas.SOCIAL:
		var c := Arenas.make(id)
		add_child(c)
		c.build(true)
		Furnish.populate(c, id)
		await get_tree().physics_frame
		print("== ", id, " all ", Breakable.all.size(), " spawns ", c.spawns.map(func(s): return s.position))
		for b: Breakable in Breakable.all:
			if b.masonry:
				continue
			var lit: Array = Breakable.template(b.model).get("litres", []) if b.model != "" else []
			var l: float = lit.reduce(func(a, x): return a + x, 0.0) if not lit.is_empty() else -1.0
			var box := AABB()
			var first := true
			for cs in b.get_children():
				if cs is CollisionShape3D and cs.shape != null:
					var a: AABB = cs.transform * cs.shape.get_debug_mesh().get_aabb()
					box = a if first else box.merge(a)
					first = false
			print("%-22s %-7s kg %6.1f hp %5.0f node %d carry %s box %s at %s topples %s script %s" % [b.model, b.kind, l * float(Breakable.KINDS[b.kind].density), b.hp, b.node, b.carrying, box.size, b.global_position, b.topples, b.get_script().resource_path.get_file()])
		c.queue_free()
		for k in 4:
			await get_tree().physics_frame
	get_tree().quit()
