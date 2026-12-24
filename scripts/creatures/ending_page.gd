extends Control
## The page a room ends with, painted at a given age: parchment, the drawing inked in stroke by stroke, the name, what
## happened, at most three facts of the real fight and the wax seal of the school that won. It only paints: what to say and
## when comes from trial_ending.gd. The whole look of every ending is in this file and in data/creatures/trial_ending.json.
## docs/tech/stage_ending.md
const SIZE := Vector2(600, 800)
const INK := Color("2b1a12")
const RUST := Color("8a3b22")
const FADED := Color("8d6d47")
const BRASS := Color("b98a45")
const PLATE := Rect2(66, 134, 468, 366)
const NAME_BOX := Rect2(62, 46, 476, 62)
const LINE_BOX := Rect2(70, 504, 460, 78)
const STORY_BOX := Rect2(64, 510, 472, 146)
const NEXT_BOX := Rect2(256, 672, 280, 70)
const FLAGS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
const LEAF_RING := Vector2(300, 306)
const AwardInk := preload("res://scripts/ordan/book/award_ink.gd")
const PAPER := """
shader_type canvas_item;
uniform vec2 size = vec2(600.0,800.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3,289.1))) * 45758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x), mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x), f.y);
}
float fbm(vec2 p) { return n(p)*0.5 + n(p*2.1+7.0)*0.27 + n(p*4.3+3.0)*0.15 + n(p*9.1)*0.08; }
void fragment() {
	vec2 p = UV*size;
	// A torn, handled edge: never a straight side.
	float tear = 7.0*fbm(p*0.035) + 3.0*n(p*0.21);
	vec2 q = min(p, size-p);
	float edge = min(q.x,q.y) - tear;
	float corner = length(max(vec2(26.0)-q, 0.0)) - 22.0;
	edge = min(edge, -corner*0.9+2.0);
	float cloud = fbm(p*0.011+vec2(3.0,9.0));
	float fibre = n(vec2(p.x*0.9,p.y*0.07))*0.5 + n(vec2(p.x*0.06,p.y*0.8)+5.0)*0.5;
	vec3 c = mix(vec3(0.905,0.822,0.640), vec3(0.965,0.905,0.755), smoothstep(0.25,0.75,cloud));
	c *= 0.955 + 0.09*fibre;
	c *= 1.0 - 0.10*smoothstep(0.60,0.78,fbm(p*0.02+31.0));
	// Browned toward the edge, with a darker singed line.
	float burn = smoothstep(58.0,0.0,edge + 14.0*(fbm(p*0.03+4.0)-0.5));
	c = mix(c, vec3(0.62,0.43,0.24), burn*0.62);
	c = mix(c, vec3(0.30,0.17,0.09), smoothstep(6.0,0.0,edge)*0.8);
	// Two old folds.
	float fold = smoothstep(3.0,0.0,abs(p.y-size.y*0.5+1.4*sin(p.x*0.02)));
	c *= 1.0 - 0.07*fold; c += 0.035*smoothstep(3.0,0.0,abs(p.y-size.y*0.5-3.0));
	COLOR = vec4(c, smoothstep(0.0,1.6,edge));
}
"""
const WAX := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.6,0.15,0.1,1.0);
uniform float spread = 1.0;
uniform float pressed = 0.0;
uniform float heat = 0.0;
float h1(float a) { return 0.055*sin(a*3.0+0.7) + 0.045*sin(a*5.0+2.1) + 0.022*sin(a*9.0+4.0); }
float height(vec2 p) {
	float r = length(p);
	float a = atan(p.y,p.x);
	float rim = 0.86 + h1(a);
	float blob = sqrt(max(0.0, 1.0 - pow(r/rim, 2.6)));
	float flat_floor = 0.42 + 0.05*sin(a*2.0);
	float inner = smoothstep(0.60,0.70,r);
	float lip = exp(-pow((r-0.72)/0.075,2.0))*0.30;
	float die = mix(flat_floor, blob, inner) + lip;
	return mix(blob, min(die, blob*1.25+0.1), pressed);
}
void fragment() {
	vec2 p = (UV-0.5)*2.0/max(spread,0.01);
	float a = atan(p.y,p.x);
	float r = length(p);
	float rim = 0.86 + h1(a);
	float e = 0.012;
	vec3 nrm = normalize(vec3(height(p-vec2(e,0.0))-height(p+vec2(e,0.0)), height(p-vec2(0.0,e))-height(p+vec2(0.0,e)), 0.055));
	vec3 l = normalize(vec3(-0.5,-0.62,0.62));
	float d = max(0.0,dot(nrm,l));
	float s = pow(max(0.0,dot(reflect(-l,nrm),vec3(0.0,0.0,1.0))),22.0);
	vec3 c = tint.rgb*(0.30+0.92*d) + vec3(1.0,0.93,0.82)*s*0.62;
	c = mix(c, tint.rgb*1.5+vec3(0.38,0.17,0.04), heat*0.62);
	float cover = smoothstep(rim+0.012,rim-0.012,r);
	float shade = smoothstep(rim+0.16,rim-0.06,length(p-vec2(0.035,0.055)))*0.42;
	vec2 q = abs(UV-0.5)*2.0;
	shade *= smoothstep(1.0,0.90,max(q.x,q.y));   // (never cut off at the edge of its box)
	COLOR = mix(vec4(0.10,0.05,0.02,shade*(1.0-cover)), vec4(c,1.0), cover);
}
"""

## Which page: "plain" (a creature or a room), "boss" (gilt, the larger seal), "begun" (a defeat: a first sketch, no seal),
## "leaf" (a chapter's own page: its great seal, its rooms round it, and where the trail goes on).
var kind := "plain"
## What to show (trial_ending.gd fills it): plate (CreatureInk), or marks (the glyphs that answered) for a room with no creature.
var plate := {}
var marks: Array[Dictionary] = []   # {path, color}
var rooms := 0                      # a leaf: the rooms of its chapter
var next := ""                      # and the name of the one the trail leads to
var emblem := 0
var share := 1.0                    # how much of the drawing gets done
var title := ""
var line := ""
var facts: Array[Dictionary] = []   # {icon, text, path?}
var tint := Color("b0432a")
var sigil: PackedVector2Array = []
var times := {}
var age := 0.0
var on_screen: PackedStringArray = []

var _wash: ImageTexture
var _paper: ColorRect
var _wax: ColorRect
var _over: Control
var _total := 0.0
var _seal := Vector2(474, 690)
var _seal_r := 62.0


func _ready() -> void:
	size = SIZE
	if kind == "boss":
		_seal = Vector2(462, 678)
		_seal_r = 76.0
	elif kind == "leaf":
		_seal = LEAF_RING
		_seal_r = 112.0
	_paper = _sheet(PAPER, Rect2(Vector2.ZERO, SIZE))
	_paper.show_behind_parent = true
	_wax = _sheet(WAX, Rect2(_seal - Vector2.ONE * _seal_r * 1.25, Vector2.ONE * _seal_r * 2.5))
	(_wax.material as ShaderMaterial).set_shader_parameter("tint", wax_of(tint))
	_over = Control.new()
	_over.size = SIZE
	_over.draw.connect(_paint_over)
	add_child(_over)
	draw.connect(_paint)


## The school's colour as wax: deep enough for the light to model it, never pale.
static func wax_of(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * 1.05, 0.0, 0.92), clampf(c.v * 0.72, 0.36, 0.66))


func _sheet(code: String, at: Rect2) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = at.position
	rect.size = at.size
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	rect.material = mat
	add_child(rect)
	return rect


func show_age(t: float) -> void:
	age = t
	var born := _k("wax", 0.42)
	_wax.visible = born > 0.0
	var mat := _wax.material as ShaderMaterial
	var hit := age - float(times.press)
	mat.set_shader_parameter("spread", (0.18 + 0.66 * (1.0 - pow(1.0 - born, 2.2))) if hit < 0.0 else 0.84 + 0.16 * (1.0 - exp(-hit * 26.0)))
	mat.set_shader_parameter("pressed", 1.0 if hit >= 0.0 else 0.0)
	mat.set_shader_parameter("heat", 0.75 if hit < 0.0 else 0.6 * exp(-hit * 2.4))
	queue_redraw()
	_over.queue_redraw()


func _k(key: String, span: float) -> float:
	return clampf((age - float(times[key])) / maxf(0.001, span), 0.0, 1.0)


func _paint() -> void:
	on_screen.clear()
	_frame()
	if kind == "leaf":
		_ring()
	elif plate.is_empty():
		_answer()
	else:
		_drawing()
	_words()


func _frame() -> void:
	var c := Color(FADED, 0.75)
	var r := Rect2(Vector2.ZERO, SIZE).grow(-30)
	if kind in ["boss", "leaf"]:
		# Gilt: a warm band with a lit and a shaded side.
		for band: Array in [[3.0, BRASS, 5.0], [4.6, Color("f3d58d"), 1.2], [0.8, Color("6e4a1c"), 1.2]]:
			draw_rect(r.grow(float(band[0])), band[1], false, float(band[2]))
	draw_rect(r, c, false, 1.3)
	draw_rect(r.grow(-6), Color(c, 0.45), false, 0.9)
	for sx: float in [0.0, 1.0]:
		for sy: float in [0.0, 1.0]:
			var p := r.position + r.size * Vector2(sx, sy)
			var way := Vector2(1.0 - 2.0 * sx, 1.0 - 2.0 * sy)
			draw_colored_polygon([p + way * 3.0, p + way * Vector2(26, 3), p + way * Vector2(3, 26)], Color(c, 0.5))
			_star(p + way * 17.0, 6.0, RUST)
	_star(Vector2(300, 30), 9.0, RUST)


func _star(p: Vector2, r: float, c: Color, on: CanvasItem = self) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(p + Vector2.UP.rotated(i * PI / 4.0) * (r if i % 2 == 0 else r * 0.34))
	on.draw_colored_polygon(points, c)


func _drawing() -> void:
	if plate.is_empty():
		return
	var span: Vector2 = plate.size
	var k := minf(PLATE.size.x / span.x, PLATE.size.y / span.y)
	var mid := PLATE.get_center()
	if _wash == null:
		_wash = ImageTexture.create_from_image(plate.wash)
		for stroke: Dictionary in plate.strokes:
			_total += _cost(stroke)
	var done := _k("ink", float(times.ink_s)) * share
	# A soft ground under the feet, then the wash, both after the outline stands.
	var wet := smoothstep(0.35, 1.0, done)
	if wet > 0.0 and share >= 1.0:
		draw_texture_rect(_wash, Rect2(mid - span * k * 0.5, span * k), false, Color(1, 1, 1, wet))
	var budget := _total * (done * done * (3.0 - 2.0 * done) if done < 1.0 else 1.0)
	var weight := k / 400.0
	var nib := Vector2.INF
	draw_set_transform(mid, 0.0, Vector2.ONE)
	for stroke: Dictionary in plate.strokes:
		var cost := _cost(stroke)
		if budget <= 0.0:
			break
		var path: PackedVector2Array = stroke.line
		var part := path if budget >= cost else path.slice(0, maxi(2, int(path.size() * budget / cost)))
		var out: PackedVector2Array = []
		for p in part:
			out.append(p * k)
		if budget < cost:
			nib = out[out.size() - 1]
		draw_polyline(out, Color(INK, 0.94 if int(stroke.layer) < 2 else 0.7), float(stroke.width) * weight * 1.5, true)
		budget -= cost
	if nib.is_finite() and done < 1.0:
		# (a page left unfinished keeps the blot where the pen was lifted)
		var blot := 3.6 + 4.5 * clampf((age - float(times.ink) - float(times.ink_s)) / 0.3, 0.0, 1.0)
		draw_circle(nib, blot, INK)
		if blot > 4.0:
			for i in 5:
				draw_circle(nib + Vector2.from_angle(i * 2.4 + 0.6) * (blot + 3.0 + i * 1.6), 2.6 - i * 0.35, INK)
		draw_circle(nib + Vector2(-1, -1.2), 1.1, Color(1, 1, 1, 0.75))
	draw_set_transform(Vector2.ZERO)


## A room with no creature: the glyphs that answered it, in one broad brush stroke each.
func _answer() -> void:
	var done := _k("ink", float(times.ink_s)) * share
	var mid := PLATE.get_center()
	draw_circle(mid, 150.0, Color(FADED, 0.10 * minf(1.0, done * 2.0)))
	for ring: Array in [[168.0, 1.6], [158.0, 0.9]]:
		draw_arc(mid, float(ring[0]), -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, done * 1.6), 120, Color(FADED, 0.8), float(ring[1]), true)
	for i in 24:
		if done * 1.6 > float(i) / 24.0:
			var way := Vector2.UP.rotated(TAU * i / 24.0)
			draw_line(mid + way * 168.0, mid + way * (180.0 if i % 6 == 0 else 174.0), Color(RUST if i % 6 == 0 else FADED, 0.85), 1.6, true)
	var wide := 218.0 if marks.size() < 2 else 132.0
	for i in marks.size():
		var at := mid + Vector2((i - (marks.size() - 1) * 0.5) * 152.0, 0)
		var line := _fitted(marks[i].path, at, wide)
		var part := clampf(done * marks.size() - i, 0.0, 1.0)
		var n := int(line.size() * part)
		if n < 2:
			continue
		var tone := (marks[i].color as Color)
		draw_polyline(line.slice(0, n), Color(tone.r, tone.g, tone.b, 0.20), 30.0, true)
		for k in range(1, n):
			var f := float(k) / line.size()
			var press := 6.0 + 6.0 * sin(f * PI) + 2.4 * sin(f * 17.0 + i)
			draw_line(line[k-1], line[k], INK, press, true)
			draw_circle(line[k], press * 0.5, INK)
		draw_circle(line[0], 7.5, RUST)
	if marks.is_empty() and done > 0.0:
		_star(mid, 104.0 * done, INK)
		_star(mid, 52.0 * done, RUST)


func _fitted(path: PackedVector2Array, at: Vector2, span: float) -> PackedVector2Array:
	var box := Rect2(path[0], Vector2.ZERO)
	for q in path:
		box = box.expand(q)
	var k := span / maxf(0.01, maxf(box.size.x, box.size.y))
	var out: PackedVector2Array = []
	for q in path:
		out.append(at + (q - box.get_center()) * k)
	return out


## A chapter's leaf: one star for each of its rooms on the ring round the seal, and the trail that leaves the page.
func _ring() -> void:
	var done := _k("ink", float(times.ink_s))
	var r := 168.0
	draw_arc(LEAF_RING, r, -PI * 0.5, -PI * 0.5 + TAU * done, 140, Color(BRASS, 0.9), 2.2, true)
	draw_arc(LEAF_RING, r - 9.0, -PI * 0.5, -PI * 0.5 + TAU * done, 140, Color(FADED, 0.7), 1.0, true)
	for i in rooms:
		var k := clampf(done * (rooms + 1) - i, 0.0, 1.0)
		if k <= 0.0:
			continue
		var p := LEAF_RING + Vector2.UP.rotated(TAU * i / rooms) * r
		draw_circle(p, 16.0 * k, Color("ecd9ae"))
		_star(p, 17.0 * k, INK)
		_star(p, 9.0 * k, BRASS)
	var go := _k("facts", 0.6)
	if next == "" or go <= 0.0:
		return
	var from := Vector2(70, 742)
	var n := 13
	for i in n:
		if go * n < i:
			break
		var p := from + Vector2(i * 11.0, -sin(i * 0.52) * 24.0 - i * 2.2)
		draw_set_transform(p, -0.2 - cos(i * 0.52) * 0.6)
		draw_rect(Rect2(-3.4, -1.3, 6.8, 2.6), RUST)
		draw_set_transform(Vector2.ZERO)
	if go > 0.8:
		_star(Vector2(230, 706), 13.0 * (go - 0.8) * 5.0, RUST)


## Outline and edges take the pen's time; hatching is quick work.
func _cost(stroke: Dictionary) -> float:
	return (stroke.line as PackedVector2Array).size() * [1.0, 0.8, 0.35, 0.16, 0.12][int(stroke.layer)] + 1.0


func _words() -> void:
	var face := HubFonts.face(true)
	var plain := HubFonts.face(false)
	var a := _k("name", 0.35)
	if a > 0.0 and title != "":
		_fit(face, title, NAME_BOX, 45, 30, INK, a, HORIZONTAL_ALIGNMENT_CENTER)
		var half := 150.0 * a
		draw_line(Vector2(300 - half, 119), Vector2(300 + half, 119), Color(RUST, 0.8 * a), 1.4, true)
		_star(Vector2(300, 119), 7.0 * a, RUST)
	a = _k("line", 0.3)
	if a > 0.0 and line != "":
		_fit(plain, line, LINE_BOX if kind != "leaf" else STORY_BOX, 30, 22, INK, a, HORIZONTAL_ALIGNMENT_CENTER)
	if kind == "leaf":
		a = _k("facts", 0.4)
		if a > 0.0 and next != "":
			_fit(face, next, NEXT_BOX, 31, 21, RUST, a, HORIZONTAL_ALIGNMENT_LEFT)
		return
	if kind == "begun":
		# The place kept for the seal.
		for i in 26:
			draw_arc(_seal, _seal_r * 0.86, TAU * i / 26.0, TAU * (i + 0.55) / 26.0, 4, Color(FADED, 0.75 * a), 1.8, true)
	var y := 602.0
	var wide := 268.0 if kind != "boss" else 246.0
	for i in facts.size():
		a = clampf((age - float(times.facts) - i * 0.12) / 0.25, 0.0, 1.0)
		if a <= 0.0:
			break
		if i == 0:
			draw_line(Vector2(76, 592), Vector2(76 + (wide + 48.0) * a, 592), Color(FADED, 0.8), 1.2, true)
		_icon(String(facts[i].icon), Vector2(94, y + 27), a, facts[i].get("path", PackedVector2Array()))
		_fit(plain, String(facts[i].text), Rect2(124, y + 2, wide, 50), 25, 19, INK, a, HORIZONTAL_ALIGNMENT_LEFT)
		y += 54.0


## The largest size at which a line stands whole in its box, on as many rows as the box has room for.
static func size_in(font: Font, text: String, box: Rect2, big: int, least: int) -> int:
	var px := HubFonts.size_for(big)
	while px > least and not _whole(font, text, box, px):
		px -= 1
	# A little smaller on one row is better than one word left over on a second.
	# (not on the chapter's leaf: its story has room for two)
	for small in range(px, maxi(least, int(px * 0.84)) - 1, -1) if box.size.y < 100.0 else []:
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x <= box.size.x:
			return small
	return px


static func fits(font: Font, text: String, box: Rect2, big: int, least: int) -> bool:
	return _whole(font, text, box, size_in(font, text, box, big, least))


static func _whole(font: Font, text: String, box: Rect2, px: int) -> bool:
	var used := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, box.size.x, px, -1, FLAGS)
	# (a word wider than the box would be broken inside)
	for word in text.split(" "):
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > box.size.x:
			return Loc.code() in ["zh_CN", "zh_TW", "ja", "th"] and used.y <= box.size.y
	return used.y <= box.size.y and used.x <= box.size.x + 1.0


func _fit(font: Font, text: String, box: Rect2, big: int, least: int, c: Color, a: float, align: HorizontalAlignment) -> void:
	on_screen.append(text)
	var px := size_in(font, text, box, big, least)
	var used := font.get_multiline_string_size(text, align, box.size.x, px, -1, FLAGS)
	var y := box.position.y + (box.size.y - used.y) * 0.5 + font.get_ascent(px)
	draw_multiline_string(font, Vector2(box.position.x, y), text, align, box.size.x, px, -1, Color(c, a), FLAGS)


func _icon(kind: String, p: Vector2, a: float, path: PackedVector2Array) -> void:
	var c := Color(RUST, a)
	match kind:
		"time":
			for s: float in [-1.0, 1.0]:
				draw_line(p + Vector2(-9, 13 * s), p + Vector2(9, 13 * s), c, 2.6, true)
				draw_polyline([p + Vector2(-7, 12 * s), p + Vector2(-6, 6 * s), p, p + Vector2(6, 6 * s), p + Vector2(7, 12 * s)], c, 1.7, true)
			draw_colored_polygon([p + Vector2(-6, 11), p + Vector2(6, 11), p + Vector2(0, 4)], c)
		"spell":
			if path.size() > 1:
				var box := Rect2(path[0], Vector2.ZERO)
				for q in path:
					box = box.expand(q)
				var k := 28.0 / maxf(0.01, maxf(box.size.x, box.size.y))
				var out: PackedVector2Array = []
				for q in path:
					out.append(p + (q - box.get_center()) * k)
				draw_polyline(out, c, 2.6, true)
				draw_circle(out[0], 3.2, c)
		"whole":
			draw_polyline([p + Vector2(0, -14), p + Vector2(11, -9), p + Vector2(10, 4), p + Vector2(0, 14), p + Vector2(-10, 4), p + Vector2(-11, -9), p + Vector2(0, -14)], c, 2.1, true)
			draw_polyline([p + Vector2(-5, -1), p + Vector2(-1, 4), p + Vector2(6, -5)], c, 2.4, true)
		"first":
			_star(p, 14.0, c)
			draw_circle(p, 2.4, Color("efdcb0", a))


## Over the wax: the sign pressed into it, and the brass die on its way down and up again.
func _paint_over() -> void:
	var hit := age - float(times.press)
	if hit >= 0.0 and (kind == "leaf" or sigil.size() > 1):
		# Pressed in: a lit lower lip, a dark upper one, and the shaded floor between them.
		var wax := wax_of(tint)
		var out := _fitted(sigil, _seal, _seal_r * 0.92) if kind != "leaf" else PackedVector2Array()
		for step: Array in [[Vector2(1.7, 2.0), wax.lightened(0.42), 6.0], [Vector2(-1.3, -1.6), wax.darkened(0.66), 6.0], [Vector2.ZERO, wax.darkened(0.36), 5.2]]:
			_over.draw_set_transform(step[0] if kind != "leaf" else _seal + step[0], 0.0, Vector2.ONE if kind != "leaf" else Vector2.ONE * _seal_r / 122.0)
			if kind == "leaf":
				AwardInk._emblem(_over, Vector2.ZERO, emblem, step[1], step[1], wax.darkened(0.08))
			else:
				_over.draw_polyline(out, step[1], step[2], true)
		_over.draw_set_transform(Vector2.ZERO)
	# The die: seen from above, larger while it is nearer the eye.
	var down := clampf((hit + 0.2) / 0.2, 0.0, 1.0)
	var up := clampf((hit - 0.10) / 0.24, 0.0, 1.0)
	if kind != "begun" and down > 0.0 and up < 1.0:
		var lift := 1.0 - down * down + up * up
		var r := _seal_r * (0.74 + 0.8 * lift)
		var p := _seal + Vector2(26, -74) * lift
		var a := (down if hit < 0.0 else 1.0 - up)
		_over.draw_circle(_seal + Vector2(10, 16) * lift, r * (1.0 + 0.12 * lift), Color(0.08, 0.04, 0.02, 0.42 * a))
		for ring: Array in [[1.0, "5b3a19"], [0.94, "c2914a"], [0.82, "8d6229"], [0.78, "d9ac61"], [0.5, "7a5220"], [0.45, "b98a45"]]:
			_over.draw_circle(p, r * float(ring[0]), Color(ring[1], a))
		_over.draw_arc(p, r * 0.88, PI * 1.02, PI * 1.62, 24, Color(1, 0.95, 0.8, 0.8 * a), 3.0, true)
		_star(p, r * 0.36, Color("f6dda6", a), _over)
	# What the blow throws out.
	if hit >= 0.0 and hit < 0.75:
		for i in 26:
			var way := Vector2.from_angle(i * 2.39996 + 0.4)
			var far := (0.55 + 0.45 * fposmod(i * 0.618, 1.0))
			var fly := 1.0 - pow(1.0 - hit / 0.75, 2.4)
			var p := _seal + way * (_seal_r * 0.95 + 120.0 * far * fly) + Vector2(0, 60.0 * hit * hit)
			var r := 7.5 * far * (1.0 - hit / 0.75)
			_over.draw_set_transform(p, way.angle())
			_over.draw_colored_polygon([Vector2(r * 1.9, 0), Vector2(0, r * 0.6), Vector2(-r * 1.9, 0), Vector2(0, -r * 0.6)], tint.lightened(0.25 + 0.4 * (i % 2)))
		_over.draw_set_transform(Vector2.ZERO)
