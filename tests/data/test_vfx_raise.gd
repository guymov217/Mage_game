extends OrdanTest
## The RAISE form (scripts/ordan/vfx/raise_fx.gd, data/vfx_raise.json; bible 4.6), headless with the director stepped by
## hand: its data is documented; every school's Rising and the Pit play every beat in order and end on their own; the
## thing grows one voxel row at a time (never shrinking while it rises); it is deterministic; it stays inside its budget
## (bible 6.11, held to the Wall's); the Pit's depth comes back to level; the names come from the grammar.

const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]
const DT := 1.0 / 60.0


func _director() -> VfxDirector:
	var d := VfxDirector.new()
	d.manual = true
	d.feel.drive_time_scale = false
	return d


func _play(d: VfxDirector, sc: String, rev: bool, id_: int, size := 1) -> RaiseFx:
	return RaiseFx.play(d, {"school": sc, "size": size, "charge": 1.0, "from": Vector3(0, 1.4, 6), "to": Vector3(1.2, 0, -6),
		"id": id_, "hold_frames": 6, "reversed": rev})


func test_raise_data_is_documented() -> void:
	var keys := RaiseData.keys()
	at_least(keys.size(), 10, "raise entries")
	for k: String in keys:
		var e := RaiseData.entry(k)
		check(e.has("value"), "%s has a value" % k)
		check(e.has("doc") and String(e.doc) != "", "%s has a doc" % k)
	for sc: String in SCHOOLS:
		check(not RaiseData.school(sc).is_empty(), "raise.school.%s" % sc)


func test_every_school_rises_beat_by_beat() -> void:
	for sc: String in SCHOOLS:
		for rev: bool in [false, true]:
			var d := _director()
			var fx := _play(d, sc, rev, 41)
			var last_rows := -1
			var grew_ok := true
			var top_max := 0.0
			var frames := 0
			# (the director frees an effect the step it ends: keep what is checked as it plays)
			var beats := {}
			var rise_f := fx.rise_f
			var top_f := fx.top_f
			var height := fx.height
			var row_m := fx.row_m
			var rows_total := fx.rows_total
			var slab := float(int(fx.sh.get("slab_rows", 0))) * row_m if sc == "telekinesis" and not rev else 0.0
			var depth_end := -1.0
			var peak := [0, 0]
			while is_instance_valid(fx) and not fx.done and frames < 900:
				d.step(DT)
				frames += 1
				if not is_instance_valid(fx):
					break
				beats = fx.beats.duplicate(true)
				peak = [fx.peak_voxels, fx.peak_emitters]
				depth_end = fx.pit_depth
				if fx.f > rise_f and fx.f <= top_f:
					var h := fx.pit_depth if rev else fx.top_y
					var rows := int(round(h / row_m))
					if rows < last_rows:
						grew_ok = false
					last_rows = rows
				top_max = maxf(top_max, fx.pit_depth if rev else fx.top_y)
			var tag := "%s%s" % [sc, " pit" if rev else ""]
			check(frames < 900, "%s ends on its own" % tag)
			check(grew_ok, "%s grows row by row, never back while rising" % tag)
			for b: String in ["orb", "release", "disc", "rise", "hold", "end", "done"]:
				check(beats.has(b), "%s beat %s" % [tag, b])
			if beats.has("end"):
				check(int(beats.release.f) < int(beats.disc.f) and int(beats.disc.f) < int(beats.rise.f)
					and int(beats.rise.f) < int(beats.hold.f) and int(beats.hold.f) < int(beats.end.f), "%s beats in order" % tag)
				eq(int(beats.rise.f) - int(beats.disc.f), int(RaiseData.dict("raise.frames").disc), "%s disc lasts 0.3 s" % tag)
			near(top_max, height + slab, row_m * 1.01, "%s reaches its height" % tag)
			eq(depth_end, 0.0, "%s level again" % tag)
			var b := RaiseData.dict("raise.budget")
			at_most(int(peak[0]), int(b.voxels), "%s voxels within budget" % tag)
			at_most(int(peak[1]), int(b.emitters), "%s emitters within budget" % tag)
			report("%s: voxels %d emitters %d rows %d" % [tag, int(peak[0]), int(peak[1]), rows_total])
			d.clear()
			d.free()


func test_raise_is_deterministic() -> void:
	for sc: String in SCHOOLS:
		var q := {"school": sc, "rows": 12, "rows_total": 18, "v": 0.1, "r": 0.45, "step": 7, "t": 0.6, "seed": VfxSeed.of(5, "column"),
			"end_u": 0.0, "cols": [Color(0.3, 0.3, 0.3), Color(0.4, 0.4, 0.4), Color(0.5, 0.5, 0.5)], "sh": RaiseData.school(sc),
			"cracks": RaiseFx._crack_paths(5, 3, 18, RaiseFx._ring_cells(0.45, 0.1).size())}
		var a := RaiseFx.column_cubes(q, VfxPalette.get_default()) if sc != "telekinesis" else RaiseFx.slab_cubes(q, VfxPalette.get_default())
		var b := RaiseFx.column_cubes(q, VfxPalette.get_default()) if sc != "telekinesis" else RaiseFx.slab_cubes(q, VfxPalette.get_default())
		eq(var_to_str(a).hash(), var_to_str(b).hash(), "%s cubes repeat" % sc)
		check(a.size() > 0, "%s draws something" % sc)
	var q2 := {"school": "earth", "rows": 7, "rows_total": 13, "v": 0.1, "r": 0.6, "seed": 9, "end_u": 0.0,
		"cols": [Color(0.3, 0.3, 0.3), Color(0.4, 0.4, 0.4), Color(0.5, 0.5, 0.5)]}
	eq(var_to_str(RaiseFx.pit_cubes(q2, VfxPalette.get_default())).hash(), var_to_str(RaiseFx.pit_cubes(q2, VfxPalette.get_default())).hash(), "pit cubes repeat")


func test_names_come_from_the_grammar() -> void:
	eq(Grammar.spell_name("earth", "", "raise", false), "Stone Rising", "earth raise")
	eq(Grammar.spell_name("earth", "", "raise", true), "Stone Pit", "earth reversed raise")


func test_pit_floor_patches_the_floor_shader() -> void:
	var sh := PitFloor.patched(load("res://shaders/voxel.gdshader"), "res://shaders/voxel.gdshader")
	check(sh != null, "the floor shader patches")
	check(sh.code.contains("pit_r") and sh.code.contains("discard"), "with a stepped hole")
	check(PitFloor.plain_shader().code.contains("discard"), "the plain ground too")
