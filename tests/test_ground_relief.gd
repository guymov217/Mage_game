extends Node
## Geometry used by the three social patches. No graphics device required.
const Surf := preload("res://scripts/duel/surf_fx.gd")
var t


func test_shared_shapes_do_not_allocate_a_mesh_per_cast() -> void:
	var seen := []
	for kind: String in Surf.KINDS:
		var shape: ArrayMesh = Surf.model(kind)
		t.check(shape != null and shape == Surf.model(kind), kind + " has a stable cache entry")
		t.check(not seen.has(shape), kind + " uses its own geometry")
		seen.append(shape)
		t.eq(shape.get_surface_count(), 1, kind + " single pass")
		t.check(shape.surface_get_material(0) is ShaderMaterial, kind + " has an animated surface")
	t.check(Surf.model("unknown") == null, "unknown surfaces have no visual fallback")


func test_relief_and_spray_fit_the_culling_volume() -> void:
	for kind: String in Surf.KINDS:
		var shape: ArrayMesh = Surf.model(kind)
		var data := shape.surface_get_arrays(0)
		var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var tags: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var parts := {}
		var top := 0.0
		var valid := true
		for i in positions.size():
			var p := positions[i]
			valid = valid and p.is_finite() and shape.custom_aabb.has_point(p)
			top = maxf(top, p.y)
			var tag := roundi(tags[i].x)
			parts[tag] = int(parts.get(tag, 0)) + 1
		t.check(valid and positions.size() <= 11000, kind + " bounded triangle list")
		if kind == "water":
			t.check(parts.get(1, 0) >= 300 and parts.get(0, 0) > 1000, "spray and flowing surface")
		else:
			t.check(top > 0.25 and parts.get(2, 0) >= 600, kind + " stands proud of the floor")
			t.eq(parts.has(3), kind == "frost_star", "only the star has forked branches")
