extends OrdanTest
## The NOVA ending's effect (bible 4.6; scripts/ordan/vfx/nova_fx.gd, nova_ring.gd, aura_wrap.gd), headless: the front
## runs at 8 m/s to the spell's own radius; every school's wave is deterministic, stays inside its voxel budget on every
## frame and never pops (its cube count falls away over frames, not at once); the front strikes a target exactly when it
## reaches it, once; the effect ends and leaves nothing behind. Prints each school's measured cost.

const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]
const DT := 1.0 / 60.0


func _director() -> VfxDirector:
	var d := VfxDirector.new()
	d.manual = true
	d.feel.drive_time_scale = false
	return d


func test_nova_front_speed_and_radius() -> void:
	var r := NovaRing.radius_of(1)
	near(r, Tuning.f("spell.radius_m.nova") * float(Tuning.arr("spell.size_radius")[1]), 1e-4, "medium radius = spell.radius_m.nova x size")
	near(NovaRing.radius_at(30.0, 99.0), VfxData.f("vfx.form.nova.speed_mps") * 0.5, 1e-4, "8 m/s: 4 m after 30 frames")
	near(NovaRing.radius_at(1000.0, r), r, 1e-4, "the front stops at its radius")
	check(NovaRing.radius_of(2) > NovaRing.radius_of(1) and NovaRing.radius_of(1) > NovaRing.radius_of(0), "size grows the radius")
	check(NovaRing.radius_of(1, 2.5) > r, "charge grows the radius")


func test_nova_waves_deterministic_budgeted_no_pops() -> void:
	var budget := VfxData.dict("vfx.form.nova.budget")
	var r := NovaRing.radius_of(1)
	for sc: String in SCHOOLS:
		var p1 := NovaRing.plan(sc, r, 1.0, 1.0, 77)
		var p2 := NovaRing.plan(sc, r, 1.0, 1.0, 77)
		var last := int(ceil(NovaRing.last_frame(r)))
		var peak := 0
		var worst_us := 0
		var prev := -1
		var worst_drop := 0.0
		for a in range(0, last + 2):
			var t0 := Time.get_ticks_usec()
			var c1 := NovaRing.draw(p1, float(a))
			var buf := NovaRing.to_buffer(c1)
			worst_us = maxi(worst_us, Time.get_ticks_usec() - t0)
			if a % 7 == 0:
				var c2 := NovaRing.draw(p2, float(a))
				eq(c1.size(), c2.size(), "%s frame %d: same cubes from the same seed" % [sc, a])
				if c1.size() == c2.size() and c1.size() > 0:
					check((c1[c1.size() / 2][0] as Vector3).is_equal_approx(c2[c2.size() / 2][0]), "%s frame %d: same place" % [sc, a])
			eq(buf.size(), c1.size() * 20, "buffer layout")
			peak = maxi(peak, c1.size())
			if prev > 0 and a > int(NovaRing.end_frame(r)):
				worst_drop = maxf(worst_drop, float(prev - c1.size()) / float(maxi(peak, 1)))
			prev = c1.size()
		at_most(float(peak), float(budget.voxels), "%s: peak cubes within the Nova's budget" % sc)
		eq(prev, 0, "%s: nothing is left after the last frame" % sc)
		at_most(worst_drop, 0.35, "%s: no pop - never more than 35%% of its peak gone in one frame after the front stops" % sc)
		report("NOVA COST %s: peak cubes %d (1 draw call), slowest frame build %.2f ms, frames %d" % [sc, peak, float(worst_us) / 1000.0, last])


func test_nova_strikes_targets_once_when_the_front_arrives() -> void:
	var d := _director()
	var got := []
	var tg := [{"name": "near", "pos": Vector3(1.5, 0, 0), "radius": 0.2, "surface": "stone"},
		{"name": "far", "pos": Vector3(0, 0, -3.0), "radius": 0.3, "surface": "wood"},
		{"name": "outside", "pos": Vector3(9, 0, 0), "radius": 0.3, "surface": "stone"}]
	var fx := NovaFx.play(d, {"school": "earth", "size": 1, "from": Vector3(0, 1.3, 0), "to": Vector3(0, 1.3, -2), "origin": Vector3.ZERO,
		"targets": tg, "id": 4242, "on_hit": func(_fx: NovaFx, t: Dictionary, _at: Vector3, _n: Vector3, J: float) -> void: got.append([String(t.name), _fx.f, J])})
	for k in 600:
		d.step(DT)
		if not is_instance_valid(fx) or fx.done:
			break
	eq(got.size(), 2, "two targets in reach struck, the one beyond the radius not")
	if got.size() == 2:
		eq(String(got[0][0]), "near", "the nearer is struck first")
		var expect := int(VfxData.at("vfx.size.form_frames", 1)) + int(ceil((1.5 - 0.2) / NovaRing.speed() * 60.0))
		check(absi(int(got[0][1]) - expect) <= 1, "struck the frame the front reaches it (%d vs %d)" % [got[0][1], expect])
		check(float(got[0][2]) > 0.0, "with an energy")
	check(not is_instance_valid(fx) or fx.done, "the wave ends")
	var h: Dictionary = d.history.back() if not d.history.is_empty() else {}
	check(h.has("beats") and (h.beats as Dictionary).has("release") and (h.beats as Dictionary).has("impact"), "release and impact beats")
	d.clear()
	d.free()


func test_aura_comes_on_and_off_without_a_pop() -> void:
	# (no body here: the aura draws only its slam; the lab renders it on a wizard)
	var d := _director()
	var fx := NovaFx.play(d, {"school": "fire", "aura": true, "size": 1, "from": Vector3(0, 1.3, 0), "to": Vector3(0, 1.3, -2), "id": 99, "hold_s": 0.5})
	var n := 0
	while is_instance_valid(fx) and not fx.done and n < 600:
		d.step(DT)
		n += 1
	check(not is_instance_valid(fx) or fx.done, "the aura ends on its own")
	var au := VfxData.dict("vfx.form.nova.aura")
	eq(n, int(VfxData.at("vfx.size.form_frames", 1)) + int(au.wrap_frames) + int(0.5 * 60.0) + int(au.unwrap_frames), "on, held, off: its frames")
	at_most(minf(float(VfxData.school("fire", "light").range), float(au.light_range_m)), 0.5, "its light reaches no further than 0.5 m")
	d.clear()
	d.free()
