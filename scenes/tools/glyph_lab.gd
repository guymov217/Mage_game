extends Control
## GLYPH LAB: draw a wand stroke with the left mouse button and see what the recognizer reads (docs/DESIGN.md build
## step 3, "כלי הקלטה ומאגר ציורים"). The trail lights up in the school colour once the live reading passes
## casting.color_confidence; on release the side panel shows the whole RecognitionResult and the canvas shows where the
## glyph ends and the ending tail begins, the stops (dots, commas, charge) and the final hold.
##
## Keys: R record mode (each stroke is saved as Stroke.to_dict JSON in user://strokes/<symbol>/), Left/Right or Tab
##       choose the symbol being recorded, O off hand, A accessibility, C clear, Esc quit.
## Command line: -- --demo <symbol[,symbol2[,symbol3]]> <ending> [--seed N] [--shot <png>]
##   draws that stroke with StrokeSynth (as a bot would), recognizes it, and with --shot saves the window and quits.

const NIGHT := Color("#141a2e")
const SKY := Color("#26305a")
const CANDLE := Color("#ffc46b")
const INK := Color("#e8e3d6")
const MUTED := Color("#9a958a")
const DIM_RED := Color("#c0605a")
## UI text: the MVP schools' Hebrew names (docs/style/style_guide.html); other schools show their id
const SCHOOL_HE := {"fire": "אש", "water": "מים", "earth": "אדמה", "air": "אוויר", "ice": "קרח", "telekinesis": "טלקינזיס"}
const LIVE_EVERY := 3            ## frames between live readings while drawing
const SHOT_FRAMES := 12          ## frames to wait before the screenshot
const PANEL_X := 1172.0
const GUIDE_W := 212.0

var rec: Recognizer
var symbols: Array = []
var stroke: Stroke = null
var drawing := false
var t_press := 0
var result: RecognitionResult = null
var parts: Dictionary = {}
var feats: StrokeFeatures = null
var live := {"symbol": "", "confidence": 0.0, "school": ""}
var color_conf := 0.6
var frame := 0
var record := false
var record_idx := 0
var saved_count := 0
var last_saved := ""
var off_hand := false
var accessibility := false
var demo_caption := ""
var shot_path := ""
var shot_wait := -1
var guide: Dictionary = {}
var font: SystemFont
var font_bold: SystemFont
var font_title: SystemFont


func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans", "Liberation Sans", "sans-serif"])
	font_bold = SystemFont.new()
	font_bold.font_names = font.font_names
	font_bold.font_weight = 700
	font_title = SystemFont.new()
	font_title.font_names = PackedStringArray(["DejaVu Serif", "Liberation Serif", "serif"])
	font_title.font_weight = 700
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	rec = Recognizer.new()
	symbols = GlyphBank.launch_symbols()
	color_conf = Tuning.f("casting.color_confidence")
	for sym: String in symbols:
		guide[sym] = GlyphBank.canonical_path(sym)
	_parse_args()
	queue_redraw()


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	var demo_syms: Array = []
	var demo_end := "burst"
	var seed_v := 3
	var k := 0
	while k < args.size():
		var a: String = args[k]
		if a == "--demo" and k + 1 < args.size():
			demo_syms = Array(args[k + 1].split(","))
			k += 1
			if k + 1 < args.size() and not args[k + 1].begins_with("--"):
				demo_end = args[k + 1]
				k += 1
		elif a == "--shot" and k + 1 < args.size():
			shot_path = args[k + 1]
			k += 1
		elif a == "--seed" and k + 1 < args.size():
			seed_v = int(args[k + 1])
			k += 1
		elif a == "--record":
			record = true
		k += 1
	if not demo_syms.is_empty():
		var synth := StrokeSynth.new(seed_v)
		var spec := {"symbols": demo_syms, "ending": demo_end, "size": 0.3 if demo_syms.size() == 1 else 0.24, "noise": 0.8,
			"screen": get_viewport_rect().size}
		stroke = synth.draw(spec)
		demo_caption = "demo · StrokeSynth (seed %d): %s + %s" % [seed_v, " , ".join(PackedStringArray(demo_syms)), demo_end]
		_finish_stroke(false)
	if shot_path != "":
		shot_wait = SHOT_FRAMES


# --- input -------------------------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			_begin()
		elif drawing:
			_end()
	elif event is InputEventMouseMotion and drawing:
		_sample()


func _unhandled_key_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	match ke.keycode:
		KEY_R:
			record = not record
		KEY_RIGHT, KEY_TAB:
			record_idx = (record_idx + 1) % symbols.size()
		KEY_LEFT:
			record_idx = (record_idx - 1 + symbols.size()) % symbols.size()
		KEY_O:
			off_hand = not off_hand
		KEY_A:
			accessibility = not accessibility
		KEY_C:
			stroke = null
			result = null
			parts = {}
			feats = null
			demo_caption = ""
		KEY_ESCAPE:
			get_tree().quit()
	queue_redraw()


func _begin() -> void:
	stroke = Stroke.new()
	var vs := get_viewport_rect().size
	stroke.screen_size = vs
	stroke.crosshair = vs * 0.5
	stroke.caster_screen = Vector2(vs.x * 0.5, vs.y * 0.845)
	stroke.dominant_hand = Stroke.Hand.RIGHT
	stroke.hand = Stroke.Hand.LEFT if off_hand else Stroke.Hand.RIGHT
	t_press = Time.get_ticks_usec()
	drawing = true
	result = null
	parts = {}
	feats = null
	demo_caption = ""
	live = {"symbol": "", "confidence": 0.0, "school": ""}
	_sample()


func _end() -> void:
	_sample()
	drawing = false
	stroke.released_at = float(Time.get_ticks_usec() - t_press) / 1e6
	_finish_stroke(record)


func _sample() -> void:
	var t := float(Time.get_ticks_usec() - t_press) / 1e6
	if stroke.size() > 0 and t <= stroke.times[stroke.size() - 1]:
		return
	stroke.add(get_local_mouse_position(), t)


func _process(_delta: float) -> void:
	frame += 1
	if drawing:
		_sample()   # one sample per frame even when the pen is still: stops and holds are time
		if frame % LIVE_EVERY == 0 and stroke.size() > 3:
			live = rec.live(stroke, {})
		queue_redraw()
	if shot_wait > 0:
		shot_wait -= 1
		if shot_wait == 0:
			var img := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(shot_path.get_base_dir())
			img.save_png(shot_path)
			print("glyph lab: saved ", shot_path)
			get_tree().quit()


func _finish_stroke(save: bool) -> void:
	if stroke == null or stroke.size() == 0:
		return
	result = rec.recognize(stroke, {"accessibility": accessibility})
	parts = rec.last_parts
	feats = StrokeFeatures.new(stroke)
	if save:
		var sym: String = symbols[record_idx]
		var dir := "user://strokes/%s" % sym
		DirAccess.make_dir_recursive_absolute(dir)
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		var path := "%s/%s_%03d.json" % [dir, stamp, saved_count]
		var fa := FileAccess.open(path, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(stroke.to_dict()))
			fa.close()
			saved_count += 1
			last_saved = path
	queue_redraw()


# --- drawing -----------------------------------------------------------------------------------------------------------

func _draw() -> void:
	var vs := get_viewport_rect().size
	_draw_background(vs)
	_draw_guide(vs)
	_draw_reticle(vs)
	_draw_stroke()
	_draw_panel(vs)
	if demo_caption != "":
		_text(Vector2(GUIDE_W + 40.0, 44.0), demo_caption, 15, MUTED)


func _draw_background(vs: Vector2) -> void:
	var top := NIGHT.lerp(SKY, 0.55)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]),
		PackedColorArray([top, top, NIGHT, NIGHT]))
	# a soft sky glow above the canvas
	var c := Vector2(vs.x * 0.42, -vs.y * 0.1)
	for k in 6:
		draw_circle(c, vs.y * (0.95 - 0.12 * k), Color(SKY.r, SKY.g, SKY.b, 0.07))


func _draw_guide(vs: Vector2) -> void:
	_panel_box(Rect2(16, 16, GUIDE_W - 8.0, vs.y - 32.0), 0.22)
	_text(Vector2(32, 46), "GUIDE", 14, CANDLE, font_bold)
	_text(Vector2(32, 46), "דף הסמלים", 14, MUTED, font, HORIZONTAL_ALIGNMENT_RIGHT, GUIDE_W - 40.0)
	var cell := Vector2((GUIDE_W - 40.0) / 2.0, (vs.y - 100.0) / 8.0)
	for i in symbols.size():
		var sym: String = symbols[i]
		var o := Vector2(32.0 + float(i % 2) * cell.x, 62.0 + float(i / 2) * cell.y)
		var box := minf(cell.x, cell.y) - 30.0
		var path: PackedVector2Array = guide[sym]
		var pts := PackedVector2Array()
		for p in path:
			pts.append(o + Vector2((cell.x - box) * 0.5, 6.0) + p * box)
		var col := GlyphBank.color_of(sym)
		var lit := result != null and not result.glyphs.is_empty() and (result.glyphs as Array).any(
			func(g: RecognitionResult.Glyph) -> bool: return g.symbol == sym)
		var target: bool = record and String(symbols[record_idx]) == sym
		var a := 0.85 if lit else (0.6 if target else 0.28)
		if lit or target:
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.18), 7.0, true)
		draw_polyline(pts, Color(col.r, col.g, col.b, a), 2.0, true)
		draw_circle(pts[0], 2.5, Color(INK.r, INK.g, INK.b, a))
		_text(o + Vector2(0, box + 22.0), sym, 12, Color(MUTED.r, MUTED.g, MUTED.b, 0.6 + 0.4 * float(lit or target)), font,
			HORIZONTAL_ALIGNMENT_CENTER, cell.x)


func _draw_reticle(vs: Vector2) -> void:
	var c := vs * 0.5
	var col := Color(INK.r, INK.g, INK.b, 0.35)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * 6.0, c + d * 16.0, col, 1.5, true)
	draw_arc(c, 3.0, 0.0, TAU, 16, col, 1.0, true)
	# the caster's place on screen (an Imbue hook turns toward it)
	var cs := Vector2(vs.x * 0.5, vs.y * 0.845)
	var hat := PackedVector2Array([cs + Vector2(-11, 8), cs + Vector2(11, 8), cs + Vector2(2, -16), cs + Vector2(-11, 8)])
	draw_polyline(hat, Color(MUTED.r, MUTED.g, MUTED.b, 0.45), 1.5, true)
	_text(cs + Vector2(-60, 28), "caster · המטיל", 12, Color(MUTED.r, MUTED.g, MUTED.b, 0.5), font, HORIZONTAL_ALIGNMENT_CENTER, 120)


func _draw_stroke() -> void:
	if stroke == null or stroke.size() < 2:
		return
	if result == null or parts.is_empty():
		var col := INK.lerp(MUTED, 0.3)
		if float(live["confidence"]) > color_conf and String(live["symbol"]) != "":
			col = GlyphBank.color_of(live["symbol"])
		_glow(stroke.points, col)
		return
	var glyph_paths: Array = parts.get("glyphs", [])
	if result.echo or glyph_paths.is_empty():
		_glow(stroke.points, INK.lerp(MUTED, 0.5))
		_text(stroke.points[0] + Vector2(14, -14), "echo · הד", 14, CANDLE)
		return
	# the raw stroke faintly underneath, then each glyph in its school colour and the ending tail
	draw_polyline(stroke.points, Color(INK.r, INK.g, INK.b, 0.12), 2.0, true)
	var bad := result.quality == RecognitionResult.Quality.BACKFIRE
	for gi in glyph_paths.size():
		var gp: PackedVector2Array = glyph_paths[gi]
		if gp.size() < 2 or gi >= result.glyphs.size():
			continue
		var g: RecognitionResult.Glyph = result.glyphs[gi]
		var col := DIM_RED if bad else GlyphBank.color_of(g.symbol)
		_glow(gp, col)
		var bb := g.bbox
		draw_rect(bb.grow(10.0), Color(col.r, col.g, col.b, 0.16), false, 1.0)
		_text(bb.position + Vector2(-10, bb.size.y + 34.0), "%d · %s %.2f" % [gi + 1, g.symbol, g.confidence], 14, col.lerp(Color.WHITE, 0.3), font_bold)
	var tail: PackedVector2Array = parts.get("tail", PackedVector2Array())
	var subj_col := DIM_RED if bad else GlyphBank.color_of(result.glyphs[result.glyphs.size() - 1].symbol)
	if tail.size() >= 2:
		var tc := subj_col.lerp(Color.WHITE, 0.35)
		_glow(tail, tc, 0.8)
		var e := tail[tail.size() - 1]
		var d := (e - tail[maxi(0, tail.size() - 5)]).normalized()
		if d != Vector2.ZERO:
			var sd := Vector2(-d.y, d.x)
			draw_colored_polygon(PackedVector2Array([e + d * 12.0, e - d * 6.0 + sd * 8.0, e - d * 6.0 - sd * 8.0]), tc)
		draw_circle(tail[0], 4.0, CANDLE)
		_text(tail[0] + Vector2(10, 22), "cut · %s" % result.ending, 13, CANDLE)
	# stops: dots, commas, a charge; the final hold
	if feats != null:
		for st: Dictionary in feats.stops:
			var k: int = (int(st["k0"]) + int(st["k1"])) / 2
			var dur: float = st["dur"]
			if dur < Tuning.f("casting.dot_pause_min_s"):
				continue
			var p := feats.p[k]
			draw_arc(p, 7.0 + 14.0 * minf(dur, 1.2), 0.0, TAU, 28, Color(CANDLE.r, CANDLE.g, CANDLE.b, 0.75), 1.5, true)
			_text(p + Vector2(12, -10), "%.2fs" % dur, 12, CANDLE)
		if feats.final_hold >= Tuning.f("casting.dot_pause_min_s"):
			var pe := stroke.points[stroke.size() - 1]
			draw_arc(pe, 9.0 + 14.0 * minf(feats.final_hold, 1.2), 0.0, TAU, 28, Color(INK.r, INK.g, INK.b, 0.6), 1.5, true)
			_text(pe + Vector2(14, 16), "hold %.2fs" % feats.final_hold, 12, INK)


## A glowing trail: soft wide passes in the colour, then a thin bright core (style guide: blur + white core).
func _glow(raw: PackedVector2Array, col: Color, k: float = 1.0) -> void:
	if raw.size() < 2:
		return
	var pts := raw
	# wide lines spike at sharp turns and jittery short steps: the soft passes use the path thinned to steps of a few
	# pixels, drawn in pieces split at sharp turns, with a round joint
	var thin := PackedVector2Array([pts[0]])
	for p in pts:
		if p.distance_to(thin[thin.size() - 1]) >= 5.0:
			thin.append(p)
	if thin.size() < 2:
		thin.append(pts[pts.size() - 1])
	pts = thin
	var pieces: Array = []
	var joints := PackedVector2Array()
	var cur := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		cur.append(pts[i])
		if i < pts.size() - 1:
			var a := pts[i] - pts[i - 1]
			var b := pts[i + 1] - pts[i]
			if a.length() > 0.5 and b.length() > 0.5 and absf(a.angle_to(b)) > deg_to_rad(80.0):
				pieces.append(cur)
				joints.append(pts[i])
				cur = PackedVector2Array([pts[i]])
	pieces.append(cur)
	for pass_i in 4:
		var w := (26.0 - 6.0 * pass_i) * k
		var c := Color(col.r, col.g, col.b, 0.05 + 0.06 * pass_i)
		for pc: PackedVector2Array in pieces:
			if pc.size() >= 2:
				draw_polyline(pc, c, w, true)
		for j in joints:
			draw_circle(j, w * 0.5, Color(c.r, c.g, c.b, c.a * 0.6))
	draw_polyline(raw, col, 3.5 * k, true)
	draw_polyline(raw, col.lerp(Color.WHITE, 0.75), 1.5 * k, true)


func _draw_panel(vs: Vector2) -> void:
	var r := Rect2(PANEL_X, 16, vs.x - PANEL_X - 16.0, vs.y - 32.0)
	_panel_box(r, 0.35)
	var x := r.position.x + 22.0
	var w := r.size.x - 44.0
	_text(Vector2(x, 62), "GLYPH LAB", 30, CANDLE, font_title)
	_text(Vector2(x, 62), "מעבדת הסמלים", 15, MUTED, font, HORIZONTAL_ALIGNMENT_RIGHT, w)
	_text(Vector2(x, 86), "draw with the left mouse button · שלב 3", 12, MUTED)
	draw_line(Vector2(x, 100), Vector2(x + w, 100), Color(1, 1, 1, 0.08), 1.0)
	var y := 136.0
	if result == null:
		if drawing:
			var sym: String = live["symbol"]
			var conf: float = live["confidence"]
			var lit := conf > color_conf and sym != ""
			_text(Vector2(x, y), "live · קריאה חיה", 13, MUTED)
			y += 34.0
			_text(Vector2(x, y), sym if sym != "" else "...", 28, GlyphBank.color_of(sym) if lit else INK.lerp(MUTED, 0.4), font_bold)
			y += 18.0
			_bar(Vector2(x, y), w, conf, GlyphBank.color_of(sym) if lit else MUTED)
		else:
			_text(Vector2(x, y), "Draw a symbol, flick an ending, release.", 14, INK)
			_text(Vector2(x, y + 24), "ציירו סמל, הוסיפו סיום ושחררו.", 14, MUTED, font, HORIZONTAL_ALIGNMENT_RIGHT, w)
		_draw_footer(r, x, w)
		return
	if result.echo or result.glyphs.is_empty():
		_text(Vector2(x, y + 10), "ECHO · הד", 28, CANDLE, font_bold)
		_text(Vector2(x, y + 40), "the pen did not leave the press point", 13, MUTED)
		_draw_footer(r, x, w)
		return
	var subj: RecognitionResult.Glyph = result.glyphs[0]
	var col := GlyphBank.color_of(subj.symbol)
	var school: String = subj.school
	var tcol := col.lerp(Color.WHITE, 0.3)
	_text(Vector2(x, y + 6), subj.symbol, 34, tcol, font_bold)
	_text(Vector2(x, y + 6), "%s · %s" % [SCHOOL_HE.get(school, school), school], 16, tcol, font, HORIZONTAL_ALIGNMENT_RIGHT, w)
	y += 24.0
	_bar(Vector2(x, y), w, subj.confidence, col)
	_text(Vector2(x, y + 30), "confidence %.3f" % subj.confidence, 13, INK)
	var ru := "runner-up %s %.3f" % [subj.runner_up, subj.runner_up_confidence] if subj.runner_up != "" else "runner-up -"
	_text(Vector2(x, y + 30), ru, 13, MUTED, font, HORIZONTAL_ALIGNMENT_RIGHT, w)
	y += 62.0
	var chain := []
	for g: RecognitionResult.Glyph in result.glyphs:
		chain.append(g.symbol)
	var rows := [
		["glyphs", "סמלים", " , ".join(PackedStringArray(chain))],
		["ending", "סיום", "%s  (%.2f)" % [result.ending, result.ending_confidence]],
		["size", "גודל", "%s  %.2f" % [RecognitionResult.Size.keys()[result.size_class], result.size_ratio]],
		["speed", "מהירות", "%s  %.2f H/s" % [RecognitionResult.Speed.keys()[result.speed_class], result.speed]],
		["charge", "טעינה", "%.2f s" % result.charge_s + ("   beam hold %.2f s" % result.beam_hold_s if result.ending == "beam" else "")],
		["copies", "עותקים", "%d  (%d dots)" % [subj.dots + 1, subj.dots]],
		["loops", "לולאות", str(result.glyphs[result.glyphs.size() - 1].loops)],
		["polarity", "כיוון", RecognitionResult.Polarity.keys()[subj.polarity]],
		["arc", "קשת", "yes" if result.arc else "no"],
		["quality", "איכות", RecognitionResult.Quality.keys()[result.quality]],
		["perfect", "מושלם", ("yes" if result.perfect else "no") + "   accuracy %.2f" % result.accuracy],
		["time", "זמן", "%.2f s drawn · %.1f ms read" % [result.duration_s, float(rec.last_us) / 1000.0]],
	]
	y = _draw_rows(rows, x, y, w)
	_draw_speed(Rect2(x, y + 8.0, w, 88.0))
	_draw_footer(r, x, w)


func _draw_rows(rows: Array, x: float, y: float, w: float) -> float:
	for row: Array in rows:
		var val_col := INK
		if row[0] == "quality":
			val_col = DIM_RED if result.quality == RecognitionResult.Quality.BACKFIRE else (CANDLE if result.quality == RecognitionResult.Quality.CLEAN else INK)
		if row[0] == "perfect" and result.perfect:
			val_col = CANDLE
		_text(Vector2(x, y), String(row[0]), 13, MUTED)
		_text(Vector2(x + 88.0, y), String(row[2]), 15, val_col, font_bold)
		_text(Vector2(x, y), String(row[1]), 12, Color(MUTED.r, MUTED.g, MUTED.b, 0.7), font, HORIZONTAL_ALIGNMENT_RIGHT, w)
		y += 31.0
	return y


## The pen speed over time (StrokeFeatures, screen heights per second): stops shaded, the pause threshold dashed.
func _draw_speed(r: Rect2) -> void:
	if feats == null or feats.v.size() < 2:
		return
	_text(r.position + Vector2(0, -2), "pen speed · מהירות העט", 12, MUTED)
	var plot := Rect2(r.position + Vector2(0, 10), r.size - Vector2(0, 14))
	draw_rect(plot, Color(1, 1, 1, 0.04))
	var vmax := 0.5
	for v in feats.v:
		vmax = maxf(vmax, v)
	var n := feats.v.size()
	for st: Dictionary in feats.stops:
		var x0 := plot.position.x + plot.size.x * float(st["k0"]) / float(n - 1)
		var x1 := plot.position.x + plot.size.x * float(st["k1"]) / float(n - 1)
		draw_rect(Rect2(x0, plot.position.y, maxf(x1 - x0, 2.0), plot.size.y), Color(CANDLE.r, CANDLE.g, CANDLE.b, 0.18))
	var ty := plot.end.y - plot.size.y * feats.pause_speed / vmax
	draw_dashed_line(Vector2(plot.position.x, ty), Vector2(plot.end.x, ty), Color(INK.r, INK.g, INK.b, 0.3), 1.0, 4.0)
	var pts := PackedVector2Array()
	for k in n:
		pts.append(Vector2(plot.position.x + plot.size.x * float(k) / float(n - 1), plot.end.y - plot.size.y * feats.v[k] / vmax))
	var col := GlyphBank.color_of(result.glyphs[0].symbol) if result != null and not result.glyphs.is_empty() else INK
	draw_polyline(pts, col, 1.5, true)
	_text(plot.position + Vector2(4, 12), "%.1f H/s" % vmax, 11, MUTED)


func _draw_footer(r: Rect2, x: float, w: float) -> void:
	var y := r.end.y - 118.0
	draw_line(Vector2(x, y - 22), Vector2(x + w, y - 22), Color(1, 1, 1, 0.08), 1.0)
	if record:
		draw_circle(Vector2(x + 7, y - 5), 6.0, DIM_RED)
		_text(Vector2(x + 20, y), "RECORD  %s" % symbols[record_idx], 16, INK, font_bold)
		_text(Vector2(x, y), "הקלטה", 13, MUTED, font, HORIZONTAL_ALIGNMENT_RIGHT, w)
		_text(Vector2(x, y + 22), "saved %d · user://strokes/%s/" % [saved_count, symbols[record_idx]], 12, MUTED)
	else:
		_text(Vector2(x, y), "R record · ←/→ symbol · C clear", 13, MUTED)
		_text(Vector2(x, y + 22), "O off hand %s · A accessibility %s" % ["on" if off_hand else "off", "on" if accessibility else "off"], 12, MUTED)
	_text(Vector2(x, y + 50), "trail lights at confidence > %.2f" % color_conf, 12, Color(MUTED.r, MUTED.g, MUTED.b, 0.75))
	_text(Vector2(x, y + 72), "data/glyphs.json · $Q n=%d" % QPointRecognizer.N, 12, Color(MUTED.r, MUTED.g, MUTED.b, 0.75))


func _bar(pos: Vector2, w: float, v: float, col: Color) -> void:
	draw_rect(Rect2(pos, Vector2(w, 8)), Color(1, 1, 1, 0.07))
	draw_rect(Rect2(pos, Vector2(w * clampf(v, 0.0, 1.0), 8)), col)
	for th: String in ["quality.crumble_min", "quality.mixture_min", "quality.clean_min", "quality.perfect_min"]:
		var tx := pos.x + w * Tuning.f(th)
		draw_line(Vector2(tx, pos.y - 3), Vector2(tx, pos.y + 11), Color(INK.r, INK.g, INK.b, 0.35), 1.0)


func _panel_box(r: Rect2, alpha: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(SKY.r, SKY.g, SKY.b, alpha)
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	draw_style_box(sb, r)


func _text(pos: Vector2, s: String, size_px: int, col: Color, f: Font = null, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(f if f != null else font, pos, s, align, width, size_px, col)
