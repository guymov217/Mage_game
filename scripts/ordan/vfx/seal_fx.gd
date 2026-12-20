extends RefCounted
## The Academy's seal closes on the hands at the final bell. Each diamond
## rides the same forearm transform as the hand, even while the owner falls.


static func palms(w: Wizard) -> void:
	if not is_instance_valid(w) or not is_instance_valid(w.f):
		return
	var data := VfxData.dict("vfx.duel.seal")
	var tile := float(data.tile_m) * w.f.S
	for side: String in ["L", "R"]:
		if not CastBody.hand_there(w, side):
			continue
		var part: VoxelPart = w.f.arm[side].fore
		var seal := VoxelShape.new()
		seal.name = "WardSeal"
		part.add_child(seal)
		seal.position = w.f.hand_point
		var cubes := []
		var radius := int(data.radius_tiles)
		for j in range(-radius, radius + 1):
			var dx := radius - absi(j)
			for i in ([0] if dx == 0 else [-dx, dx]):
				cubes.append(VoxelShape.cube(Vector3(i, j, 0) * tile, tile, VfxData.col("vfx.ward.color"), float(data.energy)))
		seal.set_cubes(cubes)
		var tw := seal.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(seal, "scale", Vector3.ZERO, float(data.close_s))
		tw.tween_callback(seal.queue_free)
