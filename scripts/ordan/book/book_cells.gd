extends RefCounted
## The spellbook as the game's world is made: of cells. One recipe, `book(unit)`, gives the book for the lectern (a cell is 6 page
## units) and the book for the hand (18); the small things on the page (plates, tabs, the ring) and the ribbons are recipes here as
## well. tools/bake_book.gd turns the recipes into art/book/. The signs are not made of cells: they are read, like the letters
## (ink_line.gd).
## Nothing here knows of a screen, a wizard or a save.

const ENAMEL := Color("27305e")                     # the boards: night-blue enamel ..
const ENAMEL_DARK := Color("1b2246")
const ENAMEL_LIGHT := Color("34407a")
const GOLD := Color("e0a345")                       # .. with brass let into them
const GOLD_DARK := Color("a8702f")
const GOLD_LIGHT := Color("ffdc92")
const STONE := Color("605d80")                      # the leaves: the academy's own wall
const STONE_DARK := Color("56537a")
const STONE_LIGHT := Color("6c688c")
const JOINT := Color("403d60")
const MARBLE := Color("a29cb4")                     # its columns and arches
const MARBLE_DARK := Color("7f7996")
const MARBLE_LIGHT := Color("bdb6ca")
const DEEP := Color("12162c")                       # the dark inside a niche
const DEEP_LIGHT := Color("191e39")
const LAMP := Color("ffb455")
const FLAME := Color("ffd873")
const CREAM := Color("fff0cf")
const PAPER_LINE := Color("8a7a78")
const THREAD_DARK := Color("e8bd72")

## A box of cells. x to the right, y down the page, z towards the reader.
var size := Vector3i.ZERO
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

## How the book is cut for one cell size. In cells: half its width, its height, the boards' thickness, the leaves' height over them;
## rim: how much of the board is seen (sides, top, bottom), sheets: the steps of the stack at the fore-edge; brick: a stone of the wall.
const CUTS := {
	6: {"half": 124, "tall": 141, "board": 3, "page": 9, "rim": 5, "top": 6, "foot": 5, "sheets": 4, "ends": 2, "corner": 13,
		"curve": [4, 5, 6, 6, 7, 7, 8, 8], "brick": Vector2i(29, 12)},
	18: {"half": 41, "tall": 47, "board": 2, "page": 6, "rim": 3, "top": 2, "foot": 2, "sheets": 2, "ends": 1, "corner": 5,
		"curve": [3, 4], "brick": Vector2i(11, 5)},
}


## The academy's wall: courses of stone with dark joints, no two stones quite alike.
static func wall(x: int, y: int, brick: Vector2i, seed := 0) -> Color:
	var row := floori(float(y) / brick.y)
	var along := x + (brick.x / 2 if posmod(row, 2) == 1 else 0) + int(chance(row, 7, seed) * 5.0)
	var stone := floori(float(along) / brick.x)
	if posmod(y, brick.y) == 0 or posmod(along, brick.x) == 0:
		return JOINT
	var n := chance(stone, row, 11 + seed)
	var c := STONE_DARK if n < 0.34 else (STONE_LIGHT if n > 0.74 else STONE)
	if posmod(y, brick.y) == 1:          # (the moon lies on its upper edge)
		c = c.lerp(MARBLE_DARK, 0.30)
	return c.darkened(0.10) if chance(x / 2, y / 2, 23 + seed) < 0.07 else c


## One half of the open book, its first column at the spine when side is 1 and its last when side is -1. Layer 0 is the outside.
## It is a slab of the academy's wall in boards of blue enamel; in the hand each leaf has its niche, in which the sign is lit.
static func half(unit: int, side: int) -> RefCounted:
	var cut: Dictionary = CUTS[unit]
	var w: int = cut.half
	var h: int = cut.tall
	var v: RefCounted = new(w, h, cut.page + 3)
	var X := func(d: int) -> int: return d if side > 0 else w - 1 - d          # (d: cells from the spine)
	# the board
	for y in h:
		for d in w:
			var n := chance(d / 3, y / 2, 3)
			var tone := ENAMEL_DARK if n < 0.20 else (ENAMEL_LIGHT if n > 0.88 else ENAMEL)
			for z: int in cut.board:
				var edge := d == w - 1 or y == 0 or y == h - 1
				v.put(X.call(d), y, z, GOLD_DARK if edge and z == cut.board - 1 else (ENAMEL_DARK if edge else tone), 0.045)
	# the outside: a frame of brass round a star, seen by everybody else
	var mid := Vector2i(w / 2, h / 2)
	var inset := 10 if unit == 6 else 4
	for y in h:
		for d in w:
			var frame := (d == inset or d == w - 1 - inset) and y >= inset and y <= h - 1 - inset or (y == inset or y == h - 1 - inset) and d >= inset and d <= w - 1 - inset
			var q := Vector2i(absi(d - mid.x), absi(y - mid.y))
			var star := sqrt(float(q.x)) + sqrt(float(q.y)) < sqrt(float(w) * 0.36)
			if frame or star:
				v.put(X.call(d), y, 0, GOLD_LIGHT if star and q.x + q.y < 3 else GOLD, 0.06)
	# thin slabs, a step further out with every one, and the open leaf on top
	var reach: int = w - cut.rim - cut.sheets
	var top: int = cut.top + cut.ends
	var foot: int = h - 1 - cut.foot - cut.ends
	var page: int = cut.page
	for z in range(cut.board, page):
		var k := page - 1 - z                                     # (0: the open leaf)
		var out := mini(k, cut.sheets)
		var over := mini(k, cut.ends)
		var tone := MARBLE_DARK if k % 2 == 1 else JOINT
		for y in range(top - over, foot + over + 1):
			for d in reach + out:
				if d < cut.curve.size() and z >= cut.curve[d]:
					continue
				v.put(X.call(d), y, z, tone, 0.012)
	for y in range(top, foot + 1):
		for d in reach:
			var rim := mini(reach - 1 - d, mini(y - top, foot - y))
			var tone := wall(X.call(d) + (0 if side < 0 else 211), y - top + 6, cut.brick, side + 2)
			if rim == 0:
				tone = MARBLE_DARK
			elif rim == 1 and unit == 6:
				tone = JOINT
			if d < cut.curve.size():
				tone = tone.darkened(0.45 - 0.35 * d / cut.curve.size())
			v.paint(X.call(d), y, tone, 0.03)
	if unit == 18:
		_niche(v, Rect2i(X.call(5) if side > 0 else X.call(32), 11, 28, 30), page - 1, 3, 5, 1)
	# brass over the two outer corners, in three steps
	var arm: int = cut.corner
	for cy: int in [0, 1]:
		for a in range(0, arm):
			for b in range(0, arm):
				var far := maxi(a, b)
				var near := mini(a, b)
				var wide := (5 if unit == 6 else 2) - (1 if far > arm * 0.45 else 0) - (1 if far > arm * 0.75 and unit == 6 else 0)
				if near >= wide:
					continue
				for z in range(0, cut.board + (1 if near < wide - 1 else 0) + 1):
					v.put(X.call(w - 1 - a), b if cy == 0 else h - 1 - b, z, GOLD if near < wide - 1 else GOLD_DARK, 0.05)
		var s := 2 if unit == 6 else 1
		for i in s:
			for j in s:
				v.put(X.call(w - 2 - i), 1 + j if cy == 0 else h - 2 - j, cut.board + 2, GOLD_LIGHT, 0.02)
	return v


## A niche cut into the wall: a stepped arch of pale stones on two columns, a sill, the dark inside, and a candle in either corner.
## within: what is hollow. front: the wall's own layer. deep: how many cells it goes in. shoulder: how wide the arch's steps are.
static func _niche(v: RefCounted, within: Rect2i, front: int, deep: int, shoulder: int, post: int, candles := true) -> void:
	var step := func(y: int) -> int:          # (how far the arch comes in at this row)
		var j := y - within.position.y
		var u := 1.0 - (j + 0.5) / (shoulder * 0.72)
		return roundi(shoulder * (1.0 - sqrt(1.0 - u * u))) if u > 0.0 else 0
	var hollow := func(x: int, y: int) -> bool:
		if y < within.position.y or y >= within.end.y:
			return false
		var k: int = step.call(y)
		return x >= within.position.x + k and x < within.end.x - k
	var outer := within.grow_individual(post, post, post, post + (1 if post > 1 else 0))
	for y in range(outer.position.y, outer.end.y):
		for x in range(outer.position.x, outer.end.x):
			if hollow.call(x, y):
				for z in range(front - deep + 1, v.size.z):
					v.clear(x, y, z)
				var c: Color = DEEP_LIGHT if posmod(y, 7) != 0 and posmod(x + (4 if posmod(floori(y / 7.0), 2) == 1 else 0), 15) != 0 else DEEP
				v.put(x, y, front - deep, c, 0.03)
				continue
			var near := false
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				near = near or hollow.call(x + o.x, y + o.y)
			var sill := y >= within.end.y
			var at_side := x < within.position.x or x >= within.end.x
			var tone := MARBLE
			if sill:
				tone = MARBLE_LIGHT if y == within.end.y else MARBLE_DARK
			elif at_side and y >= within.position.y + shoulder * 0.6:          # (a column, with its flutes)
				tone = MARBLE_DARK if post > 2 and posmod(x - outer.position.x, 2) == 1 else MARBLE
			elif posmod(x - within.position.x, 5) == 0 and post > 1:          # (the arch's stones)
				tone = MARBLE_DARK
			if not near and not sill and not at_side and y > within.position.y:
				continue
			var rise := front + (1 if near and not sill else (2 if post > 1 else 1))
			for z in range(front, mini(rise, v.size.z - 1) + 1):
				v.put(x, y, z, tone, 0.04)
	if not candles:
		return
	var big := 2 if post > 1 else 1
	for s: int in [0, 1]:
		var x := within.position.x + 1 if s == 0 else within.end.x - 1 - big
		var tall := 4 if post > 1 else 2
		for k in big:
			for y in range(within.end.y - tall, within.end.y):
				for z in range(front - deep + 1, front + 1):
					v.put(x + k, y, z, CREAM if y > within.end.y - tall else Color("ffdf9c"), 0.02)
		var fl := Vector2i(x, within.end.y - tall - 1)
		for k in big:
			for j in (3 if post > 1 else 2):
				if j == 2 and k != s:
					continue
				for z in range(front - deep + 2, front + 1):
					v.put(x + k, fl.y - j, z, Color("fff3bf") if j == 0 else (FLAME if j == 1 else Color("ff9e3d")), 1.0)
		warm(v, Vector3(fl.x + big * 0.5, fl.y, front), 10.0 if post > 1 else 7.0, 0.9)


## Lamplight as a painter lays it: cells near the flame turn to gold.
static func warm(v: RefCounted, lamp: Vector3, far: float, much: float) -> void:
	for z in v.size.z:
		for y in range(maxi(0, int(lamp.y - far * 2.2)), mini(v.size.y, int(lamp.y + far * 2.2))):
			for x in range(maxi(0, int(lamp.x - far * 2.2)), mini(v.size.x, int(lamp.x + far * 2.2))):
				var i: int = x + v.size.x * (y + v.size.y * z)
				if v.at[i] == 0:
					continue
				var c := Color.hex(v.at[i])
				if c.a > 0.9:
					continue
				var d := Vector3(x, y, z * 1.6).distance_to(Vector3(lamp.x, lamp.y, lamp.z * 1.6)) / far
				var k := much * maxf(0.0, exp(-d * d * 2.2) - 0.06) * (0.86 + 0.28 * chance(x, y, 5))
				var a := c.a
				c = Color(c.r + (c.r * 0.9 + 0.30) * k * LAMP.r, c.g + (c.g * 0.55 + 0.11) * k * LAMP.g, c.b * (1.0 - 0.30 * k) + 0.02 * k, 1.0).clamp()
				c.a = a
				v.at[i] = c.to_rgba32()


## The niche alone, for the open page: its middle can be drawn longer or wider without its corners changing.
static func niche(w: int, h: int, shoulder: int, post: int, candles: bool, deep := 5) -> RefCounted:
	var v: RefCounted = new(w, h, deep + 4)
	var margin := post
	for y in h:
		for x in w:
			v.put(x, y, 0, STONE, 0.03)
	for z in range(1, deep + 1):
		for y in range(0, h):
			for x in range(0, w):
				v.put(x, y, z, STONE, 0.03)
	_niche(v, Rect2i(margin, margin, w - margin * 2, h - margin * 2 - (1 if post > 1 else 0)), deep, deep, shoulder, post, candles)
	for y in h:          # (what is only wall stays away: the page has its own)
		for x in w:
			if not v.full(x, y, deep + 1) and v.full(x, y, deep) and not Rect2i(margin, margin, w - margin * 2, h - margin * 2 - 1).has_point(Vector2i(x, y)):
				for z in range(0, deep + 1):
					v.clear(x, y, z)
	return v


## The whole open book with its hinges and the clasp, for the page of the academy.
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
	for y in range(cut.top, cut.tall - cut.foot):          # (brass hinges that hold the two walls together)
		var band: bool = posmod(y - cut.top - 6, 30) < 11
		for k in range(-3, 3):
			for z in range(cut.board, cut.board + (4 if band else 2) - (1 if k in [-3, 2] else 0)):
				v.put(w + k, y, z, (GOLD_DARK if posmod(y - cut.top - 6, 30) in [0, 5, 10] else GOLD) if band else ENAMEL_DARK, 0.04)
	var m: int = cut.tall / 2
	v.block(Vector3i(w * 2 - 5, m - 7, 0), Vector3i(w * 2 - 1, m + 7, cut.board), GOLD)
	v.block(Vector3i(w * 2 - 6, m - 5, 0), Vector3i(w * 2 - 6, m + 5, cut.board), GOLD_DARK)
	v.block(Vector3i(w * 2 - 1, m - 4, 0), Vector3i(w * 2 + 2, m + 4, cut.board + 1), GOLD)
	v.block(Vector3i(w * 2 + 3, m - 2, 0), Vector3i(w * 2 + 5, m + 2, cut.board), GOLD_DARK)
	v.block(Vector3i(w * 2, m - 2, cut.board + 2), Vector3i(w * 2 + 1, m + 2, cut.board + 2), GOLD_LIGHT)
	return v


# ------------------------------------------------------------------------------------------------ the small things on the page

## A slot in the wall with a brass rim, for a ribbon.
static func slit(tall: int) -> RefCounted:
	var v: RefCounted = new(5, tall, 3)
	for y in tall:
		for x in 5:
			if (x == 0 or x == 4) and (y == 0 or y == tall - 1):
				continue
			if x == 2 and y > 1 and y < tall - 2:
				v.put(x, y, 0, Color("0c0f20"), 0.0)
				continue
			v.block(Vector3i(x, y, 0), Vector3i(x, y, 1), GOLD_LIGHT if y in [1, tall - 2] and x == 2 else (GOLD if x in [1, 3] else GOLD_DARK), 0.05)
	return v


## Where the book lies: the academy's floor at night.
static func desk(w: int, h: int) -> RefCounted:
	var v: RefCounted = new(w, h, 2)
	for y in h:
		var row := y / 50
		for x in w:
			var along := x + row * 41
			var n := chance(along / 82, row, 21)
			v.put(x, y, 0, Color("11152b"), 0.03)
			if y % 50 > 1 and along % 82 > 1:
				var c := Color("2a3157").lerp(Color("343a63"), n)
				if y % 50 == 2 or along % 82 == 2:
					c = c.lightened(0.10)
				if chance(x / 5, y / 4, 8) < 0.10:
					c = c.darkened(0.08)
				v.put(x, y, 1, c, 0.05)
	return v


## A silk ribbon, its tail to the left: woven dye, a stitched hem, a stepped swallow tail (two, when it lies loose).
static func ribbon(w: int, h: int, dye: Color, tails := 1) -> RefCounted:
	var v: RefCounted = new(w, h, 1)
	var mid := (h - 1) * 0.5
	var notch := ceili(h * 0.5) - 1
	for y in h:
		for x in w:
			var cut := notch - ceili(absf(y - mid))
			if x < cut or tails > 1 and w - 1 - x < cut:
				continue
			var c := dye if (x + y * 2) % 4 != 0 else dye.darkened(0.06)
			if y == 0 or y == h - 1:
				c = GOLD if x > 1 else dye.darkened(0.28)
			v.put(x, y, 0, c, 0.03)
	return v


## One layer of cells as a picture, one pixel a cell, with a free cell all round.
func picture() -> ImageTexture:
	var im := Image.create(size.x + 2, size.y + 2, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var c := at[x + size.x * y]
			if c != 0:
				im.set_pixel(x + 1, y + 1, Color(Color.hex(c), 1.0))
	return ImageTexture.create_from_image(im)


# ------------------------------------------------------------------------------------------------ cells to a mesh

const FACES := [[Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)], [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)],
	[Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)], [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)],
	[Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)], [Vector3i(0, 0, -1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)]]


## Every outer face, rows of equal cells in one piece. A cell is 1 long, `origin` (in cells) lies at the mesh's zero, y goes up.
## COLOR: the cell's colour, its alpha how much cells differ; UV.x: how open the corner is (the shade where blocks meet).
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
					if shade == [3, 3, 3, 3]:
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
						uv.append(Vector2(shade[k] / 3.0, 0))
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
