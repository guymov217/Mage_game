extends Node
## Check the same clock-driven geometry used by hosts and guests.
const Marks := preload("res://scripts/duel/beast_marks.gd")
const View := preload("res://scripts/ordan/maps/relic_view.gd")
const Coop := preload("res://scripts/duel/coop_creatures.gd")
const Open := preload("res://scripts/duel/open_creatures.gd")
var t


func test_warnings_hold_the_range_and_six_different_silhouettes() -> void:
	var at := Vector3(2.0, 1.1, -4.0)
	var windups := []
	var impacts := []
	for kind: String in Marks.PALETTE:
		var radius := Tuning.f(Open.RADII[kind]) if Open.RADII.has(kind) else float(Coop.CAST_RADIUS[kind])
		for time in [0.0, 0.35, 0.98]:
			var cells := []
			Marks._windup(cells, kind, at, radius, time)
			var outline := []
			var bearings := 0
			var farthest := 0.0
			for v: Array in cells:
				var p: Vector3 = v[0] - at
				var d := Vector2(p.x, p.z).length()
				if is_equal_approx(d, radius):
					bearings += 1
				farthest = maxf(farthest, d)
				outline.append(p / radius)
			t.check(bearings >= 16 and farthest <= radius + 0.001, kind + " keeps the same danger edge")
			t.check(cells.size() <= 225, kind + " bounded warning")
			cells.clear()
			Marks._burst(cells, kind, at, radius, time)
			t.check(cells.size() <= 144, kind + " bounded impact")
			if time == 0.35:
				var bloom := []
				for v: Array in cells:
					bloom.append((v[0] - at) / radius)
				t.check(not windups.has(outline) and not impacts.has(bloom), kind + " has its own positions independent of paint")
				windups.append(outline)
				impacts.append(bloom)


func test_spills_share_one_plane_and_all_relic_cues_retire() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var film: Mesh
	for kind: String in View.COLORS:
		var radius := Tuning.f("relics.spill_m") if kind != "seed" else 0.0
		var view := View.new()
		holder.add_child(view)
		view.setup(kind, radius)
		view.change(1, 0)
		view.update_effect(1, 3.0, 6.0)
		t.check(view.active and view._effect.visible and view._bits.instance_count == 96, kind + " single fixed batch")
		if kind in ["acid", "oil"]:
			if film == null:
				film = view._pool.mesh
			t.check(view._pool.mesh == film and film is PlaneMesh, "shared liquid surface")
			t.check(is_equal_approx(view._pool.scale.x, radius * 2.0) and view._pool.scale.z == view._pool.scale.x, "diameter matches reach")
		else:
			t.check(view._pool == null, kind + " no extra surface")
		view.change(2, 1)
		if kind in ["glass", "tomb", "flask", "bell"]:
			view.update_effect(2, Tuning.f("relics.rearm_s") - 0.17, 1.0)
			t.check(view.active, kind + " burst stays visible")
			view.update_effect(2, Tuning.f("relics.rearm_s") - 0.51, 1.0)
		t.check(not view.active and not view._effect.visible, kind + " hides at expiry")
	holder.queue_free()
