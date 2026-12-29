extends "res://tests/pair_wave_kit.gd"
## Compare the actual paint buffers through the player's camera. No clock
## overrides or injected contacts: sample the first and last unscaled frames.
const Sun := preload("res://scripts/duel/pairs/shadow_projection.gd")


func _span(c: Node, cam: Camera3D) -> float:
	var out := []
	c.paint(out)
	var lo := INF
	var hi := -INF
	for cube: Array in out:
		var x := cam.unproject_position(cube[0]).x
		lo = minf(lo,x)
		hi = maxf(hi,x)
	t.check(out.size() >= 16 and out.size() <= 920 and is_finite(hi-lo), "finite projected silhouette within the voxel cap")
	return (hi-lo) / get_viewport().get_visible_rect().size.x


func test_twelve_metre_silhouette_leads_the_body() -> void:
	var widths := []
	for low: bool in [true,false]:
		var m := await duel()
		await lane(m,12.0,5.0)
		var f := m.wizard(1).f
		var cam: Camera3D = m.inputs[0].cam
		for fixture: Light3D in Sun.fixtures(m.court):
			fixture.hide()
		var lamp := OmniLight3D.new()
		m.court.add_child(lamp)
		lamp.light_energy = 12.0
		lamp.omni_range = 14.0
		lamp.global_position = f.torso.global_position + (Vector3(0,0.85,3.0) if low else UP * 4.0)
		var c := await cast_pair(m,BOOK.sundial,"bolt",f.torso.global_position)
		if t.check(is_instance_valid(c) and c.ev.stroke != null and c.home.room.spent(c.ev), "paid 12 m Bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(2*HZ,func(): return notes.has("projected")), "actual 12 m contact"):
				var early := _span(c,cam)
				await Kit.steps(self, floori(float(c.cfg.tell_s) * HZ) - 1)
				var late := _span(c,cam)
				widths.append(late)
				print("SUNDIAL 12m low=",low," shadow_m=",notes.projected," width=",early," -> ",late)
				t.check(not notes.has("measured") and (not low or late > early * 2.0), "shadow moves first")
				t.check(await until(5,func(): return notes.has("measured")), "body follows the print")
				t.check((notes.measured > 1.0) == low, "correct direction")
				c.retire()
				t.check(not f.has_meta(&"measure_owner") and not c.busy(), "retiring mid-step restores the body")
		await Kit.close(self,m)
	t.check(widths.size() == 2 and widths[0] > widths[1] * 2.0, "long and overhead prints read differently at range")
