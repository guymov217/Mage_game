class_name RuneCrosshair
extends Control
## The magister camera's crosshair (docs/DESIGN.md, "מצלמת המגיסטר": a small rune-shaped crosshair in the middle of the
## screen): an open diamond, its four strokes not meeting at the corners, a short tick above it and a dot in the middle;
## pale candle-gold over a dark rim so it reads on night stone and on bright magic alike. No text.
## While a stroke is drawn it also draws the pen (`pen`): the cursor, a small glowing point where the mouse is.
## Sizes scale with the screen height (aim.crosshair_px is at 900 px high).
## Draw-then-aim (DESIGN "צייר, ואז כוון" 4; docs/style/hud_hub.md A4): while a spell waits charged (`form` set by
## ChargeView) the crosshair morphs over hud.reticle_morph_s (a crossfade, never a one-frame swap) into the form's
## reticle: "bolt" a dot and four short ticks (Bolts, flowing spells, Mark, Tether), "beam" an open ring, "wall" a short
## horizontal bar, "rune" a small circle, "summon" a small up-chevron; "" the rune crosshair. Round it the FUSE RING
## (`fuse` 1 -> 0 over casting.charge_max_s): hud.fuse_ticks ticks in the school's colour over the dark rim, going out
## clockwise from the top; in the last hud.fuse_flash_s they flash white as the hum rises. `shake` moves the reticle (a
## broken wand arm, Caster.reticle_shake). No text.

const INK := Color(1.0, 0.93, 0.76, 0.92)
const RIM := Color(0.02, 0.03, 0.07, 0.55)
const PEN := Color(1.0, 0.9, 0.62, 1.0)

var pen: Variant = null          # Vector2 while a stroke is drawn (the cursor), else null
var dim := false                 # a stroke is being drawn: the crosshair steps back, the pen leads
var form := ""                   # the charged form's reticle ("" the crosshair): bolt | beam | wall | rune | summon
var fuse := -1.0                 # the charged spell's fuse left, 1..0 (< 0: none)
var fuse_color := Color.WHITE    # the school's colour
var shake := Vector2.ZERO        # px: a broken wand arm shakes the charged reticle
var shown := ""                  # the reticle drawn now (after the morph); tests
var _prev := ""
var _morph := 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	if form != shown:
		_prev = shown
		shown = form
		_morph = 0.0
	_morph = minf(1.0, _morph + dt / maxf(Tuning.f("hud.reticle_morph_s"), 1e-3))
	queue_redraw()


## The reticle a form shows while charged (docs/style/hud_hub.md A4).
static func reticle_of(form_: String) -> String:
	match form_:
		"beam":
			return "beam"
		"wall":
			return "wall"
		"rune":
			return "rune"
		"raise":
			return "summon"
		"":
			return ""
	return "bolt"


## The lines and circles of reticle `r` at `c`, `k` px per 900-high px: [[a, b], ...] and [[centre, radius, arc_from, arc_to]].
static func reticle_shapes(r: String, c: Vector2, k: float, crosshair_px: float) -> Dictionary:
	var R: Dictionary = Tuning.value("hud.reticle_px")
	var lines := []
	var arcs := []
	var dots := []
	match r:
		"":
			for ln: Array in rune_lines(crosshair_px * k):
				lines.append([c + (ln[0] as Vector2), c + (ln[1] as Vector2)])
			dots.append(c)
		"bolt":
			var tk: Array = R.tick
			for d: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				lines.append([c + d * float(tk[0]) * k, c + d * float(tk[1]) * k])
			dots.append(c)
		"beam":
			# (open: two arcs with gaps left and right)
			var g := deg_to_rad(float(R.beam_gap_deg)) * 0.5
			arcs.append([c, float(R.beam_r) * k, -PI * 0.5 + g, PI * 0.5 - g])
			arcs.append([c, float(R.beam_r) * k, PI * 0.5 + g, PI * 1.5 - g])
			dots.append(c)
		"wall":
			var b: Array = R.bar
			lines.append([c + Vector2(-float(b[0]) * 0.5, 0.0) * k, c + Vector2(float(b[0]) * 0.5, 0.0) * k])
			lines.append([c + Vector2(-float(b[0]) * 0.5, -float(b[1])) * k, c + Vector2(-float(b[0]) * 0.5, float(b[1])) * k])
			lines.append([c + Vector2(float(b[0]) * 0.5, -float(b[1])) * k, c + Vector2(float(b[0]) * 0.5, float(b[1])) * k])
		"rune":
			arcs.append([c, float(R.rune_r) * k, 0.0, TAU])
			dots.append(c)
		"summon":
			var h := float(R.chevron) * k
			lines.append([c + Vector2(-h, h * 0.5), c + Vector2(0.0, -h * 0.5)])
			lines.append([c + Vector2(0.0, -h * 0.5), c + Vector2(h, h * 0.5)])
			dots.append(c)
	return {"lines": lines, "arcs": arcs, "dots": dots}


## Which of the fuse's ticks are still lit at `frac` left (index 0 at the top, clockwise): they go out clockwise from the top.
static func fuse_lit(frac: float, n: int) -> Array:
	var lit := int(ceil(clampf(frac, 0.0, 1.0) * float(n) - 1e-6))
	var out := []
	for i in n:
		out.append(i >= n - lit)
	return out


## The strokes of the rune, centred on the origin, for a crosshair `s` pixels across.
static func rune_lines(s: float) -> Array:
	var h := s * 0.5
	var g := s * 0.13                     # the gap at each corner
	var out := []
	var corners := [Vector2(0, -h), Vector2(h, 0), Vector2(0, h), Vector2(-h, 0)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var d := (b - a).normalized()
		out.append([a + d * g, b - d * g])
	out.append([Vector2(0, -h - s * 0.12), Vector2(0, -h - s * 0.34)])   # the tick above
	return out


func _draw() -> void:
	var vs := get_viewport_rect().size
	var k := vs.y / 900.0
	var c := vs * 0.5
	var a := 0.45 if dim else 1.0
	var cs := c + shake
	var mk := _morph * _morph * (3.0 - 2.0 * _morph)
	if _morph < 1.0:
		_draw_reticle(_prev, cs if _prev != "" else c, k, a * (1.0 - mk))
	_draw_reticle(shown, cs if shown != "" else c, k, a * (mk if _morph < 1.0 else 1.0))
	if fuse >= 0.0:
		_draw_fuse(cs, k)
	if pen is Vector2:
		var p: Vector2 = pen
		draw_circle(p, 9.0 * k, Color(PEN.r, PEN.g, PEN.b, 0.18))
		draw_circle(p, 5.0 * k, Color(PEN.r, PEN.g, PEN.b, 0.45))
		draw_circle(p, 2.4 * k, PEN)


func _draw_reticle(r: String, c: Vector2, k: float, a: float) -> void:
	if a <= 0.0:
		return
	var sh := reticle_shapes(r, c, k, Tuning.f("aim.crosshair_px"))
	for pass_i in 2:
		var col := RIM if pass_i == 0 else INK
		col.a *= a
		var wdt := (3.4 if pass_i == 0 else 1.6) * k
		for ln: Array in sh.lines:
			draw_line(ln[0], ln[1], col, wdt, true)
		for ar: Array in sh.arcs:
			draw_arc(ar[0], float(ar[1]), float(ar[2]), float(ar[3]), 32, col, wdt, true)
		for d: Vector2 in sh.dots:
			draw_circle(d, (2.6 if pass_i == 0 else 1.5) * k, col)


## The fuse ring: hud.fuse_ticks ticks round the reticle, lit in the school's colour, going out clockwise; white in the
## last hud.fuse_flash_s.
func _draw_fuse(c: Vector2, k: float) -> void:
	var n := Tuning.i("hud.fuse_ticks")
	var r := Tuning.f("hud.fuse_r_px") * k
	var R: Dictionary = Tuning.value("hud.reticle_px")
	var tl := float(R.fuse_tick) * k
	var w := float(R.fuse_w) * k
	var left_s := fuse * Tuning.f("casting.charge_max_s")
	var hot := left_s <= Tuning.f("hud.fuse_flash_s")
	var lit := fuse_lit(fuse, n)
	for i in n:
		var ang := -PI * 0.5 + TAU * (float(i) + 0.5) / float(n)
		var d := Vector2(cos(ang), sin(ang))
		var p0 := c + d * (r - tl * 0.5)
		var p1 := c + d * (r + tl * 0.5)
		var on: bool = lit[i]
		var rim := RIM
		rim.a *= 1.0 if on else 0.5
		draw_line(p0, p1, rim, w + 1.8 * k, true)
		var col := (Color.WHITE if hot else fuse_color) if on else Color(INK.r, INK.g, INK.b, 0.18)
		draw_line(p0, p1, col, w, true)
