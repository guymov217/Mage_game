extends Node
## EVERY SPELL IS PHYSICAL, Walls (docs/tech/spell_physics.md 4.2, 4.3, M3): a medium Wall (fire, air, telekinesis, water) is an
## analytic box every live spell body crossing it is slowed and bent by, by momentum, never a fixed angle: a light fire bolt
## bends far more through an air wall than a heavy stone (the doc's 27 and 9 deg); fire into a water wall becomes steam; a
## solid Wall (earth, ice) raised by the Wall spell is a Breakable: a bolt stops at it, it loses hp.

var t

const CAST0 := 900000


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


func _crossing(cast: int) -> Dictionary:
	for k: String in SpellPhysics.current.crossings.keys():
		var r: Dictionary = SpellPhysics.current.crossings[k]
		if int(r.cast) == cast:
			return r
	return {}


func test_an_air_wall_bends_by_momentum() -> void:
	var c := _court()
	await _steps(4)
	var phys := SpellPhysics.current
	var sz: Array = VfxData.arr("vfx.form.wall.size_m")
	var res := {}
	var n := 0
	for school: String in ["fire", "earth"]:
		SolidPieces.current.clear()
		phys.clear()
		# (an air wall across the lane at z 0, its face to the caster)
		phys.add_medium("air", CAST0 + 90, Vector3(6.0, 0.0, 0.0), Basis.IDENTITY, Vector3(float(sz[0]), float(sz[1]), float(sz[2])), 5.0)
		var cast := CAST0 + n
		n += 1
		SpellPhysics.bolt({"school": school, "from": Vector3(6.0, 1.2, -6.0), "to": Vector3(6.0, 1.2, 6.0), "size": 1, "cast": cast})
		await _steps(100)
		var r := _crossing(cast)
		t.check(not r.is_empty(), "%s crossed the air wall" % school)
		res[school] = float(r.get("deflect_deg", 0.0))
		if not r.is_empty():
			t.check((r.v_out as Vector3).y > (r.v_in as Vector3).y, "%s: the air wall lifts it (up-draft)" % school)
	t.check(float(res.fire) > 2.0 * float(res.earth), "a light fire bolt bends far more than a heavy stone (%.1f vs %.1f deg)" % [res.fire, res.earth])
	t.check(float(res.fire) > 15.0 and float(res.fire) < 40.0, "fire bends about 27 deg (%.1f)" % res.fire)
	t.check(float(res.earth) > 3.0 and float(res.earth) < 15.0, "stone bends about 9 deg (%.1f)" % res.earth)
	c.queue_free()


func test_fire_into_a_water_wall_is_steam() -> void:
	var c := _court()
	await _steps(4)
	var phys := SpellPhysics.current
	SolidPieces.current.clear()
	phys.clear()
	phys.add_medium("water", CAST0 + 190, Vector3(6.0, 0.0, 0.0), Basis.IDENTITY, Vector3(2.0, 2.0, 0.4), 5.0)
	var p := SpellPhysics.bolt({"school": "fire", "from": Vector3(6.0, 1.2, -6.0), "to": Vector3(6.0, 1.2, 6.0), "size": 1, "cast": CAST0 + 100})
	await _steps(80)
	t.check(p.state == SolidPieces.GONE and p.outcome == "steam", "the fire bolt became steam in the water wall (%s)" % p.outcome)
	t.check(p.pos.z < 0.6, "it went no further than the wall (z %.2f)" % p.pos.z)
	var stone := SpellPhysics.bolt({"school": "earth", "from": Vector3(6.0, 1.2, -6.0), "to": Vector3(6.0, 1.2, 6.0), "size": 1, "cast": CAST0 + 101})
	await _steps(80)
	var r := _crossing(CAST0 + 101)
	t.check(not r.is_empty() and (r.v_out as Vector3).length() < (r.v_in as Vector3).length() - 1.0 or stone.state != SolidPieces.FLY,
		"a stone through water is slowed hard (%s)" % [r])
	c.queue_free()


## The Wall spell raised through the director: earth is a Breakable a bolt stops at; air is a medium a bolt bends in.
func test_the_wall_spell_is_physical() -> void:
	var c := _court()
	await _steps(4)
	var d := VfxDirector.attach(c, true)
	d.feel.drive_time_scale = false
	d.floor_y = 0.0
	var n0 := Breakable.all.size()
	var fx := d.play({"school": "earth", "form": "wall", "size": 1, "charge": 1.0, "from": Vector3(6.0, 1.25, -6.0), "to": Vector3(6.0, 0.0, 0.0),
		"surface": "floor", "hold_frames": 2})
	for s in 120:
		await _steps(1)
	t.check(fx._wall_brk != null and is_instance_valid(fx._wall_brk), "the earth wall is a Breakable (%d -> %d)" % [n0, Breakable.all.size()])
	if fx._wall_brk != null and is_instance_valid(fx._wall_brk):
		var hp0 := float(fx._wall_brk.hp)
		var p := SpellPhysics.bolt({"school": "fire", "from": Vector3(6.0, 1.2, -6.0), "to": Vector3(6.0, 1.2, 6.0), "size": 1, "cast": CAST0 + 300})
		await _steps(80)
		t.check(p.state != SolidPieces.FLY and p.pos.z < 0.6, "a fire bolt stops at the earth wall (z %.2f)" % p.pos.z)
		t.check(fx._wall_brk == null or not is_instance_valid(fx._wall_brk) or fx._wall_brk.hp < hp0, "the wall took it")
	d.clear()
	await _steps(30)
	var fx2 := d.play({"school": "air", "form": "wall", "size": 1, "charge": 1.0, "from": Vector3(6.0, 1.25, -6.0), "to": Vector3(6.0, 0.0, 0.0),
		"surface": "floor", "hold_frames": 2})
	for s in 120:
		await _steps(1)
	t.check(not fx2._wall_med.is_empty(), "the air wall is a medium")
	c.queue_free()


# A manually stepped director has no end-of-frame deletion pass. Exercise
# real collision bodies with Sfx loaded, including interrupted walls.
func test_manual_wall_releases_its_segments_before_the_next_frame() -> void:
	var d := VfxDirector.new()
	d.manual = true
	d.feel.drive_time_scale = false
	var children := d.get_child_count()
	var registered := Breakable.all.size()
	for school in ["earth", "ice"]:
		for interrupt in [true, false]:
			var fx := d.play({"school": school, "form": "wall", "size": 1, "from": Vector3(0, 1, 0),
				"to": Vector3(0, 0, -8), "surface": "floor", "hold_frames": 2})
			for i in 120:
				d.step(1.0 / 60.0)
			var ids := []
			for segment in fx.wall.segs:
				ids.append(segment.get_instance_id())
				ids.append(segment.whole_shape.get_instance_id())
				ids.append(segment.whole_shape.shape.get_instance_id())
			var label := "%s interrupted=%s" % [school, interrupt]
			t.check(not ids.is_empty(), label + " raised physical cover")
			if interrupt:
				d.clear()
			else:
				for i in 720:
					d.step(1.0 / 60.0)
			t.eq(d.live(), 0, label + " ended")
			t.eq(d.get_child_count(), children, label + " no retained child")
			t.eq(Breakable.all.size(), registered, label + " no stale registration")
			t.check(ids.all(func(id): return not is_instance_id_valid(id)), label + " released bodies, colliders and shapes")
	d.free()
