extends Node
## Inspect exactly what the machine submits. These are geometric checks
## for the tell and the hit confirmation, not a substitute for a playtest.
const Art := preload("res://scripts/duel/wind_machine_art.gd")
const U := Vector3.UP
const AT := Vector3(4,0,-7)
const AXIS := Vector3(0.6,0,-0.8)
const R := 3.1
var t


func _sample(fx: Art, glove: bool, phase: String, progress: float, reach: float, hit := false) -> Dictionary:
	var origin := AT+U*1.1 if glove else AT
	fx.pose(phase,origin,AXIS if glove else U,progress,reach,hit)
	t.check(fx.global_position.is_equal_approx(origin), "drawing rooted at real position")
	t.eq(fx.mesh.get_surface_count(), 1, "only one triangle surface, no stale poses")
	var data := fx.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var dyes: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var cap := 2600 if glove else 1900
	t.check(pts.size() > 0 and pts.size()%3 == 0 and pts.size() <= cap and pts.size() == dyes.size(),
		"bounded coloured triangle list")
	var front := -INF
	var low := INF
	var high := -INF
	var right := -INF
	var radius := 0.0
	var mint := 0
	var stars := 0
	var tips := 0
	var valid := true
	for i in pts.size():
		var p := pts[i]
		var c := dyes[i]
		valid = valid and p.is_finite() and is_finite(c.a) and is_finite(c.r+c.g+c.b)
		var z := p.dot(AXIS)
		var d := p.slide(AXIS if glove else U).length()
		if not glove or (c.r > 0.6 and c.g < 0.36 and c.b < 0.5):
			front = maxf(front,z)
		right = maxf(right,p.x)
		low = minf(low,p.y)
		high = maxf(high,p.y)
		radius = maxf(radius,d)
		if c.a > 0.27 and c.g > 0.79 and c.b > 0.65 and d > (0.48 if glove else 1.25):
			mint += 1
		if c.a < 0.8 or c.r < 0.88 or c.g < 0.5 or c.b > 0.71:
			continue
		# The stitched badge lies inside 54 cm. The thumb seam outside it
		# is peach (G=0.50), not the lemon or gold impact particles.
		if glove and c.g > 0.68 and d > 0.54 and absf(z-reach) < 0.45:
			stars += 1
		if not glove and d >= R-0.055 and p.y < 0.16:
			var sector := roundi(atan2(-p.z,p.x)*6.0/TAU)
			tips |= 1 << posmod(sector,6)
	t.check(valid, "all submitted positions and colours are finite")
	return {"vertices":pts,"front":front,"low":low,"high":high,"right":right,
		"radius":radius,"mint":mint,"stars":stars,"tips":tips}


func test_glove_tell_contact_only_stars_and_recoil() -> void:
	for reduced: bool in [false,true]:
		var fx := Art.new()
		add_child(fx)
		fx.build(true,reduced)
		var mesh := fx.mesh
		var flight := _sample(fx,true,"flight",0.5,0.0)
		t.check(flight.radius < 0.60 and flight.front < 0.5, "compact airborne glove")
		var armed := _sample(fx,true,"windup",0.85,0.0)
		t.check(armed.low >= -1.101 and armed.low < -1.06 and armed.high > 0.38,
			"standing launcher meets the floor, raised fist silhouette")
		t.check(armed.mint >= 12 and armed.stars == 0, "directional fins before launch, no hit burst")
		for reach: float in [0.0,1.8,3.6]:
			var live := _sample(fx,true,"strike",reach/3.6,reach)
			t.check(absf(live.front-reach-0.417) < 0.04 and live.stars == 0,
				"padding rides the actual bolt from the socket to full reach")
		var miss := _sample(fx,true,"fade",0.1,3.6)
		var hit := _sample(fx,true,"fade",0.1,3.6,true)
		t.check(miss.stars == 0 and hit.stars >= 60 and hit.radius > 0.68,
			"only a confirmed hit shows a bright burst around the contact")
		var back := _sample(fx,true,"fade",0.91,3.6,true)
		t.check(back.front < 0.6 and back.stars == 0, "spring retracts and the burst dies")
		t.check(fx.mesh == mesh and fx.get_child_count() == 0, "same mesh, no spawned nodes")
		fx.free()


func test_fan_warns_at_six_edges_and_respects_new_cover() -> void:
	for reduced: bool in [false,true]:
		var fx := Art.new()
		add_child(fx)
		fx.build(false,reduced)
		var flight := _sample(fx,false,"flight",0.25,0.0)
		t.check(flight.radius < 0.65, "no area before landing")
		var ready := _sample(fx,false,"windup",0.54,R)
		var later := _sample(fx,false,"windup",0.9,R)
		t.check(ready.low >= -0.001 and ready.low < 0.04 and ready.high > 0.85, "raised vanes and planted feet")
		t.check(ready.tips == 63 and ready.radius <= R+0.001 and ready.mint > 50,
			"six bright edge arrows and visible air bands stay inside the reach")
		t.eq(ready.vertices == later.vertices,reduced,"reduced motion holds the open warning still")
		var covers := PackedFloat32Array()
		for i in 24:
			var ray := Vector3.RIGHT.rotated(U,TAU*i/24.0)
			covers.append(1.25 if ray.x > 0.001 else R)
		fx.limits = covers
		var pull := _sample(fx,false,"strike",0.17,R)
		t.check(pull.right < 1.3 and pull.radius <= R+0.001 and pull.tips == 28,
			"new cover clips the three right inlets, opposite edges still read")
		var end := _sample(fx,false,"fade",0.85,R)
		t.check(end.tips == 0 and end.radius < 1.0, "no stale range marker after the pull")
		fx.free()
