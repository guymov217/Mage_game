extends OrdanTest
## One deliberate cast per ordered pair. The scene supplies collision, positions and lifetimes.
const Art := preload("res://scripts/ordan/vfx/mixed_fx.gd")


func test_all_ordered_bodies_and_field_shapes() -> void:
	var profiles: Dictionary = Tuning.value("combo.duel_profiles")
	var pal := VfxPalette.get_default()
	var node := VoxelShape.new()
	var seen := {}
	var largest := 0
	eq(profiles.size(), 49, "all directed pairs including the doubles")
	for key: String in profiles:
		var row: Dictionary = profiles[key]
		var schools := key.split("+")
		var spec := SpellSpec.new()
		spec.subject = schools[0]
		spec.payload = schools[1]
		spec.form = "bolt"
		spec.perfect = true
		var base := VoxelShape.body(spec.subject, 0.45, "travel", VfxSeed.rng(8, "body", 1), pal)
		var before := base.size()
		Art.mark(base, spec, 0.45, 1, pal)
		check(base.size() > before, key + " has a frontal mark on a perfect cast")
		var tag := str(base)
		check(not seen.has(tag), key + " has its own outline")
		seen[tag] = true
		var field := {"at": Vector3(1, 0, -2), "to": Vector3(3, 0.2, -7), "shape": row.shape, "radius": row.radius, "life": row.life_s}
		for t: float in [0.0, 0.34, 0.89]:
			Art.draw(node, field, float(row.life_s) * t, row.id, spec.subject, spec.payload)
			check(node.count > 0, key + " draws a contact response")
			check(node.transform.is_finite(), key + " keeps a finite field transform")
			largest = maxi(largest, node.count)
		Art.draw(node, field, float(row.life_s), row.id, spec.subject, spec.payload)
		eq(node.get_instance_shader_parameter("fade"), 0.0, key + " fades on expiry")
	node.free()
	at_most(largest, 512, "bounded field geometry")
	report("49 Bolt geometries, largest sampled field %d cells" % largest)


func test_single_and_failed_casts_leave_no_pair_mark() -> void:
	var spec := SpellSpec.new()
	spec.subject = "fire"
	var cubes := []
	Art.mark(cubes, spec, 0.4, 0, VfxPalette.get_default())
	spec.payload = "air"
	for quality in [RecognitionResult.Quality.MIXTURE, RecognitionResult.Quality.CRUMBLE, RecognitionResult.Quality.BACKFIRE]:
		spec.quality = quality
		Art.mark(cubes, spec, 0.4, 0, VfxPalette.get_default())
	eq(cubes.size(), 0, "an unintended mixture never shows a deliberate reaction")
