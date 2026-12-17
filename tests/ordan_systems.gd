extends Node3D
## Build step 7's probe (main.gd --probe ordan_systems): mana, focus, failure by confidence and cancel in the courtyard,
## through the first wizard's magister camera. A synthetic mouse drives the REAL input path (Input.parse_input_event of
## the right button, the middle button and relative mouse motion into CasterInput); the pen follows strokes a player's
## hand draws (StrokeSynth, seeded: a clean hand, and its sloppy hand for the crooked glyph). Deterministic, on the physics
## clock; the pen's samples go out once a render frame (FRAME_HZ), and the crooked glyph is the first seeded one that this
## recognizer reads, as this probe records it, as a MIXTURE of two bright schools (ice and fire).
## The plan: aim onto the foe; a clean M flicked (Fire Lance); a crooked triangle (read between ice and fire: a MIXTURE, the
## flash and the trace in both colours); a wave cancelled with the middle button half way (the trace turns grey and
## fades; 70% of its price and 10 focus paid); a large charged M (a big price); then the mana refilling.
##   SHOT_DIR=dir   stage3_mixture.png, stage3_cancel_grey.png, stage3_hud.png (each with an enlarged inset and an
##                  English caption)
##   ONLY=name      (with SHOT_DIR) quits once that still is taken
##   MOVIE=1        the player's view for --write-movie, quits at END_T
## Prints LOG lines (each cast: name, quality, confidence, mana before / after; the cancel's price).

var court: Courtyard
var cam: MagisterCam
var ci: CasterInput
var cs: Caster
var a: Wizard
var b: Wizard
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var movie := OS.get_environment("MOVIE") == "1"
var only := OS.get_environment("ONLY")     ## (with SHOT_DIR) one still's name, e.g. stage3_cancel_grey: that still only, then quit
var done := {}
var busy := false
var casts: Array = []      # {lock_t, stroke, what, cancel_at (share of the samples, or -1)}
var cur := -1
var sent := 0
var press_t := 0.0
var ticks := 0
var press_tick := 0
var cancel_t := -1.0
var mix_t := -1.0
var big_t := -1.0
var mix_caption := ""
var cancel_caption := ""

const AIM_FROM := 0.5
const AIM_TO := 1.4
const AIM_OFF := Vector2(-150.0, -60.0)
const END_T := 10.5
const SCREEN := Vector2(1600, 900)
const FRAME_HZ := 30.0     ## the render's --fixed-fps: the pen's samples go out once a frame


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
	cs.cancelled.connect(_on_cancel)
	_plan()


func _synth(seed_v: int, symbol: String, ending: String, size: float, noise: float, extra := {}) -> Stroke:
	var syn := StrokeSynth.new(seed_v)
	var spec := {"symbol": symbol, "ending": ending, "noise": noise, "size": size, "speed": 1.0, "events": true, "hz": 120, "screen": SCREEN}
	spec.merge(extra, true)
	return syn.draw(spec)


## The first seed of the sloppy hand whose M or triangle this recognizer reads as a MIXTURE of fire with ice, the other
## symbol a real second reading (0.3 or more: a glyph truly between the two; deterministic: the same seeds, the same
## readings), so the crooked cast is the one the phase gate names.
func _crooked() -> Stroke:
	var rec := Recognizer.new()
	var fallback: Stroke = null
	for sd in range(5000, 5600):
		for sym: String in ["M", "triangle", "wave", "C"]:
			var st := _synth(sd, sym, "bolt", 0.3, [2.2, 2.8, 3.4][sd % 3])
			var r := rec.recognize(_quantized(st), {"symbols": cs.symbols})
			var g := r.subject()
			if r.quality != RecognitionResult.Quality.MIXTURE or g.runner_up == "" or g.runner_up == "square" or g.symbol == "square":
				continue
			print("LOG crooked %s: seed %d reads %s %.2f, runner-up %s %.2f" % [sym, sd, g.symbol, g.confidence, g.runner_up, g.runner_up_confidence])
			if [g.symbol, g.runner_up] in [["M", "triangle"], ["triangle", "M"]] and g.runner_up_confidence >= 0.3:
				return st
			if fallback == null:
				fallback = st
	if fallback == null:
		push_error("no crooked stroke mixes two bright schools")
		fallback = _synth(5048, "M", "bolt", 0.3, 2.8)
	return fallback


## `st` as this probe's input records it at the render's physics rate: each sample stamped at the tick it is sent in.
func _quantized(st: Stroke) -> Stroke:
	var hz := FRAME_HZ
	var q := Stroke.new()
	q.screen_size = st.screen_size
	q.crosshair = st.crosshair
	q.caster_screen = st.caster_screen
	q.hand = st.hand
	q.dominant_hand = st.dominant_hand
	var last := 0
	for i in st.size():
		var k := 0 if i == 0 else maxi(_tick_of(st.times[i], hz), last)
		last = k
		q.add(st.points[i], float(k) / hz)
	q.released_at = float(maxi(_tick_of(st.released_at, hz), last)) / hz
	return q


## The first tick (since the press) at which _drive sends a sample stamped `at` (the same comparison it makes).
static func _tick_of(at: float, hz: float) -> int:
	var k := maxi(1, int(ceil(at * hz)) - 1)
	while float(k) / hz < at:
		k += 1
	return k


func _plan() -> void:
	if only == "stage3_cancel_grey":
		# the cancel alone, first (a shorter run: the same wave, cancelled at the same point)
		var w := _synth(22, "wave", "wall", 0.46, 0.35)
		casts.append({"lock_t": 1.8, "stroke": w, "what": "a wave, cancelled half way", "cancel_at": 0.6})
		return
	var fire := _synth(21, "M", "bolt", 0.3, 0.35)
	var crooked := _crooked()
	var water := _synth(22, "wave", "wall", 0.46, 0.35)   # large: the cancelled wave reaches past his hat
	var big := _synth(24, "M", "bolt", 0.46, 0.35, {"charge_s": 0.5})
	var lt := 1.8
	casts.append({"lock_t": lt, "stroke": fire, "what": "a clean M, flick", "cancel_at": -1.0})
	lt += fire.released_at + 0.5
	casts.append({"lock_t": lt, "stroke": crooked, "what": "a crooked glyph, flick", "cancel_at": -1.0})
	lt += crooked.released_at + 0.7
	casts.append({"lock_t": lt, "stroke": water, "what": "a wave, cancelled half way", "cancel_at": 0.6})
	lt += water.released_at * 0.6 + 0.6
	casts.append({"lock_t": lt, "stroke": big, "what": "a large M, held, flick", "cancel_at": -1.0})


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


func _button(b_idx: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b_idx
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
	ticks += 1
	_drive()
	if shot_dir != "" and not movie:
		if mix_t > 0.0 and t >= mix_t + 0.1 and not done.has("shot_mix"):
			done["shot_mix"] = true
			await _snap("stage3_mixture", mix_caption, Rect2(620, 440, 360, 240))
		if cancel_t > 0.0 and t >= cancel_t + 0.1 and not done.has("shot_cancel"):
			done["shot_cancel"] = true
			await _snap("stage3_cancel_grey", cancel_caption, Rect2(560, 400, 480, 300))
		if big_t > 0.0 and t >= big_t + 0.35 and not done.has("shot_hud"):
			done["shot_hud"] = true
			await _snap("stage3_hud", "The HUD: mana (blue) and focus (gold), no text. The pale part is what the last cast took.", Rect2(0, 760, 420, 140))
	if only != "" and done.has("shot_" + only.trim_prefix("stage3_").replace("cancel_grey", "cancel").replace("mixture", "mix")) and not busy and not done.has("end"):
		done["end"] = true
		get_tree().quit(0)
	if t >= END_T and not done.has("end"):
		done["end"] = true
		print("LOG end t=%.2f casts=%d mana %.1f focus %.1f" % [t, cs.events.size(), cs.pool.mana, cs.pool.focus])
		get_tree().quit(0)


func _drive() -> void:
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
	if cur < 0 or done.has("rel%d" % cur):
		var nxt := cur + 1
		if nxt < casts.size() and t >= float((casts[nxt] as Dictionary)["lock_t"]):
			cur = nxt
			sent = 1
			press_t = t
			press_tick = ticks
			_button(MOUSE_BUTTON_RIGHT, true)
			print("LOG t=%.2f lock %d (%s) mana %.1f focus %.1f" % [t, cur, (casts[cur] as Dictionary)["what"], cs.pool.mana, cs.pool.focus])
		return
	var c: Dictionary = casts[cur]
	var st: Stroke = c["stroke"]
	var el := float(ticks - press_tick) / FRAME_HZ
	var upto := st.size() if float(c["cancel_at"]) < 0.0 else int(float(st.size() - 1) * float(c["cancel_at"]))
	while sent < upto and st.times[sent] <= el:
		_motion(st.points[sent] - st.points[sent - 1])
		sent += 1
	if float(c["cancel_at"]) >= 0.0:
		if sent >= upto and not done.has("rel%d" % cur):
			done["rel%d" % cur] = true
			_button(MOUSE_BUTTON_MIDDLE, true)
			_button(MOUSE_BUTTON_MIDDLE, false)
			_button(MOUSE_BUTTON_RIGHT, false)
		return
	if sent >= st.size() and el >= st.released_at and not done.has("rel%d" % cur):
		done["rel%d" % cur] = true
		_button(MOUSE_BUTTON_RIGHT, false)


func _on_cast(ev: CastEvent) -> void:
	var g := ev.result.subject()
	print("LOG t=%.2f CAST '%s' %s+%s %s quality %d conf %.2f (runner-up %s %.2f) mana %.1f -> %.1f cost %.2f debt %.2f" % [t, ev.spec.name, ev.spec.subject, ev.spec.payload, ev.spec.form, ev.spec.quality, g.confidence if g != null else 0.0, g.runner_up if g != null else "", g.runner_up_confidence if g != null else 0.0, ev.mana_before, ev.mana_after, ev.spec.mana_cost, ev.blood_debt])
	if ev.spec.quality == RecognitionResult.Quality.MIXTURE and mix_t < 0.0:
		mix_t = t
		mix_caption = "A crooked glyph read as %s at low confidence (%.2f, %s nearest): a MIXTURE, '%s', flash and trace in both colours." % [g.symbol, g.confidence, g.runner_up, ev.name_local]
	if cs.events.size() == 3:
		big_t = t


func _on_cancel(_s: Stroke, info: Dictionary) -> void:
	cancel_t = t
	var est: SpellSpec = info.get("estimate")
	cancel_caption = "A wave cancelled with the middle button: no spell, its trace turns grey and fades. %.1f mana (70%% of %.1f) and %.0f focus paid." % [float(info["mana_lost"]), est.mana_cost if est != null else 0.0, float(info["focus_cost"])]
	print("LOG t=%.2f CANCEL (%s) would have been '%s' cost %.2f: mana lost %.2f, focus %.1f" % [t, info["reason"], est.name if est != null else "-", est.mana_cost if est != null else 0.0, float(info["mana_lost"]), float(info["focus_cost"])])


## The frame now, with `region` of it enlarged in an inset at the top right and an English caption.
func _snap(nm: String, caption: String, region: Rect2) -> void:
	busy = true
	get_tree().paused = true
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var inset := TextureRect.new()
	inset.texture = ImageTexture.create_from_image(img.get_region(Rect2i(region)))
	inset.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	inset.stretch_mode = TextureRect.STRETCH_SCALE
	var k := minf(560.0 / region.size.x, 340.0 / region.size.y)
	inset.size = region.size * k
	inset.position = Vector2(SCREEN.x - inset.size.x - 16, 16)
	var frame := ColorRect.new()
	frame.color = Color(0.79, 0.65, 0.29, 0.8)
	frame.position = inset.position - Vector2(2, 2)
	frame.size = inset.size + Vector2(4, 4)
	layer.add_child(frame)
	layer.add_child(inset)
	var box := ReferenceRect.new()
	box.border_color = Color(0.79, 0.65, 0.29, 0.8)
	box.border_width = 2.0
	box.editor_only = false
	box.position = region.position
	box.size = region.size
	layer.add_child(box)
	var l := Label.new()
	l.text = caption
	l.add_theme_font_override("font", OrdanFonts.name_font("en"))
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.91, 0.89, 0.84))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	l.position = Vector2(18, 14)
	layer.add_child(l)
	for i in 3:
		await RenderingServer.frame_post_draw
	var out := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	out.save_png(shot_dir.path_join(nm + ".png"))
	img.save_png(shot_dir.path_join(nm + "_raw.png"))
	print("SHOT %s t=%.2f" % [nm, t])
	layer.queue_free()
	get_tree().paused = false
	busy = false
