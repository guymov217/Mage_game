extends SceneTree
## Counts what a 12 m medium Ray of each MVP school draws (bible 6.11 budget), without a scene: its elements along the
## beam, its seated glow, and the contact flower's hero cubes. Run: $G --headless --path . --script res://tools/beam_count.gd


func _init() -> void:
	var d := VfxDirector.new()
	d.manual = true
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		var fx := BeamFx.new()
		fx.setup(d, 7, {"school": sc, "size": 1, "from": Vector3(0, 1.4, 6), "to": Vector3(0, 1.3, -6), "surface": "stone"})
		var el := []
		fx._elements(el, 12.0, 0.0, 0, Vector3.UP, 1.0)
		var nub := []
		fx._nub(nub, 0.0)
		var cd: Dictionary = BeamFx.school_data(sc).contact
		var kf := float(BeamFx.dat("vfx.beam.flower_k")) * fx.hero_k
		var hero := 0
		for a in [1.0, 4.0, 8.0, 12.0, 20.0]:
			hero = maxi(hero, BeamFx.coarsen(HeroFx.impact(sc, a, kf, 3, Vector3(0, 0, -1), d.palette, "stone"), float(BeamFx.dat("vfx.beam.flower_cell_m"))).size())
		print("COUNT %s elements=%d nub=%d hero_phase=%d phases=%d R=%.3f" % [sc, el.size(), nub.size(), hero, int(cd.phases), fx.R])
		fx.free()
	d.free()
	quit(0)
