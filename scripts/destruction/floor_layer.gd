class_name FloorLayer
extends StaticBody3D
## The floor's bottom (docs/tech/destruction.md section 8): the BEDROCK, one static box under the whole arena on the
## world layer, its top at -floor.tile_t_m. It never breaks: a crater is at most one tile deep (the tiles are the
## structure asset's "tile" blocks, grounded on it), so nobody falls into an abyss. Drawn as rough bedding stone (darker,
## rubble-textured): what a broken tile reveals. Through-layers (the gallery's boards, an ice sheet) have no bedrock under
## them by construction: they rest on their own supports and are marked `through` (Breakable meta).

var top_y := -0.2


static func build(holder: Node3D, rect: Rect2, top: float, drawn: bool) -> FloorLayer:
	var f := FloorLayer.new()
	f.name = "Bedrock"
	f.top_y = top
	f.collision_layer = VoxelPart.LAYER_WORLD
	f.collision_mask = 0
	holder.add_child(f)
	var depth := 1.0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(rect.size.x, depth, rect.size.y)
	cs.shape = bs
	cs.position = Vector3(rect.get_center().x, top - depth * 0.5, rect.get_center().y)
	f.add_child(cs)
	if drawn:
		var mi := MeshInstance3D.new()
		mi.name = "BeddingStone"
		var pm := PlaneMesh.new()
		pm.size = rect.size
		mi.mesh = pm
		mi.position = Vector3(rect.get_center().x, top + 0.002, rect.get_center().y)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.27, 0.24)
		m.roughness = 1.0
		var nt := NoiseTexture2D.new()
		nt.width = 256
		nt.height = 256
		nt.seamless = true
		var fn := FastNoiseLite.new()
		fn.seed = 7
		fn.noise_type = FastNoiseLite.TYPE_CELLULAR
		fn.frequency = 0.06
		fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		nt.noise = fn
		nt.color_ramp = Gradient.new()
		nt.color_ramp.set_color(0, Color(0.45, 0.42, 0.38))
		nt.color_ramp.set_color(1, Color(1.0, 0.96, 0.9))
		m.albedo_texture = nt
		m.uv1_scale = Vector3(rect.size.x / 1.5, rect.size.y / 1.5, 1.0)
		mi.material_override = m
		f.add_child(mi)
	return f
