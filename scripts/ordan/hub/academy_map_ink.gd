extends RefCounted
## The pen of the academy map: the parchment, the plan from the measured floor (data/hub_walk.json), a drawing for each
## landmark and the icons. It only paints; academy_map.gd says what and where. The sheet has the look of the pages that end
## a won room: the same paper, inks and small stars.
const INK := Color("2b1a12")
const RUST := Color("8a3b22")
const FADED := Color("8d6d47")
const BRASS := Color("b98a45")
const PAGE := Color("f2e2ba")
const WALL := Color("ecd8a8")
const SLATE := Color("7f8a8b")
const WOOD := Color("b58a58")
const GOLD := Color("f0a21c")
const LEAF := Color("55703c")
const SPECK := 14                   # solid patches of fewer cells (benches, lamps) stay off the plan
const PAD := 8
const TOWER_R := 5.6                # to the outside of a tower's wall (m)
const PAPER := """
shader_type canvas_item;
uniform vec2 size = vec2(1060.0,754.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3,289.1))) * 45758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x), mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x), f.y);
}
float fbm(vec2 p) { return n(p)*0.5 + n(p*2.1+7.0)*0.27 + n(p*4.3+3.0)*0.15 + n(p*9.1)*0.08; }
void fragment() {
	vec2 p = UV*size;
	float tear = 7.0*fbm(p*0.035) + 3.0*n(p*0.21);
	vec2 q = min(p, size-p);
	float edge = min(q.x,q.y) - tear;
	float corner = length(max(vec2(26.0)-q, 0.0)) - 22.0;
	edge = min(edge, -corner*0.9+2.0);
	float cloud = fbm(p*0.011+vec2(3.0,9.0));
	float fibre = n(vec2(p.x*0.9,p.y*0.07))*0.5 + n(vec2(p.x*0.06,p.y*0.8)+5.0)*0.5;
	vec3 c = mix(vec3(0.905,0.822,0.640), vec3(0.965,0.905,0.755), smoothstep(0.25,0.75,cloud));
	c *= 0.955 + 0.09*fibre;
	float burn = smoothstep(58.0,0.0,edge + 14.0*(fbm(p*0.03+4.0)-0.5));
	c = mix(c, vec3(0.62,0.43,0.24), burn*0.62);
	c = mix(c, vec3(0.30,0.17,0.09), smoothstep(6.0,0.0,edge)*0.8);
	float fold = smoothstep(3.0,0.0,abs(p.x-size.x*0.5+1.4*sin(p.y*0.02)));
	c *= 1.0 - 0.06*fold; c += 0.03*smoothstep(3.0,0.0,abs(p.x-size.x*0.5-3.0));
	COLOR = vec4(c, smoothstep(0.0,1.6,edge));
}
"""
## Red is solid, green the height of the floor (steps are ruled across a slope).
const PLAN := """
shader_type canvas_item;
uniform sampler2D plan : filter_linear, repeat_disable;
uniform vec2 cells = vec2(166.0,234.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3,289.1))) * 45758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x), mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x), f.y);
}
void fragment() {
	vec2 p = UV*cells;
	vec2 at = (p + (vec2(n(p*0.45), n(p*0.45+19.0))-0.5)*0.9)/cells;
	vec2 px = 0.6/cells;
	vec2 t = (texture(plan,at+px).rg + texture(plan,at-px).rg + texture(plan,at+vec2(px.x,-px.y)).rg + texture(plan,at+vec2(-px.x,px.y)).rg)*0.25;
	float line = smoothstep(0.46,0.16,abs(t.r-0.5));
	float solid = smoothstep(0.45,0.65,t.r);
	float hatch = smoothstep(0.30,0.12,abs(fract((p.x+p.y)*0.42 + 0.25*n(p*0.2))-0.5)) * (0.5+0.5*n(p*0.35));
	float slope = smoothstep(0.004,0.02,abs(texture(plan,at+vec2(0.0,1.2/cells.y)).g - texture(plan,at-vec2(0.0,1.2/cells.y)).g));
	float step_line = slope*(1.0-solid)*smoothstep(0.28,0.10,abs(fract(p.y*0.5)-0.5));
	float a = max(max(line*0.86, solid*(0.16+0.24*hatch)), step_line*0.6);
	vec2 q = min(UV,1.0-UV)*cells;
	COLOR = vec4(mix(vec3(0.42,0.29,0.18), vec3(0.17,0.10,0.07), line), a*smoothstep(0.5,2.0,min(q.x,q.y)));
}
"""
static var _plan: ImageTexture

var on: CanvasItem                  # what is painted on
var at := Vector2.ZERO              # the foot of the landmark


## The measured floor as a small picture, north up. Made once. It has PAD more columns in the east: the floor is measured
## only as far as the ward, and the Tower of the Arcane stands on its line.
static func plan(rows: PackedStringArray, origin: Vector2, cell: float) -> ImageTexture:
	if _plan != null:
		return _plan
	var w := rows[0].length()
	var h := rows.size()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var img := Image.create_empty(w + PAD, h, false, Image.FORMAT_RG8)
	for spec: Array in AcademyHub.TOWERS:
		for y in h:
			for x in range(w, w + PAD):
				if (origin + Vector2(x, y) * cell).distance_to(spec[1]) < TOWER_R:
					img.set_pixel(x, h - 1 - y, Color(1, 0, 0))
	for y in h:
		for x in w:
			var c := rows[y].unicode_at(x)
			if c != 35:
				img.set_pixel(x, h - 1 - y, Color(0, float(c - 97) / 12.0, 0))
			elif seen[y * w + x] == 0:
				var patch: Array[Vector2i] = [Vector2i(x, y)]
				seen[y * w + x] = 1
				var i := 0
				while i < patch.size():
					for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						var q := patch[i] + d
						if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and seen[q.y * w + q.x] == 0 and rows[q.y].unicode_at(q.x) == 35:
							seen[q.y * w + q.x] = 1
							patch.append(q)
					i += 1
				if patch.size() >= SPECK:
					for q in patch:
						img.set_pixel(q.x, h - 1 - q.y, Color(1, 0, 0))
	_plan = ImageTexture.create_from_image(img)
	return _plan


static func sheet(code: String, r: Rect2) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = r.position
	rect.size = r.size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	rect.material = mat
	return rect


# ------------------------------------------------------------------------------------------------ strokes

var fade := 1.0                     # the icons alone can be drawn half there (hub_signs.gd)


func shape(points: Array, fill: Color, width := 1.7) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(at + p)
	on.draw_colored_polygon(out, fill)
	out.append(out[0])
	on.draw_polyline(out, INK, width, true)


func box(x: float, y: float, w: float, h: float, fill: Color, width := 1.7) -> void:
	shape([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)], fill, width)


func stroke(points: Array, c := INK, width := 1.6) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(at + p)
	on.draw_polyline(out, c, width, true)


func dot(p: Vector2, r: float, c: Color, rim := 0.0) -> void:
	on.draw_circle(at + p, r, c, true, -1.0, true)
	if rim > 0.0:
		on.draw_arc(at + p, r, 0, TAU, 28, INK, rim, true)


## An arched opening standing on y.
func arch(x: float, y: float, w: float, h: float, fill: Color, width := 1.4) -> void:
	var pts := [Vector2(x - w * 0.5, y)]
	for i in 9:
		pts.append(Vector2(x, y - h + w * 0.5) + Vector2.from_angle(PI + PI * i / 8.0) * w * 0.5)
	pts.append(Vector2(x + w * 0.5, y))
	shape(pts, fill, width)


func star(p: Vector2, r: float, c: Color, rim := false) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(at + p + Vector2.UP.rotated(i * PI / 5.0) * (r if i % 2 == 0 else r * 0.45))
	on.draw_colored_polygon(pts, c)
	if rim:
		pts.append(pts[0])
		on.draw_polyline(pts, INK, 1.6, true)


## The one mark of the next task: on the compass, over the one who waits, and on the map.
func goal(p: Vector2, r: float, a := 1.0) -> void:
	var pts := PackedVector2Array()
	for way: Vector2 in [Vector2.UP, Vector2(0.72, 0), Vector2.DOWN, Vector2(-0.72, 0), Vector2.UP]:
		pts.append(at + p + way * r)
	on.draw_colored_polygon(pts.slice(0, 4), Color(Color("ffb02e"), a))
	on.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2]]), Color(Color("ffd884"), a))
	on.draw_polyline(pts, Color(0.1, 0.06, 0.03, a), 2.0, true)


func spark(p: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(at + p + Vector2.UP.rotated(i * PI / 4.0) * (r if i % 2 == 0 else r * 0.34))
	on.draw_colored_polygon(pts, c)


func shade(x: float, y: float, w: float, h: float) -> void:
	var n := int(h / 4.0)
	for i in n:
		stroke([Vector2(x, y + 3.0 + i * 4.0), Vector2(x + w, y + 1.0 + i * 4.0)], Color(INK, 0.32), 1.0)


# ------------------------------------------------------------------------------------------------ landmarks (feet at `at`)

## How far each drawing reaches from its foot: what the mouse can hit.
const REACH := {"court": Rect2(-24, -24, 48, 48), "hall": Rect2(-44, -58, 88, 58), "duel": Rect2(-25, -45, 50, 45),
	"library": Rect2(-62, -74, 124, 74), "lab": Rect2(-31, -104, 62, 104), "robing": Rect2(-20, -38, 40, 38),
	"wand": Rect2(-46, -64, 92, 64), "yard": Rect2(-52, -58, 104, 58), "stage": Rect2(-36, -34, 72, 34),
	"tower": Rect2(-20, -68, 40, 68)}


func landmark(id: String, foot: Vector2) -> void:
	at = foot
	match id:
		"court": _court()
		"hall": _hall()
		"duel": _duel()
		"library": _library()
		"lab": _lab()
		"robing": _robing()
		"wand": _wand()
		"yard": _yard()
		"stage": _stage()
		_: _tower(id.trim_prefix("tower_"))


## The compass laid in the middle of the court.
func _court() -> void:
	dot(Vector2.ZERO, 22, Color(PAGE, 0.9), 1.6)
	on.draw_arc(at, 17.5, 0, TAU, 32, Color(INK, 0.6), 1.0, true)
	for i in 4:
		var d := Vector2.UP.rotated(i * PI * 0.5 + PI * 0.25)
		shape([d * 14.0, d.orthogonal() * 3.4, -d.orthogonal() * 3.4], FADED, 0.9)
	for i in 4:
		var d := Vector2.UP.rotated(i * PI * 0.5)
		shape([d * 21.0, d.orthogonal() * 4.6, Vector2.ZERO], RUST, 1.0)
		shape([d * 21.0, -d.orthogonal() * 4.6, Vector2.ZERO], PAGE, 1.0)


func _hall() -> void:
	for x: float in [-43.0, 33.0]:
		box(x, -42, 10, 42, WALL)
		shape([Vector2(x - 1.5, -42), Vector2(x + 5, -56), Vector2(x + 11.5, -42)], SLATE)
	box(-33, -34, 66, 34, WALL)
	shape([Vector2(-37, -33), Vector2(0, -58), Vector2(37, -33)], SLATE)
	shade(16, -32, 16, 32)
	dot(Vector2(0, -41), 6.5, PAGE, 1.4)
	spark(Vector2(0, -41), 6, RUST)
	arch(0, 0, 18, 24, Color("6b4a2f"))
	stroke([Vector2(0, 0), Vector2(0, -23)], INK, 1.2)
	for x: float in [-22.0, 22.0]:
		arch(x, -8, 8, 17, Color("e8b75a"))


## The arch the two wands are crossed over.
func _duel() -> void:
	box(-24, -31, 9, 31, WALL)
	box(15, -31, 9, 31, WALL)
	var outer := []
	for i in 13:
		outer.append(Vector2(0, -28) + Vector2.from_angle(PI + PI * i / 12.0) * 24.0 * Vector2(1, 0.7))
	for i in 13:
		outer.append(Vector2(0, -28) + Vector2.from_angle(TAU - PI * i / 12.0) * 15.0 * Vector2(1, 0.7))
	shape(outer, WALL)
	for s: float in [-1.0, 1.0]:
		stroke([Vector2(-12 * s, -1), Vector2(10 * s, -25)], INK, 4.4)
		stroke([Vector2(-12 * s, -1), Vector2(10 * s, -25)], WOOD, 2.0)
		spark(Vector2(11 * s, -27), 6.5, RUST if s > 0.0 else Color("3f6d8c"))


func _library() -> void:
	shape([Vector2(-60, -34), Vector2(-46, -58), Vector2(30, -58), Vector2(44, -34)], SLATE)
	for i in 3:
		stroke([Vector2(-56 + i * 4.6, -40 - i * 6), Vector2(36 - i * 2.6, -40 - i * 6)], Color(INK, 0.4), 1.0)
	box(-58, -34, 78, 34, WALL)
	for i in 4:
		arch(-47 + i * 18, -7, 10, 20, Color("e8b75a"))
	box(20, -36, 40, 36, WALL)
	shape([Vector2(16, -35), Vector2(40, -62), Vector2(64, -35)], SLATE)
	shade(46, -34, 13, 34)
	arch(40, 0, 14, 21, Color("6b4a2f"))
	# The open book over the door.
	shape([Vector2(40, -40), Vector2(29, -44), Vector2(29, -33), Vector2(40, -29)], PAGE, 1.4)
	shape([Vector2(40, -40), Vector2(51, -44), Vector2(51, -33), Vector2(40, -29)], PAGE, 1.4)
	stroke([Vector2(-60, 0), Vector2(62, 0)], INK, 2.0)


func _lab() -> void:
	box(-24, -58, 48, 58, WALL)
	shade(9, -56, 14, 56)
	shape([Vector2(-30, -57), Vector2(-7, -88), Vector2(7, -88), Vector2(30, -57)], SLATE)
	stroke([Vector2(-21, -68), Vector2(21, -68)], Color(INK, 0.4), 1.0)
	box(-6, -97, 12, 9, Color("d9edf2"))
	shape([Vector2(-9, -96), Vector2(0, -105), Vector2(9, -96)], SLATE)
	for y: float in [-30.0, -46.0]:
		for x: float in [-13.0, 0.0, 13.0]:
			arch(x, y + 8, 6, 11, Color("e8b75a"), 1.1)
	arch(0, 0, 13, 17, Color("6b4a2f"))


## A robe and a hat on a stand.
func _robing() -> void:
	stroke([Vector2(0, 0), Vector2(0, -34)], INK, 2.4)
	stroke([Vector2(-8, 0), Vector2(8, 0)], INK, 2.4)
	shape([Vector2(-6, -24), Vector2(6, -24), Vector2(17, -13), Vector2(11, -10), Vector2(13, -2), Vector2(-13, -2), Vector2(-11, -10), Vector2(-17, -13)], Color("6f4f7d"))
	stroke([Vector2(0, -23), Vector2(0, -3)], BRASS, 1.8)
	shape([Vector2(-11, -26), Vector2(-4, -29), Vector2(3, -40), Vector2(5, -29), Vector2(11, -26)], Color("4d3a63"))


func _wand() -> void:
	box(22, -60, 9, 22, Color("c48a68"))
	box(-34, -30, 68, 30, WALL)
	shape([Vector2(-43, -28), Vector2(-24, -53), Vector2(25, -53), Vector2(43, -28)], Color("a9653f"))
	stroke([Vector2(-34, -38), Vector2(35, -38)], Color(INK, 0.4), 1.0)
	stroke([Vector2(-29, -45), Vector2(30, -45)], Color(INK, 0.4), 1.0)
	arch(-16, 0, 13, 20, Color("6b4a2f"))
	box(3, -22, 22, 14, Color("e8b75a"))
	stroke([Vector2(14, -22), Vector2(14, -8)], INK, 1.2)
	# The sign: a wand and its spark.
	stroke([Vector2(-42, -4), Vector2(-28, -22)], INK, 4.6)
	stroke([Vector2(-42, -4), Vector2(-28, -22)], WOOD, 2.2)
	spark(Vector2(-27, -25), 8, RUST)


## Two dummies and a cracked wall.
func _yard() -> void:
	shape([Vector2(20, 0), Vector2(20, -25), Vector2(29, -22), Vector2(32, -30), Vector2(41, -17), Vector2(50, -20), Vector2(50, 0)], WALL)
	stroke([Vector2(32, -30), Vector2(29, -18), Vector2(36, -11), Vector2(32, 0)], INK, 1.3)
	stroke([Vector2(20, -12), Vector2(50, -10)], Color(INK, 0.4), 1.0)
	for x: float in [-36.0, -4.0]:
		stroke([Vector2(x, 0), Vector2(x, -44)], INK, 3.4)
		stroke([Vector2(x - 14, -31), Vector2(x + 14, -31)], INK, 5.0)
		stroke([Vector2(x - 13, -31), Vector2(x + 13, -31)], WOOD, 2.4)
		shape([Vector2(x - 7, -34), Vector2(x + 7, -34), Vector2(x + 9, -13), Vector2(x - 9, -13)], Color("d2ab62"))
		dot(Vector2(x, -42), 6.5, Color("d2ab62"), 1.5)
	dot(Vector2(-4, -23), 5.6, PAGE, 1.3)
	dot(Vector2(-4, -23), 2.2, RUST)
	spark(Vector2(12, -40), 9, RUST)


func _stage() -> void:
	box(-34, -7, 68, 7, WOOD)
	box(-30, -32, 60, 25, Color("5b3040"))
	for s: float in [-1.0, 1.0]:
		shape([Vector2(30 * s, -32), Vector2(10 * s, -32), Vector2(17 * s, -20), Vector2(20 * s, -7), Vector2(30 * s, -7)], Color("b04a35"))
	spark(Vector2(0, -17), 7.5, GOLD)


func _tower(family: String) -> void:
	box(-14, -40, 28, 40, WALL)
	shade(4, -38, 9, 38)
	for y: float in [-31.0, -20.0]:
		arch(0, y + 7, 7, 10, Color("e8b75a"), 1.1)
	arch(0, 0, 10, 11, Color("6b4a2f"), 1.2)
	match family:
		"elements":
			box(-17, -47, 34, 8, WALL)
			for i in 4:
				box(-17 + i * 9.0, -54 if i % 2 == 0 else -51, 7, 7 if i % 2 == 0 else 4, WALL, 1.4)
		"forces":
			shape([Vector2(-18, -39), Vector2(0, -67), Vector2(18, -39)], SLATE)
			on.draw_set_transform(at + Vector2(0, -53), 0.0, Vector2(1, 0.34))
			on.draw_arc(Vector2.ZERO, 14.0, 0, TAU, 30, RUST, 2.6, true)
			on.draw_set_transform(Vector2.ZERO)
		"mind":
			box(-17, -45, 34, 6, WALL)
			var dome := []
			for i in 13:
				dome.append(Vector2(0, -45) + Vector2.from_angle(PI + PI * i / 12.0) * Vector2(16, 14))
			shape(dome, SLATE)
			dot(Vector2(0, -61), 2.8, RUST, 1.2)
		"lifedeath":
			shape([Vector2(-18, -39), Vector2(-9, -66), Vector2(0, -45), Vector2(9, -66), Vector2(18, -39)], SLATE)
			dot(Vector2(-9, -67), 2.4, LEAF, 1.0)
			dot(Vector2(9, -67), 2.4, INK, 1.0)
		_:
			box(-17, -44, 34, 5, WALL)
			for x: float in [-11.0, 8.0]:
				box(x, -56, 3, 12, WALL, 1.2)
			shape([Vector2(-15, -56), Vector2(0, -68), Vector2(15, -56)], SLATE)
			shape([Vector2(-5, -46), Vector2(-3, -53), Vector2(3, -53), Vector2(5, -46)], BRASS, 1.2)


# ------------------------------------------------------------------------------------------------ icons and marks

## The kind of a place or an errand, in a small round badge.
func icon(kind: String, p: Vector2, r: float, faint := false) -> void:
	at = p
	dot(Vector2.ZERO, r, Color(PAGE, 0.96 * fade))
	on.draw_arc(p, r, 0, TAU, 28, Color(FADED if faint else INK, 0.9 * fade), 1.5, true)
	var c := Color(FADED if faint else RUST, fade)
	var k := r / 11.0
	match kind:
		"duel":
			for s: float in [-1.0, 1.0]:
				stroke([Vector2(-6 * s, 6) * k, Vector2(5 * s, -5) * k], c, 2.0 * k)
				dot(Vector2(5.6 * s, -5.6) * k, 1.8 * k, c)
		"gear":
			on.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 4) * k, p + Vector2(-3, 1) * k, p + Vector2(1, -8) * k, p + Vector2(4, 1) * k, p + Vector2(7, 4) * k]), c)
			stroke([Vector2(-7.5, 5) * k, Vector2(7.5, 5) * k], c, 2.0 * k)
		"trial":                      # three claw strokes
			for s: float in [-1.0, 0.0, 1.0]:
				on.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 4.4 + 2.6, -7.0 + absf(s)) * k, p + Vector2(s * 4.4 + 1.2, 1.0) * k, p + Vector2(s * 4.4 - 2.6, 7.0 - absf(s)) * k,
					p + Vector2(s * 4.4 - 0.9, -0.6) * k]), c)
		"book":
			stroke([Vector2(0, -4) * k, Vector2(-6.5, -6) * k, Vector2(-6.5, 4) * k, Vector2(0, 6) * k, Vector2(6.5, 4) * k, Vector2(6.5, -6) * k, Vector2(0, -4) * k, Vector2(0, 6) * k], c, 1.8 * k)
		"story":
			spark(Vector2.ZERO, 8.0 * k, c)
		"class":
			on.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6) * k, p + Vector2(8, -2) * k, p + Vector2(0, 2) * k, p + Vector2(-8, -2) * k]), c)
			stroke([Vector2(-4.5, 1) * k, Vector2(-4.5, 5) * k, Vector2(4.5, 5) * k, Vector2(4.5, 1) * k], c, 1.8 * k)
			stroke([Vector2(7, -1.5) * k, Vector2(7, 4) * k], c, 1.3 * k)
		_:
			on.draw_arc(p, 6.4 * k, 0, TAU, 22, c, 1.6 * k, true)
			dot(Vector2.ZERO, 2.6 * k, c)


func tick(p: Vector2, k := 1.0) -> void:
	at = p
	dot(Vector2.ZERO, 6.4 * k, LEAF, 1.1)
	stroke([Vector2(-3, 0) * k, Vector2(-0.8, 2.6) * k, Vector2(3.2, -2.6) * k], Color.WHITE, 1.8 * k)


## Someone who asks or teaches: a small head and shoulders. Faint while their page is not open yet.
func person(p: Vector2, open: bool, k := 1.0) -> void:
	at = p
	var c := Color("355f73") if open else Color(PAGE, 0.75)
	var rim := INK if open else Color(FADED, 0.9)
	var body := PackedVector2Array()
	for i in 9:
		body.append(p + (Vector2(0, 7) + Vector2.from_angle(PI + PI * i / 8.0) * Vector2(7.5, 8)) * k)
	on.draw_colored_polygon(body, c)
	body.append(body[0])
	on.draw_polyline(body, rim, 1.4, true)
	on.draw_circle(p + Vector2(0, -4) * k, 4.4 * k, c, true, -1.0, true)
	on.draw_arc(p + Vector2(0, -4) * k, 4.4 * k, 0, TAU, 20, rim, 1.4, true)


## You are here: the one red mark on the sheet, pointing where the wizard looks.
func arrow(p: Vector2, way: Vector2, k := 1.0) -> void:
	var side := way.orthogonal()
	for pass_: Array in [[1.32, Color("fff6dc")], [1.0, Color("c4281c")]]:
		var s := k * float(pass_[0])
		on.draw_colored_polygon(PackedVector2Array([p + way * 15 * s, p + (side * 10 - way * 10) * s, p - way * 4.5 * s, p - (side * 10 + way * 10) * s]), pass_[1])
	at = Vector2.ZERO
	stroke([p + way * 15 * k, p + (side * 10 - way * 10) * k, p - way * 4.5 * k, p - (side * 10 + way * 10) * k, p + way * 15 * k], INK, 1.5)
