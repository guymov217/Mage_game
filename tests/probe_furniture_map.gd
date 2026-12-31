extends Node
## Not a suite. Every social arena at every size, from above: its starts, its props with their solids, the furniture,
## and what any piece of furniture stands into ("INTO" lines: there should be none).
##   -- --probe probe_furniture_map        one JSON line a room, "MAP {...}" (no picture; tools may draw it)
const Kit := preload("res://tests/duel_c_kit.gd")
const Arenas := preload("res://scripts/duel/duel_arenas.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for arena: String in Arenas.SOCIAL:
		for n: int in [2, 3, 4, 6, 8]:
			if n > 2 and not arena in Arenas.GROUP:
				continue
			var o := {"mode": "net", "party": true, "dedicated": true, "probe": true, "arena": arena, "players": n}
			if n == 6:
				o.teams = true
			if n == 8:
				o.open_arena = true
			var m := Kit.start(self, o)
			await Kit.wait_phase(self, m, "bow", 600)
			var c := m.court
			var row := {"arena": arena, "n": n, "ward": [c.ward.x0, c.ward.x1, c.ward.z0, c.ward.z1], "spawns": [], "props": []}
			for s: Marker3D in c.spawns:
				row.spawns.append([snappedf(s.position.x, 0.01), snappedf(s.position.z, 0.01)])
			for b: Breakable in Breakable.all:
				if c.is_ancestor_of(b):
					var boxes := []
					for cs: Node in b.get_children():
						if cs is CollisionShape3D and cs.shape != null:
							var bb: AABB = (cs as CollisionShape3D).shape.get_debug_mesh().get_aabb()
							var ring := []
							for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
								var at: Vector3 = cs.global_transform * (bb.position + Vector3(q.x, 0, q.y) * bb.size)
								ring.append([snappedf(at.x, 0.01), snappedf(at.z, 0.01)])
							var y0: float = (cs.global_transform * bb).position.y
							if y0 < 2.0 and (cs.global_transform * bb).end.y > 0.15:
								boxes.append(ring)
					if not boxes.is_empty():
						row.props.append([b.model if b.model != "" else String(b.name), b.is_in_group(&"party_furniture"), boxes])
			row.others = []   # relics, hanging signs, rinse springs: [name, x, z, radius]
			if c.relics != null:
				for p: Dictionary in c.relics.props:
					row.others.append([p.get("kind", "relic"), snappedf(p.foot.x, 0.01), snappedf(p.foot.z, 0.01), p.radius])
				for s: Node3D in c.relics.signs:
					row.others.append(["sign", snappedf(s.global_position.x, 0.01), snappedf(s.global_position.z, 0.01), 0.9])
			if c.get("springs") != null:
				for at: Vector3 in c.springs.pads:
					row.others.append(["spring", snappedf(at.x, 0.01), snappedf(at.z, 0.01), c.springs.radius])
			for b: Breakable in Breakable.all:   # what each piece of furniture stands into, by the engine's own shapes
				if c.is_ancestor_of(b) and b.is_in_group(&"party_furniture"):
					for cs: Node in b.get_children():
						if not (cs is CollisionShape3D):
							continue
						var q := PhysicsShapeQueryParameters3D.new()
						q.shape = cs.shape
						q.transform = cs.global_transform.translated(Vector3.UP * 0.02)
						q.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY
						q.exclude = [b.get_rid()]
						for r: Dictionary in c.get_world_3d().direct_space_state.intersect_shape(q):
							print("INTO ", arena, n, " ", b.model, " ", b.position.snappedf(0.01), " ", r.collider.name, " ", (r.collider as Breakable).model if r.collider is Breakable else "")
			print("MAP ", JSON.stringify(row))
			await Kit.close(self, m)
	get_tree().quit()
