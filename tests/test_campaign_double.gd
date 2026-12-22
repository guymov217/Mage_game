extends "res://tests/campaign_hand.gd"
## Frame-stamped mouse and key events through the same path as the camera.
## Polling before a recognised release must not use up a counter opportunity.
const Hand := preload("res://tests/campaign_input_end.gd")


func _counter(d: CreatureDirector, hand: Hand) -> void:
	var a := d.active[0]
	var m := a.memory
	var before := casts
	for n in 90:
		if d.finished or d.clock > 10.0:
			break
		var action := hand.next(current_beat,d,n,d.clock)
		if not d.Boss.Prism.in_window(a):
			await act(d,action)
			continue
		if not t.check(m.snapshot==3 and m.order==3 and m.answer=="water","first genuine Fire, Earth, Ice preview"):
			return
		t.eq(action.get("school",""),"water","first opportunity")
		# A deferred plan has no observable release. Query once more
		# before actually sending the mouse stroke.
		var retry := hand.next(current_beat,d,n+1,d.clock)
		if not t.eq(retry.get("school",""),"water","keep the opportunity until a release"):
			return
		await act(d,retry)
		if m.order==m.snapshot:
			continue
		t.eq(casts-before,4,"three Bolts and one response")
		t.check(m.order==4 and m.fresh.size()==1 and m.fresh[0].school=="water","Water leads the next phrase")
		if not t.check(d.Boss.Prism.in_window(a),"the reply is in flight"):
			return
		var guard := hand.next(current_beat,d,n+2,d.clock)
		if not t.check(guard.get("guard",false) and guard.has("move") and not guard.has("school"),"ward after a single real release"):
			return
		await act(d,guard)
		t.eq(casts-before,4,"no duplicate while the counter travels")
		t.eq(m.order,4,"the guard was not an extra stroke")
		return
	t.check(false,"no successful reply in the first preview")


func test_double_retries_until_release_then_guards_and_resets() -> void:
	var hand := Hand.new()
	current_beat = 29
	# The new opponent's first snapshot is also 3.
	for attempt in 2:
		var d := CreatureDirector.open(self,CreatureDirector.index_of("mirror_double"),true,false,
			AcademySession.saved_look())
		d.set_meta("story_beat",current_beat)
		d.caster.draw_then_aim = true
		d.caster.show_placeholder = false
		d.yard.caster.capture_mouse = false
		attach(d)
		for frame in 5:
			await get_tree().physics_frame
		await _counter(d,hand)
		release_controls()
		d.yard.queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
		Physique.forced = ""
