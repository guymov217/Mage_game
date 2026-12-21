extends Node
const Coach := preload("res://scripts/creatures/trial_view.gd")
var t


class RingPen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var origin := box.get_center()
		var unit := maxf(box.size.x,box.size.y)/42.0
		var points := Coach.nova_ring((pen-origin)/unit)
		return Transform2D(Vector2.RIGHT*unit,Vector2.DOWN*unit,origin)*points


func test_ink_underfoot_and_one_continuous_circle() -> void:
	var trial := CreatureDirector.open(self,CreatureDirector.index_of("ink_drops"),true)
	var view := Coach.new()
	view.d=trial
	var big := trial.spawn("ink_drops",trial.player()+Vector3.UP*0.24,"great_ink_drop")
	big.torso.global_position=trial.player()+Vector3.UP*0.24
	var plan := view._choose_lesson()
	t.check(plan.get("nova",false) and plan.school=="fire" and not plan.bolt,"offer a wave under the camera")
	for swapped in [true,false]:
		var hand := Loc.t("right" if swapped else "left")
		t.check(hand in Coach.controls(plan,swapped,true,false,false),"use the selected button")
	var cs:=trial.caster
	var pen := RingPen.new(96)
	var stroke := pen.draw({"symbols":[trial.glyph("fire")],"ending":"nova","noise":0.0,
		"size":0.34,"speed":0.82,"events":true})
	var read:=cs.recognizer.recognize(stroke,cs.read_opts())
	var ctx:=CastContext.new()
	ctx.mana=Tuning.f("mana.max")
	ctx.focus=Tuning.f("focus.max")
	var spec:=Grammar.compose(read,ctx)
	t.eq([spec.subject,spec.form],["fire","nova"],"the illustrated ring actually reads as a fire nova")
	t.check(spec.radius_m+float(big.cfg.radius)>=2.18,"wave reaches underfoot guidance threshold")
	view.free()
	trial.yard.queue_free()
	await get_tree().process_frame


func test_mouse_ward_keeps_the_same_capture_rule_as_drawing() -> void:
	var trial:=CreatureDirector.open(self,CreatureDirector.index_of("ink_drops"),true)
	await get_tree().physics_frame
	var ci:=trial.yard.caster
	var before:=ci.swap_buttons
	for swapped in [true,false]:
		ci.swap_buttons=swapped
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT if swapped else MOUSE_BUTTON_RIGHT
		ev.pressed=true
		trial._input(ev)
		t.check(trial.warded(),"shield on the non-drawing button")
		ev.pressed=false
		trial._input(ev)
		t.check(not trial.warded(),"release lowers shield")
	ci.swap_buttons=before
	trial.yard.queue_free()
	await get_tree().process_frame


func test_ink_range_and_merge() -> void:
	var close := Coach.lesson("ink_drop", true, false)
	var far := Coach.lesson("ink_drop", false, false)
	var big := Coach.lesson("great_ink_drop", true, false)
	t.check(close.school == "fire" and not close.bolt, "dry close drops with a cone")
	t.check(far.school == "fire" and far.bolt, "distant drops need a projectile")
	t.check(big.school == "earth" and big.bolt, "earth projectile splits merged ink")
	t.check(Coach.lesson("ink_drop", true, true).goal != close.goal, "mixed trial teaches priority")
	var trial := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true, true)
	var view := Coach.new()
	view.d = trial
	t.check(view._choose_lesson().goal == Coach.lesson("ink_drop", false, true).goal, "live mixed room prioritizes ink")
	for a: Creature in trial.active:
		if a.cid == "ink_drops":
			a.memory.state = "dried"
	t.check(view._choose_lesson().goal == Coach.lesson("foldling_crane", false, false).goal, "drying exposes the cranes")
	view.free()
	trial.yard.queue_free()
	await get_tree().process_frame


func test_folds_respond_to_visible_shape() -> void:
	t.check(Coach.lesson("foldling_crane", true, false).bolt, "lead the wing")
	t.check(not Coach.lesson("foldling_frog", true, false).bolt, "instant cone at a frog")
	t.eq(Coach.lesson("foldling_box", false, false).school, "air", "unfold the box")
	t.eq(Coach.lesson("foldling_sheet", true, false).school, "fire", "burn the open page")
	t.check(Coach.lesson("foldling_sheet", true, false, true).is_empty(), "wet paper does not ignite")
	t.check(Coach.lesson("root_lurker", false, false).is_empty(), "other lessons stay authored")


func test_controls_follow_ward_and_charged_spell() -> void:
	var plan := Coach.lesson("ink_drop", false, false)
	t.check(Coach.controls(plan, false, false, false, false) != Coach.controls(plan, false, true, false, false), "instant and two-stage controls differ")
	for swapped in [false,true]:
		var hand := Loc.t("right") if swapped else Loc.t("left")
		t.eq(Coach.controls(plan, swapped, true, true, false), Loc.t("Aim now. Click the %s mouse button to fire.") % hand, "click the casting hand")
		t.eq(Coach.controls(plan, swapped, true, true, true), Loc.t("Lower your Ward to cast."), "guard blocks firing")
	t.eq(Coach.controls({}, false, true, false, false), "", "no extra text on ordinary trial")
