extends Node3D
## Build steps 3-4's probe (main.gd --probe ordan_cast): casting in the courtyard through the first wizard's magister
## camera. A synthetic mouse drives the REAL input path (Input.parse_input_event of the right button and relative mouse
## motion into CasterInput); the pen follows strokes a player's hand draws (StrokeSynth, seeded); the Caster reads them live
## (the trace turns the school's colour), and at each release the Recognizer and the Grammar make the spell: the
## placeholder flash at the wand's tip and the name above the caster. Deterministic: seeded, on the physics clock.
##   SHOT_DIR=dir   stage3_cast_fire.png: mid-stroke, the M read, the trace already orange in front of the wand
##   MOVIE=1        the player's view for --write-movie: aim, a fire Lance, a water Wall, a chain (wave, M: Steam Lance); quits at 11 s
##   NAMES=1        (with SHOT_DIR) eight casts, each caught just after its release, then stage3_cast_names.png: the eight in
##                  a grid with their names, and one name in all 16 languages
## Prints LOG lines (each cast: its name, school, form, size, live reads).

var court: Courtyard
var cam: MagisterCam
var ci: CasterInput
var cs: Caster
var a: Wizard
var b: Wizard
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var movie := OS.get_environment("MOVIE") == "1"
var names_mode := OS.get_environment("NAMES") == "1"
var done := {}
var busy := false
var casts: Array = []      # {lock_t, stroke, label}
var cur := -1              # the cast being drawn
var sent := 0              # its samples sent so far
var press_t := 0.0
var crops: Array = []      # {img: Image, name, what}

const AIM_FROM := 0.5
const AIM_TO := 1.4
const AIM_OFF := Vector2(-150.0, -60.0)
const H := 900.0


func _ready() -> void:
	seed(7)
	process_mode = Node.PROCESS_MODE_ALWAYS
	court = Courtyard.new()
	court.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	court.spawn_duelists()
	court.play()
	cam = court.magister
	ci = court.caster
	cs = court.casting
	ci.frame_clock = true
	ci.capture_mouse = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	a = court.wizards[0]
	b = court.wizards[1]
	cs.cast.connect(_on_cast)
	cs.live_read.connect(func(p: int, r: Dictionary) -> void: print("LOG t=%.2f live part %d %s %.2f" % [t, p, r.get("symbol", ""), float(r.get("confidence", 0.0))]))
	_plan()


## A player's stroke: `symbols` (a comma chain when more than one) ending in `ending`, drawn at `speed` screen heights a
## second, `size` of the height (a 900-high screen, the render's).
func _stroke(seed_v: int, symbols: Array, ending: String, size: float, speed: float, extra := {}) -> Stroke:
	var syn := StrokeSynth.new(seed_v)
	var spec := {"symbols": symbols, "ending": ending, "noise": 0.35, "size": size, "speed": speed, "events": true, "hz": 120,
		"screen": Vector2(1600, 900), "comma_s": 0.55}
	spec.merge(extra, true)
	return syn.draw(spec)


func _plan() -> void:
	if names_mode:
		var list := [
			[11, ["M"], "bolt", 0.3, "M, flick"], [12, ["wave"], "wall", 0.26, "wave, a wide line"],
			[13, ["square"], "rune", 0.26, "square, a stab down"], [14, ["spiral"], "beam", 0.26, "spiral, flick and hold"],
			[15, ["triangle"], "burst", 0.24, "triangle, no ending"], [16, ["C"], "bolt", 0.42, "a large C, flick"],
			[17, ["wave", "M"], "bolt", 0.24, "wave, comma, M, flick"], [18, ["wave", "triangle"], "wall", 0.24, "wave, comma, triangle, line"],
		]
		var lt := 2.0
		for c: Array in list:
			var st := _stroke(int(c[0]), c[1], String(c[2]), float(c[3]), 1.25)
			casts.append({"lock_t": lt, "stroke": st, "what": String(c[4])})
			lt += st.released_at + 1.6
		return
	# the movie and the fire still: a fire Lance, a water Wall, a chain (wave, comma, M: water then fire = Steam)
	var fire := _stroke(21, ["M"], "bolt", 0.3, 0.85, {"charge_s": 0.5})
	var water := _stroke(22, ["wave"], "wall", 0.28, 1.0)
	var chain := _stroke(23, ["wave", "M"], "bolt", 0.24, 1.05)
	casts.append({"lock_t": 2.0, "stroke": fire, "what": "M, flick"})
	casts.append({"lock_t": 2.0 + fire.released_at + 1.8, "stroke": water, "what": "wave, line"})
	casts.append({"lock_t": 2.0 + fire.released_at + 1.8 + water.released_at + 1.8, "stroke": chain, "what": "wave, comma, M"})


func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0


func _motion(rel_vp: Vector2) -> void:
	if rel_vp.length_squared() < 1e-8:
		return
	var ev := InputEventMouseMotion.new()
	ev.relative = rel_vp * _win_k()
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)


func _button(down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = down
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)


func _physics_process(dt: float) -> void:
	if busy:
		return
	t += dt


func _process(_dt: float) -> void:
	if busy:
		return
	_drive()
	if shot_dir != "" and not movie and not names_mode:
		_fire_still()
	var end_t := 11.0
	if names_mode:
		var last: Dictionary = casts[casts.size() - 1]
		end_t = float(last["lock_t"]) + (last["stroke"] as Stroke).released_at + 1.0
	elif shot_dir != "" and not movie:
		end_t = 4.6
	if t >= end_t and not done.has("end"):
		done["end"] = true
		if names_mode:
			await _names_sheet()
		print("LOG end t=%.2f casts=%d" % [t, cs.events.size()])
		get_tree().quit(0)


func _drive() -> void:
	# aim: off to the left and up, then sweep onto the foe, then exactly onto his chest
	if t >= AIM_FROM - 0.3 and not done.has("aim_off"):
		done["aim_off"] = true
		_motion(AIM_OFF)
	if t >= AIM_FROM and t <= AIM_TO + 0.05:
		var u := clampf((t - AIM_FROM) / (AIM_TO - AIM_FROM), 0.0, 1.0)
		u = u * u * (3.0 - 2.0 * u)
		var want := -AIM_OFF * u
		var had: Vector2 = done.get("aim_had", Vector2.ZERO)
		_motion(want - had)
		done["aim_had"] = want
	if t >= AIM_TO + 0.1 and not done.has("aim_fix"):
		done["aim_fix"] = true
		var want_d := (b.f.torso.global_position + Vector3(0, 0.12, 0) - cam.global_position).normalized()
		var px := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
		_motion(Vector2(-angle_difference(cam.yaw, atan2(want_d.x, want_d.z)) / px, -(asin(clampf(want_d.y, -1.0, 1.0)) - cam.pitch) / px))
	# the casts: the button down at lock_t, the pen along the stroke's samples by their times, the button up at its release
	if cur < 0 or done.has("rel%d" % cur):
		var nxt := cur + 1
		if nxt < casts.size() and t >= float((casts[nxt] as Dictionary)["lock_t"]):
			cur = nxt
			sent = 1
			press_t = t
			if names_mode:
				_clear_labels(get_tree().root)   # each crop shows its own name only
			_button(true)
			print("LOG t=%.2f lock %d (%s)" % [t, cur, (casts[cur] as Dictionary)["what"]])
		return
	var st: Stroke = (casts[cur] as Dictionary)["stroke"]
	var el := t - press_t
	while sent < st.size() and st.times[sent] <= el:
		_motion(st.points[sent] - st.points[sent - 1])
		sent += 1
	if sent >= st.size() and el >= st.released_at and not done.has("rel%d" % cur):
		done["rel%d" % cur] = true
		_button(false)


func _on_cast(ev: CastEvent) -> void:
	var r := ev.result
	print("LOG t=%.2f CAST '%s' (%s) %s %s size %.2f quality %d, %d glyphs, live reads %d (mean %d us), recognize %d us" % [t, ev.spec.name, ev.name_local, ev.spec.subject, ev.spec.form, r.size_ratio, ev.spec.quality, r.glyphs.size(), cs.live_reads, cs.live_us_total / maxi(1, cs.live_reads), ev.recognize_us])
	if names_mode:
		done["catch%d" % cs.events.size()] = t
		_catch_later(cs.events.size() - 1, ev)


## Mid-stroke on the fire cast: the M already read, the trace orange, the flick being drawn.
func _fire_still() -> void:
	if done.has("fire") or cur != 0 or not ci.drawing or cs.part_schools.is_empty() or cs.part_schools[0] != "fire":
		return
	if not done.has("fire_seen"):
		done["fire_seen"] = t   # (coloured this frame: the next one shows it)
		return
	done["fire"] = true
	print("LOG fire still at %.2f s into the stroke (released at %.2f), part 0 colour %s" % [t - press_t, ((casts[0] as Dictionary)["stroke"] as Stroke).released_at, ci.trace.part_color(0)])
	await _snap("stage3_cast_fire")


func _snap(nm: String) -> void:
	busy = true
	get_tree().paused = true
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	img.save_png(shot_dir.path_join(nm + ".png"))
	print("SHOT %s t=%.2f" % [nm, t])
	get_tree().paused = false
	busy = false


## Names mode: the frame a moment after the release (the flash at its brightest, the name fresh, the trace still lit), cropped
## round the caster and his glyph.
func _catch_later(idx: int, ev: CastEvent) -> void:
	var at := t + 0.12
	while t < at:
		await get_tree().process_frame
	busy = true
	get_tree().paused = true
	for i in 2:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var vs := img.get_size()
	var crop := img.get_region(Rect2i(int(vs.x * 0.28), int(vs.y * 0.12), int(vs.x * 0.44), int(vs.y * 0.86)))
	crops.append({"img": crop, "name": ev.spec.name, "what": (casts[idx] as Dictionary)["what"], "school": ev.spec.subject,
		"form": ev.spec.form, "color": ev.spec.color})
	print("CATCH %d %s" % [idx, ev.spec.name])
	get_tree().paused = false
	busy = false


## The sheet: the eight casts with their names, then one name in all 16 languages.
func _names_sheet() -> void:
	busy = true
	get_tree().paused = true
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.045, 0.085)
	bg.size = Vector2(1600, 900)
	layer.add_child(bg)
	var en := OrdanFonts.name_font("en")
	var title := _label("Spell names: each cast's name as the grammar composes it (stroke drawn through the real input)", en, 20, Color(0.85, 0.82, 0.74))
	title.position = Vector2(24, 10)
	layer.add_child(title)
	var cw := 190.0
	var ch := 370.0
	for i in crops.size():
		var cr: Dictionary = crops[i]
		var tex := ImageTexture.create_from_image(cr["img"])
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.clip_contents = true
		tr.size = Vector2(cw - 8, ch - 70)
		tr.position = Vector2(16 + i * (cw + 8), 44)
		layer.add_child(tr)
		var nl := _label(String(cr["name"]), en, 19, Color(cr["color"]).lerp(Color(1, 0.97, 0.9), 0.45))
		nl.position = Vector2(16 + i * (cw + 8), 44 + ch - 66)
		nl.size = Vector2(cw - 8, 24)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		layer.add_child(nl)
		var wl := _label(String(cr["what"]), en, 14, Color(0.7, 0.68, 0.62))
		wl.position = Vector2(16 + i * (cw + 8), 44 + ch - 40)
		wl.size = Vector2(cw - 8, 20)
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		layer.add_child(wl)
	# one name in the 16 languages (built from its translated parts, each language's own order and agreement)
	var sample: CastEvent = null
	for ev: CastEvent in cs.events:
		if ev.spec.name.begins_with("Great "):
			sample = ev
	var parts: Dictionary = Grammar.extras(sample.spec).get("name_parts", {}) if sample != null else Grammar.name_parts("fire", "", "bolt", false, "", 2)
	var hdr := _label("\"%s\" in the 16 languages, and \"%s\":" % [Grammar.name_from_parts(parts), "Steam Lance"], en, 18, Color(0.85, 0.82, 0.74))
	hdr.position = Vector2(24, 470)
	layer.add_child(hdr)
	var steam := Grammar.name_parts("water", "fire", "bolt", false, "", 1)
	var langs := ["en", "zh_CN", "ru", "es", "es_419", "pt_BR", "de", "ja", "fr", "pl", "ko", "zh_TW", "tr", "it", "uk", "th"]
	for i in langs.size():
		var code: String = langs[i]
		var col := i % 4
		var row := i / 4
		var x := 24.0 + col * 392.0
		var y := 506.0 + row * 96.0
		var cl := _label(code, en, 15, Color(0.6, 0.6, 0.66))
		cl.position = Vector2(x, y + 4)
		layer.add_child(cl)
		var f := OrdanFonts.name_font(code)
		var big := SpellNames.render(parts, code)
		var fs := 24
		while fs > 14 and f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 392.0 - 62.0 - 14.0:
			fs -= 1   # long names (ru, uk) shrink to fit their column
		var nl := _label(big, f, fs, Color(1.0, 0.8, 0.55))
		nl.position = Vector2(x + 62, y)
		layer.add_child(nl)
		var sl := _label(SpellNames.render(steam, code), f, 18, Color(0.72, 0.8, 0.95))
		sl.position = Vector2(x + 62, y + 34)
		layer.add_child(sl)
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	img.save_png(shot_dir.path_join("stage3_cast_names.png"))
	print("SHOT stage3_cast_names")


func _clear_labels(n: Node) -> void:
	for c in n.get_children():
		if c is SpellLabel:
			c.queue_free()
		else:
			_clear_labels(c)


func _label(text: String, f: Font, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 3)
	return l
