extends "res://tests/pair_duel_kit.gd"
## Pictures for Guy's decision about the four favourites. Nothing of this is installed in the game.
##   -- --probe favourites_sketch choose | tune | battle | strip        SHOT_DIR=<folder>
## choose: the academy's book with four ribbons. tune: the book in the hand at several sizes. battle, strip: the pictures.
const Glance := preload("res://scripts/ordan/book/combat_glance.gd")
const Held := preload("res://tests/fav_book_hand.gd")
const Page := preload("res://tests/fav_book_page.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const FOUR := [["ice", "water", "beam"], ["earth", "fire", "wall"], ["telekinesis", "", "bolt"], ["lightning", "water", "rune"]]
const OTHERS := [["air", "earth", "burst"], ["fire", "", "bolt"], ["water", "lightning", "wall"], ["ice", "", "wall"], ["fire", "air", "nova"],
	["earth", "", "raise"], ["air", "", "burst"], ["water", "ice", "bolt"]]
const SPOTS := {"courtyard": [Vector3(-3.6, 0, 1.9), Vector3(4.7, 0, 2.3)], "bell_market": [Vector3(-4.5, 0, 2.6), Vector3(3.6, 0, -1.2)]}
var m: DuelMatch
var panel: Glance
var book: Held


func _ready() -> void:
	t = self
	_run.call_deferred()


func check(ok: bool, why: String) -> bool:
	print("SKETCH ", "ok " if ok else "BAD ", why)
	return ok


func frames(n: int) -> void:
	await Kit.steps(self, n)


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("choose"):
		await _choose()
	else:
		await _stage()
		if a.has("tune"):
			await _tune()
		if a.has("strip"):
			await _strip()
		if a.has("battle"):
			await _battle()
	get_tree().quit()


func _shot(key: String, settle := 3) -> void:
	get_viewport().disable_3d = false
	for i in settle:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join(key + ".png"))
	print("SHOT ", key, " ", Time.get_ticks_msec())


## The stroke a page keeps, as the battle page teaches it: each sign from its own start, the next one from where the last one ended,
## and the same ending (Held.TAIL); a hand's small wobble over it.
func _trace(subject: String, payload: String, form: String, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for id: String in [subject, payload]:
		if id == "":
			continue
		var sign := GlyphBank.canonical_path(String(Grammar.school(id).symbol))
		var box := Rect2(sign[0], Vector2.ZERO)
		for p in sign:
			box = box.expand(p)
		var at := Vector2.ZERO if out.is_empty() else out[-1]
		var unit := maxf(box.size.x, box.size.y)
		for p in sign:
			out.append(at + (p - sign[0]) / unit)
	var pen := out[-1]
	for i in 12 if Held.TAIL.has(form) else 0:
		out.append(pen + Held.TAIL[form] * (i + 1) / 12.0)
	out = StrokeSynth.new(40 + n)._wobble(out, 0.006)
	var st := Stroke.new()
	for i in out.size():
		st.add(out[i] * 200.0, i / 120.0)
	return Book.trace_of(st)


func _choose() -> void:
	var all := OTHERS + FOUR
	for i in all.size():
		var r: Array = all[i]
		for k in 1 + (i * 5) % 4:
			Book.record({"subject": r[0], "payload": r[1], "form": r[2], "outcome": "known", "trace": _trace(r[0], r[1], r[2], i),
				"surface": "stone", "effect": ""})
	var page := Page.new()
	page.favourites = FOUR.map(func(r: Array) -> String: return Book.key_for(r[0], r[1], r[2]))
	add_child(page)
	await get_tree().process_frame
	for r: Dictionary in page.rows:
		print("ROW ", Book.title(r), "  ", r.key)
	# Three in use, the page of a spell without one: the act itself. Then the same page after the click.
	var last: String = page.favourites.pop_back()
	page._order()
	page._select(page.rows.find_custom(func(r: Dictionary) -> bool: return r.key == last))
	await _shot("choose_put")
	page._toggle()
	await _shot("choose_put_done")
	page._select(1)
	await _shot("choose")
	page._select(4)
	page._toggle()
	await _shot("choose_fifth")


func _deck() -> Array:
	return FOUR.map(func(r: Array) -> Dictionary: return {"name": SpellNames.render(Grammar.name_parts(r[0], r[1], r[2], false)),
		"a": String(Grammar.school(r[0]).symbol), "b": "" if r[1] == "" else String(Grammar.school(r[1]).symbol), "school_a": r[0], "school_b": r[1],
		"form": r[2], "dye": Caster.school_color(r[0]).lerp(Color("3a1a20"), 0.36)})


func _stage() -> void:
	get_viewport().disable_3d = true
	var arena := OS.get_environment("ARENA")
	m = await duel({"headless": false, "arena": arena if arena != "" else "courtyard", "clear_lane": true, "round_s": 180.0, "final_test_at_s": 155.0, "probe": true,
		"max_rounds": 1, "rounds_to_win": 1, "seed": 17, "book": wide(), "foe": "still"})
	var layer := CanvasLayer.new()
	m.court.add_child(layer)
	panel = Glance.new()
	layer.add_child(panel)
	var deck := _deck()
	for c: Dictionary in deck:
		print("CARD ", c.name, " ", c.form)
	panel.bind(m, deck)
	panel.volume.free()
	book = _carried()
	m.court.add_child(book)
	panel.volume = book
	book.bind(m.wizard(0))
	await lane(m, 9.0)
	await frames(40)


func _carried() -> Held:
	return Held.new()


func _open(i: int) -> void:
	book.form_now = panel.cards[i].form
	panel.page = i
	if not panel.showing:
		panel.show_book()
	book.form_now = panel.cards[i].form
	panel._set_ink()
	book.set_cards(panel.cards, i)


func _tune() -> void:
	_open(1)
	await frames(90)
	_place(SPOTS.courtyard[0], SPOTS.courtyard[1])
	await frames(70)
	_face()
	await frames(50)
	var eye := Camera3D.new()
	m.court.add_child(eye)
	var i := 0
	var his := get_viewport().get_camera_3d()
	for v: Array in [[0.26, -0.02, -0.055], [0.42, -0.02, -0.055]]:
		book.tilt = v[0]
		book.lift_m = v[1]
		book.behind = v[2]
		his.current = true
		_open(i)
		await frames(3)
		await _shot("tune_%d_game" % i)
		await _outside(eye, "tune_%d" % i)
		i += 1


func _outside(eye: Camera3D, tag: String) -> void:
	eye.current = true
	var w := m.wizard(0)
	var fwd := Vector3(sin(w.face_yaw), 0, cos(w.face_yaw))
	var left := -fwd.cross(Vector3.UP)
	var mid := book.global_position
	for v in [["left", left * 1.9 + Vector3.UP * 0.1], ["front", fwd * 1.9 + left * 0.5 - Vector3.UP * 0.25], ["near", -fwd * 1.1 + left * 0.35 + Vector3.UP * 0.1]]:
		eye.look_at_from_position(mid + v[1], mid - Vector3.UP * 0.2)
		await _shot(tag + "_" + v[0], 2)


func _place(a: Vector3, b: Vector3) -> void:
	m.wizard(0).f.teleport(a, true)
	m.wizard(1).f.teleport(b, true)


func _face() -> void:
	aim_at(m, m.wizard(1).f.torso.global_position)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)


func _spot() -> void:
	get_viewport().disable_3d = true
	var at: Array = SPOTS.get(m.opts.arena, SPOTS.bell_market)
	_place(at[0], at[1])
	await frames(70)
	_face()
	await frames(40)


## A live moment of a duel: the page is open and the rival stands with a charged spell on his wand.
func _battle() -> void:
	panel.cancel()
	m.casters[0].drop_charge("dropped")
	await _spot()
	_open(1)
	await frames(90)
	var ci: CasterInput = m.inputs[1]
	m.casters[1].symbols = ["M"]
	m.casters[1].pool.mana = Tuning.f("mana.max")
	_face()
	await _pen(ci, pair_stroke(m, ["M"], "bolt", 0.23, 0, 1))
	check(ci.charged(), "the rival holds a charged spell")
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	await frames(20)
	check(panel.showing and book.visible, "the book is open in his hand")
	await _shot("battle_a", 4)
	get_viewport().disable_3d = true
	await frames(260)
	_open(0)
	await frames(60)
	await _shot("battle_b", 4)
	_open(2)
	await _shot("battle_c", 4)
	# How the hand carries it, from outside and close by.
	var eye := Camera3D.new()
	m.court.add_child(eye)
	await _outside(eye, "hold")


func _pen(ci: CasterInput, st: Stroke, look_from := INF, tag := "") -> void:
	ci.press(ci.wand_hand())
	var i := 1
	var fr := 0
	var n := 0
	while i < st.size() or float(fr) / HZ < st.released_at:
		fr += 1
		while i < st.size() and st.times[i] <= float(fr) / HZ:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		if i >= st.size() * look_from and fr % 5 == 0:
			await _shot("%s_%02d" % [tag, n], 1)
			n += 1
		else:
			await frames(1)
	ci.unpress(ci.wand_hand())
	await frames(1)


## F, the book comes up; the wheel turns a leaf; the wand draws while the page stays open.
func _strip() -> void:
	await _spot()
	await _shot("s0_before", 4)
	_open(0)
	for i in 7:
		await _shot("s1_%02d" % i, 1)
	get_viewport().disable_3d = true
	await frames(60)
	await _shot("s2_open", 4)
	book.form_now = panel.cards[1].form
	panel.step_page(1)
	book.set_cards(panel.cards, 1)
	for i in 7:
		await _shot("s3_%02d" % i, 1)
	get_viewport().disable_3d = true
	await frames(60)
	_face()
	var ci := m.court.caster
	await _pen(ci, pair_stroke(m, ["square", "M"], "wall", 0.25), 0.7, "s4")
	check(ci.charged() and panel.pinned and book.visible, "drawn from the open page: the spell is on the wand, the book still open")
