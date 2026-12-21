extends Node
## Use the same field descriptions on a host and on a joining guest.
## Only the clock and two endpoints drive the art.
const Art := preload("res://scripts/ordan/vfx/mixed_fx.gd")
const Terrain := preload("res://scripts/ordan/vfx/mixed_terrain.gd")
var t


func test_ground_material_is_irregular_local_and_replayable() -> void:
	var rows: Dictionary = Tuning.value("combo.duel_profiles")
	var bias := float(Tuning.value("combo.duel").collider_bias_m)
	var pal := VfxPalette.get_default()
	var seen := {}
	for row: Dictionary in rows.values():
		var id := String(row.id)
		if id not in Terrain.TYPES:
			continue
		var r := float(row.radius)
		var end := Vector3(0.0, -0.32, 9.0) if row.shape == "corridor" else Vector3.ZERO
		var here := []
		var late_join := []
		var after := []
		Terrain.relief(here, id, r, 0.33, end, bias, pal)
		Terrain.relief(late_join, id, r, 0.33, end, bias, pal)
		Terrain.relief(after, id, r, 0.57, end, bias, pal)
		t.check(here == late_join and here != after, id + " repeats at a given instant and moves over time")
		var highest := -INF
		var furthest := 0.0
		var radii := {}
		for c: Array in here:
			var p: Vector3 = c[0]
			var along := clampf(p.z / end.z, 0.0, 1.0) if end.z > 0.0 else 0.0
			var local := p - end * along
			var distance := Vector2(local.x, local.z).length()
			highest = maxf(highest, local.y + float(c[1]) * 0.5 + bias)
			furthest = maxf(furthest, distance)
			radii[roundi(distance / r * 32.0)] = true
		t.check(highest > 0.14 and highest < 1.0, id + " material has a readable vertical profile")
		t.check(furthest > r * 0.50 and furthest <= r * 1.08, id + " relief stays in the live footprint")
		t.check(radii.size() > 6, id + " relief covers irregular depths")
		var signature := hash(here)
		t.check(not seen.has(signature), id + " has its own material")
		seen[signature] = id
	t.eq(seen.size(), Terrain.TYPES.size(), "every ground material uses a real profile")


func test_persistent_host_and_guest_fields_keep_transform_budget_and_expiry() -> void:
	var rows: Dictionary = Tuning.value("combo.duel_profiles")
	var at := Vector3(1, 0.07, -2)
	var to := Vector3(6.5, 0.14, -38)
	var host := VoxelShape.new()
	var guest := VoxelShape.new()
	var samples := 0
	for key: String in rows:
		var row: Dictionary = rows[key]
		if row.shape not in ["pool", "roll", "corridor", "cloud", "vortex"]:
			continue
		var schools := key.split("+")
		var life := float(row.life_s)
		var v := {"at":at, "to":to, "shape":row.shape, "radius":row.radius, "life":life}
		var replica := v.duplicate()
		v.born = 0.27
		v["until"] = 0.27 + life
		var unchanged := v.duplicate()
		for age: float in [0.0, 0.2, 0.44, life]:
			Art.draw(host, v, age, row.id, schools[0], schools[1])
			Art.draw(guest, replica, age, row.id, schools[0], schools[1])
			t.check(host.count > 0 and host.count <= 512 and host.count == guest.count, key + " bounded both ways")
			t.check(host.transform == guest.transform and host.transform.origin == at, key + " identical anchor")
			var dir := to - at
			dir.y = 0.0
			t.check(host.transform.basis.z.dot(dir.normalized()) > 0.999, key + " follows the shot")
		t.check(is_zero_approx(float(host.get_instance_shader_parameter("fade"))), key + " disappears at expiry")
		t.check(v == unchanged, key + " leaves authority data untouched")
		samples += 1
	t.eq(samples, 11, "all persistent combination fields")
	host.free()
	guest.free()
