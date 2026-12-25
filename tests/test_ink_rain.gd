extends "res://tests/campaign_hand.gd"
## Chapter 5. The first case stages the telegraph, then draws with normal
## mouse input in the real vault. Other cases isolate cover and status timing.
const Whale := preload("res://scripts/creatures/ink_whale_boss.gd")


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_whale"),true,false,
			AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	for frame in 6:
		await get_tree().physics_frame
	d.active[0].memory.plain = true   # (its body and its old order; the parts of the story fight: test_boss_acts.gd)
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.cancel()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func test_real_spiral_carries_the_freckles_and_water_cleans_the_wand() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	var target := d.player()+Vector3.RIGHT*7.0
	await _align(d,target,54)
	Whale._warn(a,"rain")
	var old: Vector3 = m.rain_at
	var paint := []
	Whale.Art._threats(paint,a)
	t.check(not m.hard and paint.size()==126 and Whale.Art.cells(a,Whale.aim(a)).size()<1300,
			"story warning has the same drops, shadows and broken edges as Master")
	await act(d,{"school":"air","form":"burst","aim":target,"size":0.25,"noise":0.0,"speed":1.35,"delay":0.03})
	if not t.eq(d.caster.events.size(),1,"one live spiral"):
		await _close(d)
		return
	var ev: CastEvent = d.caster.events[0]
	if not t.check(ev.spec.subject=="air" and ev.spec.form=="burst" and ev.mana_after<ev.mana_before \
			and is_equal_approx(m.wind_delta.length(),3.0),"paid Air reaches the marked rain"):
		await _close(d)
		return
	var wind: Vector3 = m.wind_delta
	t.check(wind.is_equal_approx(ev.aim_dir.slide(Vector3.UP).normalized()*3.0),"follows release aim")
	for i in Engine.physics_ticks_per_second:
		if a.age<m.rain_until and a.age-m.wind_at>=Whale.WIND_S:
			break
		await get_tree().physics_frame
	t.check(a.age<m.rain_until and m.rain_at.is_equal_approx(old+wind),"fall keeps the new center")
	paint.clear()
	Whale.Art._threats(paint,a)
	if t.eq(paint.size(),126,"single moving footprint"):
		var shadow: Transform3D = paint[0][0]
		var drop: Transform3D = paint[2][0]
		t.check(shadow.origin.slide(Vector3.UP).is_equal_approx(m.rain_at),"shadow marks contact")
		t.check(drop.basis.y.normalized().dot(wind.normalized())< -0.08,"upper drop trails downwind motion")
	t.check(m.hits==0 and m.drain==0.0 and m.pools.size()==3 and not d.finished,"no free solution")
	d.wizard.f.teleport(d.player()+wind)
	Whale._hazards(a,0.0)
	t.check(d.effect_left("ink")>1.9,"new center stains the wand for two seconds in story")
	await act(d,{"school":"water","aim":target,"size":0.25,"noise":0.0,"speed":1.2,"delay":0.06})
	t.check(d.caster.events.size()==2 and d.last_cast.spec.subject=="water" and not d.has_effect("ink"),
			"real Water wash works in story")
	await _close(d)


func _gust(d: CreatureDirector) -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = d.wizard
	ev.spec = SpellSpec.new()
	ev.spec.subject = "air"
	ev.spec.form = "burst"
	ev.spec.radius_m = 1.6
	ev.mana_before = 60.0
	ev.mana_after = 44.0
	ev.tip = d.player()
	ev.aim_dir = Vector3.RIGHT
	d.last_cast = ev
	return ev


func test_only_a_single_in_range_paid_release_moves_each_shower() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	Whale.fan(a,_gust(d))
	t.check(m.wind_delta.is_zero_approx(),"no preloading")
	Whale._warn(a,"rain")
	for reason in ["debt_free","copy","echo","backfire","crumble","bolt","mix","foreign","stale","up","far","away"]:
		var bad := _gust(d)
		match reason:
			"debt_free": bad.mana_before = bad.mana_after
			"copy": bad.spec.copies = 2
			"echo":
				bad.results.append(RecognitionResult.new())
				bad.results.append(RecognitionResult.new())
			"backfire": bad.spec.backfire = true
			"crumble": bad.spec.quality = RecognitionResult.Quality.CRUMBLE
			"bolt": bad.spec.form = "bolt"
			"mix": bad.spec.payload = "fire"
			"foreign": bad.caster = null
			"stale": d.last_cast = null
			"up": bad.aim_dir = Vector3.UP
			"far": bad.tip -= Vector3.RIGHT*4.4
			"away": bad.tip += Vector3.RIGHT*3.2
		Whale.fan(a,bad)
		t.check(m.wind_delta.is_zero_approx(),"reject "+reason)
	var original: Vector3 = m.rain_at
	var good := _gust(d)
	good.tip -= Vector3.RIGHT*3.3
	Whale.fan(a,good)
	var again := _gust(d)
	again.aim_dir = Vector3.BACK
	Whale.fan(a,again)
	a.age += Whale.WIND_S*0.5
	Whale._hazards(a,0.0)
	t.check(m.rain_at.is_equal_approx(original+Vector3.RIGHT*1.5),"smooth shift, no redirection or stacking")
	a.age += Whale.WIND_S
	a.telegraph = 0.0
	Whale.fire(a)
	Whale._hazards(a,0.0)
	t.check(m.rain_at.is_equal_approx(original+Vector3.RIGHT*3.0) and not d.has_effect("ink"),
			"original target remains dry after warning")
	a.age = m.rain_until+0.1
	Whale._warn(a,"rain")
	t.check(m.rain_at.is_equal_approx(original) and m.wind_delta.is_zero_approx(),"fresh warning")
	a.telegraph = 0.0
	Whale.fire(a)
	Whale._hazards(a,0.0)
	Whale.fan(a,_gust(d))
	a.age += Whale.WIND_S
	Whale._hazards(a,0.0)
	t.check(m.rain_at.is_equal_approx(original+Vector3.RIGHT*3.0) and d.has_effect("ink"),
			"a late gust moves this fall, never clears a prior stain")
	await _close(d)


func test_real_cover_blocks_the_cone_and_clips_the_leading_edge() -> void:
	var d := await _open(true)
	var a := d.active[0]
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.2,4.0,4.0)
	block.shape = shape
	wall.collision_layer = VoxelPart.LAYER_WORLD
	wall.add_child(block)
	d.add_child(wall)
	wall.global_position = d.player()+Vector3.RIGHT*3.6
	for i in 4:
		await get_tree().physics_frame
	Whale._warn(a,"rain")
	var behind := _gust(d)
	behind.tip += Vector3.RIGHT*4.0
	behind.aim_dir = Vector3.LEFT
	Whale.fan(a,behind)
	t.check(a.memory.wind_delta.is_zero_approx(),"stone between tip and rain")
	Whale.fan(a,_gust(d))
	t.check(absf(a.memory.wind_delta.x-1.0)<0.07,"leading edge stops at stone in Master")
	await _close(d)


func test_wash_is_limited_to_the_current_shower_stain() -> void:
	var d := await _open()
	var a := d.active[0]
	Whale._warn(a,"rain")
	Whale.wash(a)
	a.telegraph = 0.0
	Whale.fire(a)
	d.guard_button = MOUSE_BUTTON_RIGHT
	Whale._hazards(a,0.0)
	t.check(not d.has_effect("ink"),"Ward still covers the wand")
	d.guard_button = 0
	Whale._hazards(a,0.0)
	t.check(d.has_effect("ink"),"early rinse grants no immunity")
	a.age = a.memory.rain_until+0.1
	d.disrupt("ink",2.0,0.14)
	Whale.wash(a)
	t.check(is_equal_approx(d.caster.ink_penalty,0.14),"separate spout stain survives the old rain timer")
	await _close(d)
