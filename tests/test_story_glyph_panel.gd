extends Node
## Isolated notebook, routed through HubInput like the other academy overlays.
const Page := preload("res://scripts/ordan/hub/story_glyph_panel.gd")
const Story := preload("res://scripts/ordan/hub/story_glyphs.gd")
const Scrolls := preload("res://scripts/ordan/book/ink_scrolls.gd")
var t
var ui: HubUI
var scene: Node
var overlay: Page
var _route: HubInput
var _previous: Dictionary
var _awards: Array
var _closed: Array


func _open(swapped := false) -> bool:
	if not t.check(Save._scratch,"private save only"):
		return false
	_previous = {}
	for key: String in ["settings", Story.KEY]:
		_previous[key] = Save.get_value(key,null)
	Save.set_value("settings",{"swap_buttons":swapped, "camera_motion":"reduced" if swapped else "full"})
	Save.set_value(Story.KEY,{})
	_route = HubInput.new()
	_route.session = self
	add_child(_route)
	return true


func _close() -> void:
	if is_instance_valid(overlay):
		overlay.free()
	overlay = null
	_route.free()
	for key: String in _previous:
		if _previous[key] == null:
			Save.erase(key)
		else:
			Save.set_value(key, _previous[key])


func _show(index: int, id: String) -> void:
	if is_instance_valid(overlay):
		overlay.free()
	overlay = Page.new()
	add_child(overlay)
	_awards = []
	_closed = []
	overlay.learned.connect(func(value: String): _awards.append(value))
	overlay.finished.connect(func(action: String, target: int): _closed.append([action,target]))
	overlay.setup(index,id)


func _button(hand: MouseButton, down: bool, p: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = hand
	ev.pressed = down
	ev.position = p
	get_viewport().push_input(ev,true)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	get_viewport().push_input(ev,true)


func _ink(path: PackedVector2Array, hand := MOUSE_BUTTON_LEFT) -> void:
	_button(hand,true,path[0])
	for k in range(1,path.size()):
		var ev := InputEventMouseMotion.new()
		ev.position = path[k]
		ev.relative = path[k]-path[k-1]
		get_viewport().push_input(ev,true)
	_button(hand,false,path[-1])


func _points(id: String, span: float) -> PackedVector2Array:
	var path := GlyphBank.canonical_path(Grammar.school(id).symbol)
	# Top left, outside the illustrated page. Keep the same screen handedness.
	for k in path.size():
		path[k] = Vector2(29,17) + span * (path[k] + Vector2(sin(k*0.73),cos(k*0.41))*0.009)
	return path


func test_all_story_drawings_read_noisy_input_at_different_scales() -> void:
	if not _open():
		return
	var count := 0
	for ch in Story.CHAPTERS.size():
		for id: String in Story.CHAPTERS[ch]:
			_show(ch,id)
			var expected := Scrolls._unit(GlyphBank.canonical_path(Grammar.school(id).symbol))
			var direct := Scrolls._unit(overlay.stencil)
			t.check(direct.size()==expected.size() and direct[0].distance_to(expected[0])<0.04 and direct[13].distance_to(expected[13])<0.04, "same orientation "+id)
			_ink(_points(id,119.0 if count%2==0 else 334.0))
			t.check(overlay.passed and not overlay.retry and _awards==[id] and Story.known().has(id),"first freehand copy "+id)
			count += 1
	t.eq(count,28,"all schools")
	_close()


func test_other_school_wrong_direction_and_taps_never_earn_credit() -> void:
	if not _open():
		return
	_show(2,"lightning")
	var before := Story.known()
	_ink(PackedVector2Array([Vector2(111,130)]))
	t.check(overlay.retry and not overlay.passed,"a tap is not a glyph")
	_ink(_points("water",174.0))
	t.check(overlay.retry and not overlay.passed,"a different shape")
	var path := _points("lightning",196.0)
	path.reverse()
	_ink(path)
	t.check(overlay.retry and _awards.is_empty() and before==Story.known(),"reverse order remains practice")
	path.reverse()
	_ink(path)
	t.check(overlay.passed and not overlay.retry and _awards==["lightning"],"retry on the same page")
	_ink(path)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	t.check(_awards==["lightning"] and _closed==[["",-1]],"one accepted stroke, one return")
	_close()


func test_swap_reduced_motion_and_early_close_do_not_trap_the_player() -> void:
	if not _open(true):
		return
	_show(0,"fire")
	var before := Story.known()
	t.check(not overlay.is_processing() and overlay.pen==MOUSE_BUTTON_RIGHT,"stationary example and chosen pen")
	_ink(_points("fire",145.0))
	t.check(not overlay.drawing and not overlay.retry and not overlay.passed,"unused button ignored")
	_button(MOUSE_BUTTON_RIGHT,true,Vector2(67,99))
	t.check(overlay.drawing,"start outside the page")
	_key(KEY_ESCAPE)
	_button(MOUSE_BUTTON_RIGHT,false,Vector2(170,120))
	t.check(_awards.is_empty() and _closed==[["",-1]] and before==Story.known(),"optional even during a stroke")
	_show(0,"fire")
	_ink(_points("fire",212.0),MOUSE_BUTTON_RIGHT)
	t.check(overlay.passed and _awards==["fire"],"drawing works without motion")
	_close()


func test_the_horseshoe_and_the_omega_compete_for_the_same_stroke() -> void:
	if not _open():
		return
	for id: String in ["levitation","metal"]:
		var other := "levitation" if id=="metal" else "metal"
		_show(3,id)
		var before := Story.known()
		_ink(_points(other,231.0))
		t.check(overlay.retry and _awards.is_empty() and before==Story.known(),"reject the close lookalike "+other)
		_ink(_points(id,231.0))
		t.check(overlay.passed and _awards==[id],"right shape after the mix-up "+id)
	_close()


func test_story_pad_back_skips_without_a_mark() -> void:
	if not _open():
		return
	_show(4,"blood")
	var before := Story.known()
	var ev := InputEventJoypadButton.new()
	ev.pressed = true
	ev.button_index = JOY_BUTTON_B
	get_viewport().push_input(ev,true)
	t.check(_closed==[["",-1]] and _awards.is_empty() and Story.known()==before,"no mouse required to continue")
	_close()


func test_the_campaign_alone_can_teach_all_schools_one_at_a_time() -> void:
	if not _open():
		return
	var before := Save.data
	Save.data = Save.DEFAULTS.duplicate(true)
	var course = load("res://scripts/ordan/hub/academy_course.gd")
	var itinerary := []
	for i in Story.CHAPTERS.size():
		for page in range(1,course.pages(i)+1):
			# A sequence of victory bookmarks, without any hub lessons or free casts.
			Save.set_value(course.BOOK[i],page)
			var id := Story.next_school(i)
			if id.is_empty():
				continue
			t.check(not itinerary.has(id),"no repeat at a result")
			_show(i,id)
			_ink(_points(id,190.0))
			t.check(overlay.passed and Story.known().has(id),"learn "+id)
			t.eq(course.bookmark(i),page,"learning leaves the story intact")
			itinerary.append(id)
	t.eq(itinerary.size(),28,"all 28 even if the player went straight into chapter one")
	t.eq(Story.next_school(7),"","no more prompts")
	Save._flush()
	Save.data = before
	Save.save()
	_close()


func _prepare_view() -> void:
	overlay.set_anchors_preset(Control.PRESET_TOP_LEFT)
	overlay.size = Vector2(1120,714)
	overlay._last_size = overlay.size
	overlay.scale_ui = 0.8
	overlay.corner = Vector2(0,41)


func _screen_point(point: Vector2) -> Vector2:
	return overlay.get_global_transform_with_canvas()*(overlay.corner+point*overlay.scale_ui)


func test_follow_the_next_segment_without_skipping_crossings_or_changing_the_pen() -> void:
	if not _open():
		return
	for chapter in Story.CHAPTERS.size():
		for id: String in Story.CHAPTERS[chapter]:
			_show(chapter,id)
			_prepare_view()
			var pts := overlay.stencil
			var p := _screen_point(pts[0])
			_button(MOUSE_BUTTON_LEFT,true,p)
			t.eq(overlay._guide_index,0,id+" start")
			var expected := PackedVector2Array([p])
			for k in range(1,pts.size()):
				var ev := InputEventMouseMotion.new()
				ev.position = _screen_point(pts[k])
				ev.relative = ev.position-p
				p = ev.position
				if expected[-1].distance_to(p)>=1.0:
					expected.append(p)
				get_viewport().push_input(ev,true)
				t.check(abs(overlay._guide_index-k)<=1,"same segment "+id+" "+str(k))
			t.check(not overlay.passed and _awards.is_empty() and overlay.stroke==expected, "no snapping or early award "+id)
			_button(MOUSE_BUTTON_LEFT,false,p)
			t.check(overlay.passed and overlay._guide_index==-1 and _awards==[id],"one release "+id)
	_close()


func test_tracing_help_is_optional_and_cannot_complete_the_shape() -> void:
	if not _open(true):
		return
	_show(6,"psychic")
	_prepare_view()
	var first := _screen_point(overlay.stencil[0])
	_button(MOUSE_BUTTON_RIGHT,true,first)
	t.eq(overlay._guide_index,0,"swapped button can follow the example")
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(9,9)
	get_viewport().push_input(motion,true)
	t.eq(overlay._guide_index,-1,"leaving the example hides the arrow")
	_button(MOUSE_BUTTON_RIGHT,false,first)
	t.check(overlay.retry and not overlay.passed and _awards.is_empty(),"no credit for a stray line")
	_ink(_points("psychic",150.0),MOUSE_BUTTON_RIGHT)
	t.check(overlay.passed and _awards==["psychic"],"freehand and reduced motion still work")
	_close()


func test_earlier_strokes_still_earn_the_same_school() -> void:
	if not _open():
		return
	for symbol: String in GlyphShapes.SINGLE_PASS:
		var id := GlyphBank.school_of(symbol)
		var old := GlyphBank.legacy_path(symbol)
		t.check(old.size()==64 and old!=GlyphBank.canonical_path(symbol),id+" has a former stroke")
		for chapter in Story.CHAPTERS.size():
			if id in Story.CHAPTERS[chapter]:
				_show(chapter,id)
		for i in old.size():
			old[i] = Vector2(42,22) + old[i]*280.0
		_ink(old)
		t.check(overlay.passed and _awards==[id],"legacy recognition "+id)
		if Scrolls.CLUES.has(id):
			t.check(Scrolls.matches(id,old) and Scrolls.matches(id,Scrolls.pattern(id)),id+" also works in the tower")
	_close()
