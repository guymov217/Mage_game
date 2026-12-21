extends Node

var t


# The dummy renderer returns identity transforms from MultiMesh. Measure
# the actual boxes just before the game writes them to its draw buffers.
class Probe extends RuneSigil:
	var highest := 0.0

	func _fill() -> void:
		highest = 0.0
		super._fill()

	func _write(p: Vector3, axis: Basis, c: Color, e: float, bevel: float, sheen: float) -> void:
		if Vector2(p.x, p.z).length() > R * 0.45:
			highest = maxf(highest, p.y + absf(axis.y.y) * 0.5)
		super._write(p, axis, c, e, bevel, sheen)


func test_original_radii_and_instance_budgets() -> void:
	var budget := RuneSigil.d("budget")
	for sc: String in RuneSigil.SCHOOLS:
		for size in 3:
			var seal := Probe.new()
			seal.setup(sc, size, 7)
			seal.start_wait()
			var limit := int(budget.wait_voxels[size])
			var peak := 0
			for step in 24:
				seal.tick(1.0 / 15.0, Vector3(0, 2, 4))
				peak = maxi(peak, seal.voxels())
			var mid := 0
			for step in 12:
				seal.tick(1.0 / 15.0, Vector3(0, 2, 12))
				mid = maxi(mid, seal.voxels())
			var highest := seal.highest
			t.check(highest > 0.12 * seal.R, "silhouette at 12 m for %s %d (%s)" % [sc, size, highest])
			seal.trip(Vector3.RIGHT * seal.R * 0.8)
			for step in 6:
				seal.tick(1.0 / 60.0, Vector3(0, 2, 4))
			print("   ", sc, "/", size, " near ", peak, " far ", mid, " warn ", seal.voxels(), " height ", highest)
			t.eq(seal.R, RuneTrap.radius_of(sc, size), "trigger area for " + sc)
			t.check(seal.peak_voxels("wait") <= limit, "armed voxel budget " + sc)
			t.check(seal.draws() <= int(budget.tk_draws if sc == "telekinesis" else budget.wait_draws), "draw budget " + sc)
			seal.free()
