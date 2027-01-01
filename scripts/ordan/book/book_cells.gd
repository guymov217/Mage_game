extends RefCounted
## The spellbook as the game's world is made: of cells. One recipe, `book(unit)`, gives the book for the lectern (a cell is 6 page
## units) and the book for the hand (18); the small things on the page (plates, tabs, the ring) are recipes here as well, and so are
## the signs, `sign_cells`, which ink, ribbons and both books share. tools/bake_book.gd turns the recipes into art/book/.
## Nothing here knows of a screen, a wizard or a save.

const PLUM := Color("43253a")
const COVER := Color("8c4235")
const COVER_DARK := Color("783830")
const COVER_LIGHT := Color("9d503c")
const GOLD := Color("eeb453")
const GOLD_DARK := Color("c58237")
const GOLD_LIGHT := Color("ffdc92")
const PAPER := Color("f6e5bf")
const PAPER_DARK := Color("e9cf9d")
const PAPER_LINE := Color("dcbd88")
const SHEET := Color("c99a68")
const TEAL := Color("2f6f70")
const TEAL_DARK := Color("235558")
const RED := Color("d23b33")
const CREAM := Color("fff0cf")
const THREAD_DARK := Color("e8bd72")

## A box of cells. x to the right, y down the page, z towards the reader.
var size := Vector3i.ZERO
var order := PackedFloat32Array()                  # of a drawn line, by column: where on its way (0 .. 1) the pen passes
var at := PackedInt32Array()                       # 0: nothing, else the colour (rgba32; its alpha is how much cells differ)


func _init(w: int, h: int, d: int) -> void:
	size = Vector3i(w, h, d)
	at.resize(w * h * d)


func put(x: int, y: int, z: int, c: Color, grain := 0.05) -> void:
	if x >= 0 and y >= 0 and z >= 0 and x < size.x and y < size.y and z < size.z:
		c.a = maxf(grain, 0.004)
		at[x + size.x * (y + size.y * z)] = c.to_rgba32()


func clear(x: int, y: int, z: int) -> void:
	if x >= 0 and y >= 0 and z >= 0 and x < size.x and y < size.y and z < size.z:
		at[x + size.x * (y + size.y * z)] = 0


func full(x: int, y: int, z: int) -> bool:
	return x >= 0 and y >= 0 and z >= 0 and x < size.x and y < size.y and z < size.z and at[x + size.x * (y + size.y * z)] != 0


## A block from a to b, the last cell included.
func block(a: Vector3i, b: Vector3i, c: Color, grain := 0.05) -> void:
	for z in range(a.z, b.z + 1):
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				put(x, y, z, c, grain)


## The colour of the highest cell of a column (and the cell itself stays where it is).
func paint(x: int, y: int, c: Color, grain := 0.05) -> void:
	for z in range(size.z - 1, -1, -1):
		if full(x, y, z):
			put(x, y, z, c, grain)
			return


static func chance(x: int, y: int, seed: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


# ------------------------------------------------------------------------------------------------ the book

## How the book is cut for one cell size. In cells: half its width, its height, the boards' thickness, the pages' height over them;
## rim: how much of the board is seen (sides, top, bottom), sheets: the steps of the stack at the fore-edge.
const CUTS := {
	6: {"half": 124, "tall": 141, "board": 3, "page": 9, "rim": 5, "top": 6, "foot": 5, "sheets": 4, "ends": 2, "corner": 15,
		"curve": [4, 5, 6, 6, 7, 7, 7, 8, 8, 8, 8, 8]},
	18: {"half": 41, "tall": 47, "board": 2, "page": 5, "rim": 3, "top": 2, "foot": 2, "sheets": 2, "ends": 1, "corner": 7,
		"curve": [2, 3, 4]},
}


## One half of the open book, its first column at the spine when side is 1 and its last when side is -1. Layer 0 is the outside.
static func half(unit: int, side: int) -> RefCounted:
	var cut: Dictionary = CUTS[unit]
	var w: int = cut.half
	var h: int = cut.tall
	var v: RefCounted = new(w, h, cut.page + 3)
	var X := func(d: int) -> int: return d if side > 0 else w - 1 - d          # (d: cells from the spine)
	# the board
	for y in h:
		for d in w:
			if d > w - 1 and (y < 1 or y > h - 2):
				continue
			var tone := COVER
			var n := chance(d / 3, y / 2, 3)
			if n < 0.20:
				tone = COVER_DARK
			elif n > 0.88:
				tone = COVER_LIGHT
			for z: int in cut.board:
				var edge := d == w - 1 or y == 0 or y == h - 1
				v.put(X.call(d), y, z, PLUM if edge else tone, 0.045)
	# gold set into it: single cells in a row, one cell in from the edge, and a diamond now and then
	var lane := 2 if unit == 6 else 1
	for y in range(lane, h - lane):
		for d in range(3, w - lane):
			var on_side: bool = d == w - 1 - lane
			var on_end: bool = y == lane or y == h - 1 - lane
			if on_side and y % 4 != 0 or on_end and d % 4 != 0:
				v.put(X.call(d), y, cut.board - 1, GOLD if chance(d, y, 9) > 0.25 else GOLD_DARK, 0.05)
	# the outside: a frame of gold cells round a diamond, seen by everybody else
	var mid := Vector2i(w / 2, h / 2)
	var inset := 10 if unit == 6 else 4
	for y in h:
		for d in w:
			var frame := (d == inset or d == w - 1 - inset) and y >= inset and y <= h - 1 - inset or (y == inset or y == h - 1 - inset) and d >= inset and d <= w - 1 - inset
			var far := absi(d - mid.x) + absi(y - mid.y)
			var big := 24 if unit == 6 else 9
			if frame and (d + y) % 4 != 0 or far == big or far == big - 3:
				v.put(X.call(d), y, 0, GOLD_DARK, 0.06)
			elif far < big / 3:
				v.put(X.call(d), y, 0, TEAL if far < big / 3 - 1 else GOLD, 0.05)
	# the sheets, a step further out with every one, and the open leaf on top
	var reach: int = w - cut.rim - cut.sheets
	var top: int = cut.top + cut.ends
	var foot: int = h - 1 - cut.foot - cut.ends
	var page: int = cut.page
	for z in range(cut.board, page):
		var k := page - 1 - z                                     # (0: the open leaf)
		var out := mini(k, cut.sheets)
		var over := mini(k, cut.ends)
		var tone := PAPER if k == 0 else (SHEET if k % 2 == 1 else PAPER_DARK)
		for y in range(top - over, foot + over + 1):
			for d in reach + out:
				if d < cut.curve.size() and z >= cut.curve[d]:
					continue
				v.put(X.call(d), y, z, tone, 0.012)
	# what the years did to it: warmer rims, darker steps down to the spine, a few warmer cells
	for y in range(top, foot + 1):
		for d in reach:
			var n := chance(d / 2, y / 2, 5)
			var tone := PAPER
			var rim := mini(reach - 1 - d, mini(y - top, foot - y))
			if rim == 0 or (rim == 1 and n < 0.45) or (rim == 2 and n < 0.16):
				tone = PAPER_DARK
			elif n > 0.975:
				tone = PAPER.lerp(PAPER_DARK, 0.35)
			if d < cut.curve.size():
				tone = PAPER.lerp(SHEET, [0.75, 0.55, 0.38, 0.30, 0.2, 0.17, 0.14, 0.1, 0.08, 0.06, 0.04, 0.03][d * (12 / cut.curve.size())])
			v.paint(X.call(d), y, tone, 0.012)
	if unit == 6:
		_page_frame(v, X, reach, top, foot)
	# brass over the two outer corners, in three steps
	var arm: int = cut.corner
	for cy: int in [0, 1]:
		for a in range(-1, arm):
			for b in range(-1, arm):
				var far := maxi(a, b)
				var near := mini(a, b)
				var wide := (6 if unit == 6 else 3) - (1 if far > arm * 0.45 else 0) - (1 if far > arm * 0.75 else 0)
				if near >= wide or far < 1 and near < 0:
					continue
				var d := w - 1 - a
				var y := b if cy == 0 else h - 1 - b
				var tone := GOLD if near < wide - 1 else GOLD_DARK
				if near < 1:
					tone = GOLD_DARK if near < 0 else GOLD
				var rise: int = cut.board + (1 if near < wide - 1 else 0)
				for z in range(0, rise + 1):
					v.put(X.call(mini(d, w - 1)), clampi(y, 0, h - 1), z, tone, 0.05)
		# a stud in the corner and one at the end of each arm
		var s := 2 if unit == 6 else 1
		for at_: Vector2i in ([Vector2i(1, 1), Vector2i(arm - 3, 1), Vector2i(1, arm - 3)] if unit == 6 else [Vector2i(0, 0)]):
			for i in s:
				for j in s:
					v.put(X.call(w - 1 - at_.x - i), at_.y + j if cy == 0 else h - 1 - at_.y - j, cut.board + 2, GOLD_LIGHT, 0.02)
	return v


## A quiet line round both leaves together: open towards the spine, with a small stepped knot in its corners.
static func _page_frame(v: RefCounted, X: Callable, reach: int, top: int, foot: int) -> void:
	var a := 13                                                   # (from where the leaf lies flat)
	var b := reach - 5
	var t := top + 3
	var f := foot - 3
	for d in range(a, b - 3):
		v.paint(X.call(d), t, PAPER_LINE, 0.02)
		v.paint(X.call(d), f, PAPER_LINE, 0.02)
	for y in range(t + 4, f - 3):
		v.paint(X.call(b), y, PAPER_LINE, 0.02)
	for c: Array in [[b, -1, t, 1], [b, -1, f, -1]]:
		for p: Vector2i in [Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(2, 3), Vector2i(1, 3)]:
			v.paint(X.call(c[0] + c[1] * p.x), c[2] + c[3] * p.y, PAPER_LINE, 0.02)
		v.paint(X.call(c[0] + c[1]), c[2] + c[3], GOLD_DARK, 0.02)


## The whole open book with its spine, its headbands and the clasp, for the page of the academy.
static func book(unit: int) -> RefCounted:
	var cut: Dictionary = CUTS[unit]
	var w: int = cut.half
	var l := half(unit, -1)
	var r := half(unit, 1)
	var v: RefCounted = new(w * 2 + 6, cut.tall, l.size.z)
	for z in l.size.z:
		for y in l.size.y:
			for x in w:
				v.at[x + v.size.x * (y + v.size.y * z)] = l.at[x + w * (y + l.size.y * z)]
				v.at[x + w + v.size.x * (y + v.size.y * z)] = r.at[x + w * (y + r.size.y * z)]
	for k in range(-5, 5):          # (the headbands: silk sewn over the spine's ends)
		for y: int in [cut.top, cut.top + 1, cut.tall - 1 - cut.foot, cut.tall - 2 - cut.foot]:
			for z in range(cut.board, cut.board + (3 if absi(k) < 4 else 2)):
				v.put(w + k, y, z, RED if posmod(k, 4) < 2 else GOLD_LIGHT, 0.03)
	var m: int = cut.tall / 2
	v.block(Vector3i(w * 2 - 5, m - 7, 0), Vector3i(w * 2 - 1, m + 7, cut.board), GOLD)
	v.block(Vector3i(w * 2 - 6, m - 5, 0), Vector3i(w * 2 - 6, m + 5, cut.board), GOLD_DARK)
	v.block(Vector3i(w * 2 - 1, m - 4, 0), Vector3i(w * 2 + 2, m + 4, cut.board + 1), GOLD)
	v.block(Vector3i(w * 2 + 3, m - 2, 0), Vector3i(w * 2 + 5, m + 2, cut.board), GOLD_DARK)
	v.block(Vector3i(w * 2, m - 2, cut.board + 2), Vector3i(w * 2 + 1, m + 2, cut.board + 2), GOLD_LIGHT)
	for y: int in [m - 6, m + 6]:
		v.put(w * 2 - 3, y, cut.board + 1, GOLD_LIGHT)
	return v


# ------------------------------------------------------------------------------------------------ the small things on the page

## A plate with stepped corners. `line`: a row of cells one cell in from the edge (every `gap`-th is left out).
static func plate(w: int, h: int, d: int, c: Color, edge: Color, line := Color(0, 0, 0, 0), gap := 0, notch := 1, inset := 2) -> RefCounted:
	var v: RefCounted = new(w, h, d + 1)
	for y in h:
		for x in w:
			var ex := mini(x, w - 1 - x)
			var ey := mini(y, h - 1 - y)
			if ex + ey < notch:
				continue
			var tone := edge if ex == 0 or ey == 0 or ex + ey == notch else c
			for z in d:
				v.put(x, y, z, tone, 0.0)
			if line.a > 0.0 and (ex == inset and ey >= inset or ey == inset and ex >= inset) and (gap == 0 or (x + y) % gap != 0):
				v.put(x, y, d - 1, line, 0.0)
	return v


## The ring round the great sign: brass cells in two steps, a lighter mark every thirtieth part, a point to each quarter.
static func ring(radius: int) -> RefCounted:
	var w := radius * 2 + 11
	var v: RefCounted = new(w, w, 5)
	var c := (w - 1) * 0.5
	for y in w:
		for x in w:
			var r := Vector2(x - c, y - c).length()
			if r < radius + 0.5 and r > radius - 3.5:
				var rim := r < radius - 2.5 or r > radius - 0.5
				v.block(Vector3i(x, y, 0), Vector3i(x, y, 1 if rim else 2), GOLD_DARK if rim else GOLD, 0.04)
	for i in [3, 9, 15, 21]:          # (a stud between the quarters)
		var p := (Vector2.from_angle(i * TAU / 24.0) * (radius - 1.5) + Vector2(c, c)).floor()
		for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			v.put(int(p.x) + q.x, int(p.y) + q.y, 3, GOLD_LIGHT, 0.0)
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:          # (a point to each quarter)
		var across := Vector2i(-dir.y, dir.x)
		for k in range(-4, 5):
			var wide := 2 if absi(k) < 2 else (1 if absi(k) < 4 else 0)
			for s in range(-wide, wide + 1):
				var q := Vector2i(int(c), int(c)) + dir * (radius - 1 + k) + across * s
				v.block(Vector3i(q.x, q.y, 0), Vector3i(q.x, q.y, 3), GOLD_LIGHT if s == 0 else GOLD, 0.03)
	return v


## The ring's face: a flat disc, white, to be tinted.
static func disc(radius: int) -> RefCounted:
	var w := radius * 2 + 1
	var v: RefCounted = new(w, w, 1)
	for y in w:
		for x in w:
			if Vector2(x - radius, y - radius).length() < radius + 0.4:
				v.put(x, y, 0, Color.WHITE, 0.02)
	return v


## A stitched slit in the fore-edge, for a ribbon: cloth with light stitches round a dark gap.
static func slit(tall: int) -> RefCounted:
	var v: RefCounted = new(5, tall, 3)
	for y in tall:
		for x in 5:
			if (x == 0 or x == 4) and (y == 0 or y == tall - 1):
				continue
			if x == 2 and y > 1 and y < tall - 2:
				v.put(x, y, 0, Color("1d1018"), 0.0)
				continue
			var stitch := (x == 1 or x == 3) and y % 3 == 1
			v.block(Vector3i(x, y, 0), Vector3i(x, y, 1), GOLD_LIGHT if stitch else COVER, 0.05)
	return v


## The table the book lies on: planks.
static func desk(w: int, h: int) -> RefCounted:
	var v: RefCounted = new(w, h, 2)
	var wood := [Color("4b3040"), Color("52343f"), Color("452c3d"), Color("573a40")]
	for y in h:
		var plank := y / 17
		var gap := y % 17 == 0
		for x in w:
			var joint := (x + plank * 97) % 150 == 0
			v.put(x, y, 0, Color("241826"), 0.03)
			if not gap and not joint:
				var tone: Color = wood[(plank * 7 + (x + plank * 97) / 150) % 4]
				if chance(x / 9, y, 21) < 0.12:
					tone = tone.darkened(0.10)
				v.put(x, y, 1, tone, 0.05)
	return v


# ------------------------------------------------------------------------------------------------ signs

## The cells a line passes when it is drawn `most` cells long on its longer side and `wide` cells thick.
## {cells: Array[Vector2i], order: along the line 0..1, size: Vector2i, path: the corners' cells}
static func sign_cells(points: PackedVector2Array, most: int, wide := 1) -> Dictionary:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	var k := (most - wide) / maxf(0.0001, maxf(box.size.x, box.size.y))
	var whole := (box.size * k).round()          # (both sides end on a whole cell, so that what is even stays even)
	var fit := Vector2(whole.x / maxf(0.0001, box.size.x), whole.y / maxf(0.0001, box.size.y))
	if box.size.x < 0.001 or box.size.y < 0.001:
		fit = Vector2(k, k)
	var line := PackedVector2Array()
	for p in points:
		line.append((p - box.position) * fit)
	return line_cells(line, wide, whole * 0.5, 0.42 if most > 14 else 0.62)


## mid: what halves are rounded away from, so that the two slopes of an M come out alike.
static func line_cells(line: PackedVector2Array, wide := 1, mid := Vector2.ZERO, fit := 0.42) -> Dictionary:
	var corners: Array[Vector2i] = []
	for p in _corners(line, fit):
		var c := _cell(p, mid)
		if not corners.is_empty():          # (what is all but level or upright is meant to be)
			var run := (c - corners[-1]).abs()
			if run.x == 1 and run.y > 6:
				c.x = corners[-1].x
			elif run.y == 1 and run.x > 6:
				c.y = corners[-1].y
		if corners.is_empty() or c != corners[-1]:
			corners.append(c)
	var walk: Array[Vector2i] = [corners[0]]
	for i in range(1, corners.size()):
		walk.append_array(_straight(corners[i - 1], corners[i], mid))
	# no elbows: a cell between two that touch at their corners is left out
	var i := 1
	while i < walk.size() - 1:
		var d := (walk[i + 1] - walk[i - 1]).abs()
		if d == Vector2i.ONE and walk[i] not in corners:
			walk.remove_at(i)
		else:
			i += 1
	var seen := {}
	var stamp: Array = {1: [Vector2i.ZERO], 2: [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
		3: [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]}[wide]
	for j in walk.size():
		for s: Vector2i in stamp:
			if not seen.has(walk[j] + s):
				seen[walk[j] + s] = j / maxf(1.0, walk.size() - 1.0)
	var cells: Array[Vector2i] = []
	cells.assign(seen.keys())
	var end := Vector2i.ZERO
	for c in cells:
		end = end.max(c)
	return {"cells": cells, "order": PackedFloat32Array(seen.values()), "size": end + Vector2i.ONE, "path": corners}


## The ink of one drawing as one layer of cells. points: as drawn, y down. opts: bead (the red start), way (a Vector2: the ending flies
## there, red barbs), shaft (so many cells of red line on from its end, for an ending that is not in the drawing).
static func ink(points: PackedVector2Array, most: int, wide: int, colour: Color, opts := {}) -> RefCounted:
	var s := sign_cells(points, most, wide)
	var red := {}
	var path: Array[Vector2i] = s.path
	var mid := Vector2i.ONE * (wide / 2)
	if opts.has("way"):
		var way := Vector2.from_angle(roundf((opts.way as Vector2).angle() / (PI / 4.0)) * PI / 4.0)          # (an even arrow: eight ways)
		var tip := Vector2(path[-1])
		var thin := maxi(1, wide - 1) if wide > 2 else wide
		if thin < wide:
			tip += Vector2(0.5, 0.5)
		if opts.get("shaft", 0) > 0:
			var from := tip + way * (wide + 0.5)
			tip += way * (float(opts.shaft) + wide + 0.5)
			for c: Vector2i in line_cells_at(PackedVector2Array([from, tip]), thin):
				red[c] = true
		var barb := float(opts.get("barb", 5.0))
		for turn: float in [-PI / 4.0, PI / 4.0]:
			for c: Vector2i in line_cells_at(PackedVector2Array([tip, tip - way.rotated(turn) * barb]), thin):
				red[c] = true
	var dot := {}
	if opts.get("bead", false):
		var big := wide + 2 if wide > 1 else 2
		for y in big:
			for x in big:
				if big > 3 and (x == 0 or x == big - 1) and (y == 0 or y == big - 1):
					continue
				dot[path[0] + mid + Vector2i(x - big / 2, y - big / 2)] = true
		red.merge(dot)
	var lo := Vector2i.ZERO
	var hi: Vector2i = s.size - Vector2i.ONE
	for c: Vector2i in red:
		lo = lo.min(c)
		hi = hi.max(c)
	var v: RefCounted = new(hi.x - lo.x + 1, hi.y - lo.y + 1, 1)
	v.order.resize(v.size.x * v.size.y)
	for i in s.cells.size():
		var c: Vector2i = s.cells[i] - lo
		v.put(c.x, c.y, 0, colour, 0.05)
		v.order[c.x + v.size.x * c.y] = s.order[i]
	for c: Vector2i in red:
		v.put(c.x - lo.x, c.y - lo.y, 0, RED, 0.02)
		v.order[c.x - lo.x + v.size.x * (c.y - lo.y)] = 0.0 if c.distance_squared_to(path[0]) < c.distance_squared_to(path[-1]) else 1.0
	v.set_meta("zero", -lo)          # (where the drawing's own first cell, upper left, lies)
	v.set_meta("drawn", s.size)
	var gap := 99.0          # (between the start and the arrow)
	if opts.has("way") and opts.get("bead", false):
		for c: Vector2i in red:
			if c not in dot:
				for o: Vector2i in dot:
					gap = minf(gap, Vector2(c).distance_to(o))
	v.set_meta("gap", gap)
	v.set_meta("start", path[0] + mid - lo)
	v.set_meta("end", path[-1] + mid - lo)
	return v


## The same as line_cells, in the line's own place.
static func line_cells_at(line: PackedVector2Array, wide: int) -> Array[Vector2i]:
	return line_cells(line, wide).cells


## A silk ribbon, its tail to the left: woven dye, a stitched hem, a stepped swallow tail (two, when it lies loose), light signs on it.
static func ribbon(w: int, h: int, dye: Color, signs: Array, high: int, tails := 1) -> RefCounted:
	var v: RefCounted = new(w, h, 1)
	var mid := (h - 1) * 0.5
	var notch := ceili(h * 0.5) - 1
	for y in h:
		for x in w:
			var cut := notch - ceili(absf(y - mid))
			if x < cut or tails > 1 and w - 1 - x < cut:
				continue
			var c := dye if (x + y) % 2 == 0 else dye.darkened(0.07)
			if y == 0 or y == h - 1:
				c = THREAD_DARK if x % 3 == 1 and x > 0 and x < w - 1 else dye.darkened(0.28)
			v.put(x, y, 0, c, 0.03)
	var used := []
	for points: PackedVector2Array in signs:
		used.append(sign_cells(points, high))
	var wide := maxi(0, used.size() - 1)
	for s: Dictionary in used:
		wide += s.size.x
	var from := notch - 1 if used.size() > 1 else notch + 1
	if tails > 1:
		from = (w - wide) / 2
	for s: Dictionary in used:
		for c: Vector2i in s.cells:
			v.put(from + c.x, c.y + (h - s.size.y + 1) / 2, 0, CREAM, 0.0)
		from += s.size.x + 1
	return v


## One layer of cells as a picture, one pixel a cell, with a free cell all round; its order the same way in red.
func picture() -> Array:
	var im := Image.create(size.x + 2, size.y + 2, false, Image.FORMAT_RGBA8)
	var when := Image.create(size.x + 2, size.y + 2, false, Image.FORMAT_R8)
	for y in size.y:
		for x in size.x:
			var c := at[x + size.x * y]
			if c != 0:
				var tone := Color.hex(c)
				tone.a = 1.0
				im.set_pixel(x + 1, y + 1, tone)
				if not order.is_empty():
					when.set_pixel(x + 1, y + 1, Color(order[x + size.x * y], 0, 0))
	return [ImageTexture.create_from_image(im), ImageTexture.create_from_image(when)]


static func _cell(p: Vector2, mid: Vector2) -> Vector2i:
	var q := p - mid
	return Vector2i((mid + Vector2(signf(q.x) * _half_up(absf(q.x), mid.x), signf(q.y) * _half_up(absf(q.y), mid.y))).round())


static func _half_up(far: float, mid: float) -> float:          # (the middle of an even row lies between two cells)
	return floorf(far + 0.501) if is_equal_approx(mid, roundf(mid)) else floorf(far + 0.001) + 0.5


static func _straight(a: Vector2i, b: Vector2i, mid := Vector2.ZERO) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(1, n + 1):
		out.append(_cell(Vector2(a) + Vector2(b - a) * (float(i) / n), mid))
	return out


static func _corners(points: PackedVector2Array, fit: float) -> PackedVector2Array:
	var keep := PackedByteArray()
	keep.resize(points.size())
	keep[0] = 1
	keep[-1] = 1
	var todo := [Vector2i(0, points.size() - 1)]
	while not todo.is_empty():
		var r: Vector2i = todo.pop_back()
		var far := fit
		var mid := -1
		for i in range(r.x + 1, r.y):
			var d := points[i].distance_to(Geometry2D.get_closest_point_to_segment(points[i], points[r.x], points[r.y]))
			if d > far:
				far = d
				mid = i
		if mid > 0:
			keep[mid] = 1
			todo.append(Vector2i(r.x, mid))
			todo.append(Vector2i(mid, r.y))
	var out := PackedVector2Array()
	for i in points.size():
		if keep[i] == 1:
			out.append(points[i])
	return out


# ------------------------------------------------------------------------------------------------ cells to a mesh

const FACES := [[Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)], [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)],
	[Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)], [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)],
	[Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)], [Vector3i(0, 0, -1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)]]


## Every outer face, rows of equal cells in one piece. A cell is 1 long, `origin` (in cells) lies at the mesh's zero, y goes up.
## COLOR: the cell's colour, its alpha how much cells differ; UV.x: how open the corner is (the shade where blocks meet); UV.y: order.
func mesh(origin: Vector3, back := true) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for f in (6 if back else 5):
		var out: Vector3i = FACES[f][0]
		var along: Vector3i = FACES[f][1]
		var up: Vector3i = FACES[f][2]
		var n_out := Vector3(out.x, -out.y, out.z)
		var flip := Vector3(along.x, -along.y, along.z).cross(Vector3(up.x, -up.y, up.z)).dot(n_out) > 0.0
		var steps := Vector3i(_along(along), _along(up), _along(out.abs()))
		for a in steps.z:
			for b in steps.y:
				var run := 0
				while run < steps.x:
					var p: Vector3i = along * run + up * b + out.abs() * a
					var colour := at[p.x + size.x * (p.y + size.y * p.z)]
					if colour == 0 or full(p.x + out.x, p.y + out.y, p.z + out.z):
						run += 1
						continue
					var shade := _shade(p, out, along, up)
					var last := run
					if shade == [3, 3, 3, 3] and order.is_empty():
						while last + 1 < steps.x:
							var q := p + along * (last + 1 - run)
							if at[q.x + size.x * (q.y + size.y * q.z)] != colour or full(q.x + out.x, q.y + out.y, q.z + out.z) or _shade(q, out, along, up) != shade:
								break
							last += 1
					var lo := Vector3(p)
					if out.x + out.y + out.z > 0:
						lo += Vector3(out)
					var w := Vector3(along) * (last - run + 1)
					var h := Vector3(up)
					var first := v.size()
					for k in 4:
						var q: Vector3 = lo + [Vector3.ZERO, w, w + h, h][k]
						v.append(Vector3(q.x - origin.x, origin.y - q.y, q.z - origin.z))
						n.append(n_out)
						c.append(Color.hex(colour))
						uv.append(Vector2(shade[k] / 3.0, 0.0 if order.is_empty() else order[p.x + size.x * p.y]))
					var turn := [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]
					if shade[0] + shade[2] < shade[1] + shade[3]:
						turn = [1, 3, 2, 1, 0, 3] if flip else [1, 2, 3, 1, 3, 0]
					for o: int in turn:
						idx.append(first + o)
					run = last + 1
	return pack(v, n, c, uv, idx)


func _along(way: Vector3i) -> int:
	var q := size * way
	return q.x + q.y + q.z


func _shade(p: Vector3i, out: Vector3i, along: Vector3i, up: Vector3i) -> Array:
	var o := p + out
	var l := full(o.x - along.x, o.y - along.y, o.z - along.z)
	var r := full(o.x + along.x, o.y + along.y, o.z + along.z)
	var d := full(o.x - up.x, o.y - up.y, o.z - up.z)
	var u := full(o.x + up.x, o.y + up.y, o.z + up.z)
	var corner := func(a: bool, b: bool, q: Vector3i) -> int:
		return 0 if a and b else 3 - int(a) - int(b) - int(full(q.x, q.y, q.z))
	return [corner.call(l, d, o - along - up), corner.call(r, d, o + along - up), corner.call(r, u, o + along + up), corner.call(l, u, o - along + up)]


static func pack(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	if not v.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
