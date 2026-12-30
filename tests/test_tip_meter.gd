extends "res://tests/duel_a_kit.gd"
## Feed actual left-button events. The meter must agree with the charged
## form even if no more mouse messages arrive while the hand is holding.


func _flick(ending := "bolt") -> void:
	var st := stroke("M",ending,0.23,0.0,12,{"speed":1.2})
	_button(MOUSE_BUTTON_LEFT,true)
	var i := 1
	var fr := 0
	while i<st.size():
		fr += 1
		while i<st.size() and st.times[i]<=float(fr)/120.0:
			motion_ev(st.points[i]-st.points[i-1])
			i += 1
		await frames(1)


func test_tip_changes_without_moving_or_spending_and_release_agrees() -> void:
	var c := court(true,true)
	await frames(30)
	var ci := c.caster
	var mana := c.casting.pool.mana
	await _flick()
	await frames(20)
	var meter := ci.cam.overlay
	t.check(meter.tip_fraction>0.0 and meter.tip_fraction<1.0,"Bolt window %.3f"%meter.tip_fraction)
	t.check(ci.drawing and ci.stroke.released_at<0.0,"preview leaves the pen down")
	# Observe the two ends of the same hold without sending another mouse event.
	# Allow two physics ticks for motion sampling and the next overlay update.
	var due := ceili(Tuning.f("casting.beam_hold_s") * Engine.physics_ticks_per_second)
	await frames(due - 20 + 2)
	t.eq(meter.tip_fraction,1.0,"Ray ready")
	t.eq(ci.hold_k,1.0,"the pen ring also shows a Ray")
	t.check(c.casting.pool.mana==mana and c.casting.charge==null,"preview spends nothing")
	await button_ev(MOUSE_BUTTON_LEFT,false)
	t.check(c.casting.charge!=null and c.casting.charge.form=="beam","the charged form is the displayed Ray")
	t.eq(meter.tip_fraction,-1.0,"clear on release")
	done(c)
	await frames(2)


func test_guide_matches_the_pause_between_real_glyphs() -> void:
	var c := court(true,true)
	await frames(30)
	var ci := c.caster
	await _flick("burst")
	await frames(22)
	var meter := ci.cam.overlay
	t.check(meter.pause_fraction>0.0 and meter.pause_fraction<1.0,"the new glyph is not ready yet")
	await frames(40)
	t.eq(meter.pause_fraction,1.0,"the live ring matches the illustrated pause")
	t.eq(meter.tip_fraction,-1.0,"no Ray promised for a simple glyph")
	t.check(ci.drawing and c.casting.part==1,"the game actually started another part")
	ci.cancel()
	await button_ev(MOUSE_BUTTON_LEFT,false)
	t.eq(meter.pause_fraction,-1.0,"cancel clears the check mark")
	done(c)
	await frames(2)


func test_quick_release_and_cancellation_clear_the_meter() -> void:
	var c := court(true,true)
	await frames(30)
	var ci := c.caster
	await _flick()
	await frames(18)
	var meter := ci.cam.overlay
	t.check(meter.tip_fraction>0.0 and meter.tip_fraction<1.0,"Bolt available")
	await button_ev(MOUSE_BUTTON_LEFT,false)
	t.check(c.casting.charge!=null and c.casting.charge.form=="bolt","a quick release prepares the displayed Bolt")
	t.eq(meter.tip_fraction,-1.0,"no stray meter")
	c.casting.drop_charge("dropped")
	await frames(50)
	await _flick()
	await frames(16)
	t.check(meter.tip_fraction>0.0,"a new flick starts fresh")
	ci.cancel()
	await button_ev(MOUSE_BUTTON_LEFT,false)
	t.eq(meter.tip_fraction,-1.0,"cancel hides meter")
	done(c)
	await frames(2)
