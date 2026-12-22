extends Node
## Geometry and anchor checks. The paid controller comparisons live in
## test_root_or_quiet. No need for a GPU or a synthetic combat contact.
const Cue := preload("res://scripts/duel/root_quiet_art.gd")
const AT := Vector3(6.0,0.0,-1.5)
var t


func _sample(fx: Cue, phase: float) -> Dictionary:
	fx.render(phase)
	t.eq(fx.mesh.get_surface_count(),1,"single live surface")
	var data := fx.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	t.check(verts.size()==colors.size() and verts.size()==fx.stroke_count*3 \
		and fx.stroke_count>=90 and fx.stroke_count<=320, "bounded coloured triangles")
	var high := -INF
	var low := INF
	var front := -INF
	var back := INF
	var width := 0.0
	var red := 0
	var gold := 0
	var green := 0
	var valid := true
	for i in verts.size():
		var p := verts[i]
		var c := colors[i]
		valid = valid and p.is_finite() and is_finite(c.r+c.g+c.b+c.a)
		high = maxf(high,p.y)
		low = minf(low,p.y)
		front = maxf(front,p.x)
		back = minf(back,p.x)
		width = maxf(width,p.slide(Vector3.UP).length())
		if c.r>0.67 and c.g<0.38 and c.b<0.52:
			red += 1
		if c.r>0.89 and c.g>0.42 and c.b<0.4:
			gold += 1
		if c.g>0.39 and c.g>1.2*c.r and c.g>1.15*c.b:
			green += 1
	t.check(valid and fx.get_child_count()==0,"finite artwork without child nodes")
	return {"high":high,"low":low,"front":front,"back":back,"radius":width,
		"verts":verts,"red":red,"gold":gold,"green":green}


func test_boot_bloom_opens_at_the_brake_and_fades_in_place() -> void:
	for calm: bool in [false,true]:
		var fx := Cue.new()
		add_child(fx)
		fx.place(AT,Vector3.RIGHT,false,0.6,calm)
		var mesh := fx.mesh
		var opening := _sample(fx,0.0)
		var bloom := _sample(fx,0.42)
		t.eq(opening.verts==bloom.verts,calm,"reduced motion holds the open pose")
		t.check(bloom.high>0.6 and bloom.high<0.95 and bloom.low<0.06 and bloom.radius<0.92,
			"flowers reach from the paving to the shins, below the casting arm")
		t.check(bloom.green>80 and bloom.gold>=12 and bloom.red==0,"stalks with bright flower centres")
		t.eq(bloom.verts,_sample(fx,0.42).verts,"seed independent geometry")
		_sample(fx,0.99)
		t.check(fx.alpha<0.01 and fx.mesh==mesh and fx.global_position.is_equal_approx(AT),
			"same planted accent fades without tracking the victim")
		fx.free()


func test_cork_closes_outside_the_tip_and_tracks_only_the_live_guard() -> void:
	var tip := AT+Vector3.UP*1.24
	for calm: bool in [false,true]:
		var fx := Cue.new()
		add_child(fx)
		fx.place(tip,Vector3.RIGHT,true,1.5,calm)
		var mesh := fx.mesh
		var open := _sample(fx,0.0)
		# The short puff of white air reaches past the stopper. Check its
		# envelope separately, then the seated cork once the puff is gone.
		var puff := _sample(fx,0.35)
		var shut := _sample(fx,0.45)
		t.check(puff.radius < 0.69 and puff.low > -0.22 and puff.high < 0.58,"bounded air puff")
		t.eq(puff.radius>shut.radius+0.08,not calm,"the puff is omitted in reduced motion")
		t.eq(open.verts==shut.verts,calm,"cork motion respects reduced motion")
		t.check(shut.red>12 and shut.high>0.40 and shut.radius<0.56 and shut.low> -0.16,
			"compact red stopper with a raised crossed note")
		t.check(calm or open.radius>shut.radius+0.08,"cork seats into the mouth")
		fx.lean = -1.0
		var left := _sample(fx,0.45)
		t.check(left.back< -0.42 and left.front<0.02,"reverses away from the opposite hand")
		var next := tip+Vector3.RIGHT*0.7
		fx.track(next,0.12)
		t.check(not fx.is_processing() and fx.global_position.is_equal_approx(next) \
			and fx.mesh==mesh and fx.alpha==1.0,"controller supplies position and expiry, no independent clock")
		fx.free()
