class_name RuneCrosshair
extends Control
## The magister camera's crosshair (docs/DESIGN.md, "מצלמת המגיסטר": a small rune-shaped crosshair in the middle of the
## screen): an open diamond, its four strokes not meeting at the corners, a short tick above it and a dot in the middle;
## pale candle-gold over a dark rim so it reads on night stone and on bright magic alike. No text.
## While a stroke is drawn it also draws the pen (`pen`): the cursor, a small glowing point where the mouse is.
## Sizes scale with the screen height (aim.crosshair_px is at 900 px high).

const INK := Color(1.0, 0.93, 0.76, 0.92)
const RIM := Color(0.02, 0.03, 0.07, 0.55)
const PEN := Color(1.0, 0.9, 0.62, 1.0)

var pen: Variant = null          # Vector2 while a stroke is drawn (the cursor), else null
var dim := false                 # a stroke is being drawn: the crosshair steps back, the pen leads


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	queue_redraw()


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
	var s := Tuning.f("aim.crosshair_px") * k
	var a := 0.45 if dim else 1.0
	for pass_i in 2:
		var col := RIM if pass_i == 0 else INK
		col.a *= a
		var wdt := (3.4 if pass_i == 0 else 1.6) * k
		for ln: Array in rune_lines(s):
			draw_line(c + ln[0], c + ln[1], col, wdt, true)
		draw_circle(c, (2.6 if pass_i == 0 else 1.5) * k, col)
	if pen is Vector2:
		var p: Vector2 = pen
		draw_circle(p, 9.0 * k, Color(PEN.r, PEN.g, PEN.b, 0.18))
		draw_circle(p, 5.0 * k, Color(PEN.r, PEN.g, PEN.b, 0.45))
		draw_circle(p, 2.4 * k, PEN)
