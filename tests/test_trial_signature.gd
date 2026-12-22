extends "res://tests/duel_a_kit.gd"
const Looks := preload("res://scripts/duel/school_impact.gd")
const Models := preload("res://scripts/duel/school_missile.gd")


func test_all_advanced_glyphs_use_their_own_shapes_in_both_positions() -> void:
	var seen := 0
	var families := VfxData.arr("vfx.bolt_schools")
	for first: String in Looks.PALETTE:
		for second: String in [""] + Looks.PALETTE.keys():
			var custom := SpellPresenter.trial_signature(first, second, 0.12)
			if first in families and (second.is_empty() or second in families):
				t.check(custom.is_empty(), "keep existing family effects " + first + " " + second)
			else:
				t.check(custom.get("first")==first and custom.get("second")==second and custom.get("model")==Models,
					"no stand-in for " + first + " " + second)
				seen += 1
	t.eq(seen, 756, "21 extra singles and 735 ordered pairs")
	t.check(SpellPresenter.trial_signature("unknown","fire",0.1).is_empty(), "non-player attack keeps its art")


func test_only_the_real_flight_can_advance_a_trial_model() -> void:
	var stage := Node3D.new()
	add_child(stage)
	var director := VfxDirector.attach(stage,true)
	var path := [Vector3(0,1,1.2)]
	var aim := Vector3(0,1,-5)
	var o := SpellPresenter.opts_bare("lightning", path[0], aim, {"draw_only":true,
		"ride":func(): return path[0], "trial_signature":SpellPresenter.trial_signature("lightning","shadow",0.08)})
	var bolt := SpellPresenter.play(director,"bolt",o)
	bolt.advance(1.0/60.0,false,Vector3(0,1,8))
	var shape := bolt._trial_model as Models
	if t.check(is_instance_valid(shape), "advanced art exists on the shot"):
		t.check(bolt.piece==null and shape._piece==null and shape._satellite!=null, "no second simulated projectile")
		t.check(shape._primary==Models._form("lightning") and shape._secondary==Models._form("shadow"), "order is visible")
		path[0] += Vector3(0.26,0.4,-1.1)
		bolt.advance(1.0/60.0,false,Vector3(0,1,8))
		t.check(shape.global_position.is_equal_approx(path[0]) and shape._wake.visible_instance_count>0, "the ribbon follows a bend")
		bolt.strike(aim,Vector3.BACK,"body")
		t.check(bolt._trial_model==null and bolt.struck_at==aim and bolt.beats.has("impact"), "swept contact ends the look")
	stage.queue_free()
	await frames(3)


func test_particle_scale_keeps_xyz_equal_above_unit_size() -> void:
	var curve := Curve.new()
	curve.max_value = 3.0
	curve.add_point(Vector2.ZERO)
	curve.add_point(Vector2(1,2.8))
	var image := Fx.particle_scale_profile(curve)
	if t.check(image.get_size()==Vector2i(256,1), "particle scale profile width"):
		t.eq(image.get_format(), Image.FORMAT_RGBAF, "no three-channel texture fallback")
		for i in [0,64,127,199,255]:
			var s := curve.sample_baked(float(i)/256.0)
			t.check(image.get_pixel(i,0).is_equal_approx(Color(s,s,s,1.0)), "scale stays isotropic")
