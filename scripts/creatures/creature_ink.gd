extends RefCounted
## The bestiary plate of a creature, drawn from the creature's own voxels: its outline, the edges where one part passes
## before another, the borders of its colours and the hatching of its shaded side, as pen strokes in drawing order, and a
## thin wash of its real colours. The same model gives the same plate every time. Pure: safe on a worker thread.
## docs/tech/stage_ending.md. The look's numbers: data/creatures/trial_ending.json "plate".
const ART := "res://art/creatures/voxels/"
static var _done := {}


## {strokes: [{line, width, layer}], wash: Image, size: Vector2 (the plate's share of a unit square, centred on 0)}
static func plate(key: String, cfg: Dictionary, folded := {}) -> Dictionary:
	if _done.has(key):
		return _done[key]
	if folded.has(key):
		_done[key] = _paper(folded[key], cfg)
		return _done[key]
	var raw := FileAccess.get_file_as_bytes(ART + key + ".vox")
	if raw.is_empty():
		return {}
	var view: Array = cfg.views.get(key, cfg.view_deg)
	var crease := float(cfg.crease.get(key, 0.0))
	var made := _draw(raw, Basis(Vector3.RIGHT, deg_to_rad(float(view[1]))) * Basis(Vector3.UP, deg_to_rad(float(view[0]))), cfg, crease)
	_done[key] = made
	return made


## A folded sheet: flat facets, straight edges, a light hatch on the ones that turn from the lamp.
static func _paper(from: Dictionary, cfg: Dictionary) -> Dictionary:
	var n := int(cfg.grid)
	var facets: Array[PackedVector2Array] = []
	for row: Dictionary in from.facets:
		var shape: PackedVector2Array = []
		for p: Array in row.at:
			shape.append(Vector2(4 + float(p[0]) * (n - 8), 4 + float(p[1]) * (n - 8)))
		facets.append(shape)
	var top: PackedInt32Array = []
	top.resize(n * n)
	top.fill(-1)
	for i in facets.size():
		var box := Rect2(facets[i][0], Vector2.ZERO)
		for p in facets[i]:
			box = box.expand(p)
		for y in range(int(box.position.y), int(box.end.y) + 1):
			for x in range(int(box.position.x), int(box.end.x) + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x, y), facets[i]):
					top[y * n + x] = i
	var strokes: Array[Dictionary] = []
	var edges: Array = []
	for i in facets.size():
		var ring := facets[i].duplicate()
		ring.append(ring[0])
		for j in ring.size() - 1:
			edges.append([ring[j], ring[j+1], i, float(cfg.edge_px) * 1.15, 0])
	for line: Array in from.lines:
		edges.append([Vector2(4 + float(line[0][0]) * (n - 8), 4 + float(line[0][1]) * (n - 8)), Vector2(4 + float(line[1][0]) * (n - 8), 4 + float(line[1][1]) * (n - 8)),
			facets.size(), float(cfg.paint_px), 2])
	for edge: Array in edges:
		# (an edge under a nearer facet is not drawn)
		var line: PackedVector2Array = []
		var far := int((edge[0] as Vector2).distance_to(edge[1]))
		for k in far + 1:
			var p: Vector2 = (edge[0] as Vector2).lerp(edge[1], float(k) / far)
			if top[int(p.y) * n + int(p.x)] <= int(edge[2]):
				line.append(p)
			if (top[int(p.y) * n + int(p.x)] > int(edge[2]) or k == far) and not line.is_empty():
				if line.size() > 18:   # (what a shared edge leaves of the hidden one)
					strokes.append({"line": line, "width": float(edge[3]), "layer": int(edge[4])})
				line = PackedVector2Array()
	var dark := _zeros(n * n)
	var wash := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var i := top[y * n + x]
			if i >= 0:
				dark[y * n + x] = float(from.facets[i].tone)
				wash.set_pixel(x, y, Color("fff6df").lerp(Color(cfg.wash_hex), dark[y * n + x]) * Color(1, 1, 1, 0.8))
			else:
				wash.set_pixel(x, y, Color("fff6df00"))
	var row: Array = cfg.hatch[0]
	_hatch(strokes, dark, n, n, float(row[0]), float(row[1]) * 1.25, float(row[2]), float(row[3]), int(row[4]))
	for stroke in strokes:
		var line: PackedVector2Array = stroke.line
		for i in line.size():
			line[i] = line[i] / n - Vector2.ONE * 0.5
		stroke.line = line
	return {"strokes": strokes, "wash": wash, "size": Vector2.ONE}


static func _draw(raw: PackedByteArray, turn: Basis, cfg: Dictionary, crease: float) -> Dictionary:
	var deep := raw.decode_u32(36)
	var n := raw.decode_u32(56)
	var tint: PackedColorArray = []
	for i in 256:
		var o := 72 + n * 4 + i * 4
		tint.append(Color8(raw[o], raw[o+1], raw[o+2]))
	var spots: PackedVector3Array = []
	var inks: PackedByteArray = []
	var low := Vector2(INF, INF)
	var high := -low
	for i in n:
		var b := 60 + 4 * i
		var p := turn * Vector3(raw[b], raw[b+2], deep - 1 - raw[b+1])
		spots.append(p)
		inks.append(raw[b+3] - 1)
		low = low.min(Vector2(p.x, -p.y))
		high = high.max(Vector2(p.x, -p.y))
	var grid := int(cfg.grid)
	var rim := 7
	var span := high - low + Vector2.ONE * 1.5
	var s := (grid - 2 * rim) / maxf(span.x, span.y)
	var w := int(ceil(span.x * s)) + 2 * rim
	var h := int(ceil(span.y * s)) + 2 * rim
	var total := w * h
	var mask := _zeros(total)
	var depth := _zeros(total)
	var hue: PackedColorArray = []
	hue.resize(total)
	depth.fill(-1e6)
	var r := s * 0.72
	for i in n:
		var p := spots[i]
		var c := (Vector2(p.x, -p.y) - low + Vector2.ONE * 0.75) * s + Vector2.ONE * rim
		for y in range(maxi(0, int(ceil(c.y - r))), mini(h, int(floor(c.y + r)) + 1)):
			for x in range(maxi(0, int(ceil(c.x - r))), mini(w, int(floor(c.x + r)) + 1)):
				var at := y * w + x
				if p.z > depth[at]:
					depth[at] = p.z
					mask[at] = 1.0
					hue[at] = tint[inks[i]]
	# Smoothed fields: the pen follows the form, not the cubes. A coarse model's cubes are large, so it is smoothed more.
	var cube := clampi(roundi(s * float(cfg.smooth_cubes)), 1, 6)
	var soft := _blur(_blur(mask, w, h, cube), w, h, cube)
	var body := _blur(mask, w, h, 2)
	var tall := _zeros(total)
	var light := _zeros(total)
	for i in total:
		if mask[i] > 0.0:
			tall[i] = depth[i] * s
			light[i] = hue[i].get_luminance()
	tall = _blur(tall, w, h, 2)
	light = _blur(light, w, h, 2)
	for i in total:
		if body[i] > 0.0:
			tall[i] /= body[i]
			light[i] /= body[i]
	var least := INF
	var most := -INF
	for i in total:
		if mask[i] > 0.0:
			least = minf(least, light[i])
			most = maxf(most, light[i])
	var dark := _zeros(total)
	var lamp := Vector3(-0.5, -0.62, 0.6).normalized()
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var i := y * w + x
			if mask[i] <= 0.0:
				continue
			var face := Vector3(tall[i-1] - tall[i+1], tall[i-w] - tall[i+w], 2.0).normalized()
			var own := (light[i] - least) / maxf(0.02, most - least)
			dark[i] = 1.0 - clampf(0.22 + 0.86 * maxf(0.0, face.dot(lamp)), 0.0, 1.0) * lerpf(float(cfg.dark_paint), 1.0, own)
	dark = _blur(dark, w, h, 1)
	var strokes: Array[Dictionary] = []
	for loop in _contours(soft, w, h, 0.5):
		if loop.size() > 9:
			loop = _fold(_smooth(loop, cube), s * crease)
			_cut(strokes, loop, float(cfg.outline_px), 0, int(cfg.outline_run))
	for line in _ridges(depth, mask, w, h, float(cfg.edge_cells)):
		line = _fold(_smooth(line, cube), s * crease)
		_cut(strokes, line, float(cfg.edge_px), 1, 90)
	for level: float in cfg.paint_levels:
		for loop in _contours(light, w, h, lerpf(least, most, level)):
			for run in _inside(loop, body, w, 0.93):
				if run.size() > int(cfg.paint_min):
					_cut(strokes, run, float(cfg.paint_px), 2, 70)
	for row: Array in cfg.hatch:
		_hatch(strokes, dark, w, h, float(row[0]), float(row[1]), float(row[2]), float(row[3]), int(row[4]))
	# Into plate units, centred: the longer side is one.
	var side := float(maxi(w, h))
	var half := Vector2(w, h) * 0.5
	for stroke in strokes:
		var line: PackedVector2Array = stroke.line
		for i in line.size():
			line[i] = (line[i] - half) / side
		stroke.line = line
	var wash := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var sepia := Color(cfg.wash_hex)
	for y in h:
		for x in w:
			var i := y * w + x
			if soft[i] > 0.02:
				# (a neighbour's colour at the rim, where the smoothed edge passes the last cube)
				var c := hue[i] if mask[i] > 0.0 else hue[clampi(i + (1 if x < w / 2 else -1), 0, total - 1)]
				c = sepia.lerp(c, float(cfg.wash_colour))
				c.a = soft[i] * lerpf(float(cfg.wash_alpha[0]), float(cfg.wash_alpha[1]), dark[i])
				wash.set_pixel(x, y, c)
			else:
				wash.set_pixel(x, y, Color(sepia, 0.0))
	return {"strokes": strokes, "wash": wash, "size": Vector2(w, h) / side}


static func _zeros(n: int) -> PackedFloat32Array:
	var a: PackedFloat32Array = []
	a.resize(n)
	return a


static func _blur(src: PackedFloat32Array, w: int, h: int, r: int) -> PackedFloat32Array:
	var mid := _zeros(src.size())
	var out := _zeros(src.size())
	var k := 1.0 / (2 * r + 1)
	for y in h:
		var sum := 0.0
		var row := y * w
		for x in range(-r, w):
			if x + r < w:
				sum += src[row + x + r]
			if x - r - 1 >= 0:
				sum -= src[row + x - r - 1]
			if x >= 0:
				mid[row + x] = sum * k
	for x in w:
		var sum := 0.0
		for y in range(-r, h):
			if y + r < h:
				sum += mid[(y + r) * w + x]
			if y - r - 1 >= 0:
				sum -= mid[(y - r - 1) * w + x]
			if y >= 0:
				out[y * w + x] = maxf(0.0, sum * k)
	return out


## Marching squares: closed lines where `f` crosses `level`, the inside always on the pen's left.
static func _contours(f: PackedFloat32Array, w: int, h: int, level: float) -> Array[PackedVector2Array]:
	const T := 0
	const R := 1
	const B := 2
	const L := 3
	const RUNS := [[], [L,T], [T,R], [L,R], [R,B], [L,T,R,B], [T,B], [L,B], [B,L], [B,T], [T,R,B,L], [B,R], [R,L], [R,T], [T,L], []]
	var after := {}
	for y in h - 1:
		for x in w - 1:
			var i := y * w + x
			var code := int(f[i] > level) | int(f[i+1] > level) << 1 | int(f[i+w+1] > level) << 2 | int(f[i+w] > level) << 3
			var run: Array = RUNS[code]
			for k in range(0, run.size(), 2):
				var ends := [0, 0]
				for e in 2:
					match int(run[k+e]):
						T: ends[e] = i * 2
						B: ends[e] = (i + w) * 2
						L: ends[e] = i * 2 + 1
						R: ends[e] = (i + 1) * 2 + 1
				after[ends[0]] = ends[1]
	var out: Array[PackedVector2Array] = []
	while not after.is_empty():
		var first: int = after.keys()[0]
		var line: PackedVector2Array = []
		var at := first
		while after.has(at):
			var i := at >> 1
			var j := i + (w if at & 1 else 1)
			var k := clampf((level - f[i]) / (f[j] - f[i]) if absf(f[j] - f[i]) > 1e-6 else 0.5, 0.0, 1.0)
			line.append(Vector2(i % w, i / w) + (Vector2.DOWN if at & 1 else Vector2.RIGHT) * k)
			var next: int = after[at]
			after.erase(at)
			at = next
		if at == first:
			line.append(line[0])
		out.append(_smooth(line, 2))
	return out


## Folded paper and broken glass have straight edges and sharp corners: the line keeps only the corners that stand out by more
## than `far`, with points along the straights so the pen keeps its pace.
static func _fold(line: PackedVector2Array, far: float) -> PackedVector2Array:
	if far <= 0.0 or line.size() < 6:
		return line
	var keep := {0: true, line.size() - 1: true}
	var spans: Array[Vector2i] = [Vector2i(0, line.size() - 1)]
	if line[0].distance_to(line[line.size()-1]) < 2.0:
		spans = [Vector2i(0, line.size() / 2), Vector2i(line.size() / 2, line.size() - 1)]
		keep[line.size() / 2] = true
	while not spans.is_empty():
		var at: Vector2i = spans.pop_back()
		var best := -1
		var most := far
		for i in range(at.x + 1, at.y):
			var d := line[i].distance_to(Geometry2D.get_closest_point_to_segment(line[i], line[at.x], line[at.y]))
			if d > most:
				most = d
				best = i
		if best > 0:
			keep[best] = true
			spans.append(Vector2i(at.x, best))
			spans.append(Vector2i(best, at.y))
	var order := keep.keys()
	order.sort()
	var out: PackedVector2Array = [line[0]]
	for j in range(1, order.size()):
		var from := line[order[j-1]]
		var to := line[order[j]]
		var n := maxi(1, int(from.distance_to(to)))
		for i in range(1, n + 1):
			out.append(from.lerp(to, float(i) / n))
	return out


static func _smooth(line: PackedVector2Array, r: int) -> PackedVector2Array:
	var n := line.size()
	if n < 5:
		return line
	var closed := line[0].is_equal_approx(line[n-1])
	var out: PackedVector2Array = []
	for i in n:
		var sum := Vector2.ZERO
		var c := 0
		for j in range(-r, r + 1):
			var k := i + j
			if closed:
				k = wrapi(k, 0, n - 1)
			elif k < 0 or k >= n:
				continue
			sum += line[k]
			c += 1
		out.append(sum / c)
	return out


## Where a nearer part passes in front of a farther one: single lines along its near side.
static func _ridges(depth: PackedFloat32Array, mask: PackedFloat32Array, w: int, h: int, step: float) -> Array[PackedVector2Array]:
	var marked := {}
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var i := y * w + x
			if mask[i] <= 0.0:
				continue
			for j: int in [i+1, i-1, i+w, i-w]:
				if mask[j] > 0.0 and depth[i] - depth[j] > step:
					marked[i] = true
					break
	var out: Array[PackedVector2Array] = []
	for start: int in marked.keys():
		if not marked.has(start):
			continue
		var line: PackedVector2Array = []
		var at := start
		var way := Vector2.ZERO
		while at >= 0:
			var p := Vector2(at % w, at / w)
			line.append(p)
			marked.erase(at)
			var best := -1
			var score := -2.0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var j := at + dy * w + dx
					if not marked.has(j):
						continue
					var d := Vector2(dx, dy)
					var v := (d.normalized().dot(way) if way != Vector2.ZERO else 0.0) - d.length() * 0.22
					if v > score and (way == Vector2.ZERO or d.normalized().dot(way) > -0.1):
						score = v
						best = j
			if best >= 0:
				var d := Vector2(best % w, best / w) - p
				way = (way * 2.0 + d.normalized()).normalized()
				# (the mark is two cells thick in places: drop the ones beside the line)
				for j: int in [at+1, at-1, at+w, at-w]:
					if j != best:
						marked.erase(j)
			at = best
		if line.size() >= 8:
			out.append(_smooth(_smooth(line, 2), 2))
	return out


static func _inside(line: PackedVector2Array, body: PackedFloat32Array, w: int, share: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var run: PackedVector2Array = []
	for p in line:
		if body[int(p.y) * w + int(p.x)] >= share:
			run.append(p)
		elif not run.is_empty():
			out.append(run)
			run = PackedVector2Array()
	if not run.is_empty():
		out.append(run)
	return out


## A pen lifts: a long line is several strokes with a breath between them.
static func _cut(strokes: Array[Dictionary], line: PackedVector2Array, width: float, layer: int, run: int) -> void:
	var at := 0
	while at < line.size() - 3:
		var end := mini(line.size(), at + run + (strokes.size() * 37) % 23)
		if line.size() - end < 9:
			end = line.size()
		strokes.append({"line": line.slice(at, end), "width": width * (0.86 + 0.07 * ((strokes.size() * 5) % 5)), "layer": layer})
		at = end - (1 if (strokes.size() % 3) else -1)


static func _hatch(strokes: Array[Dictionary], dark: PackedFloat32Array, w: int, h: int, deg: float, gap: float, floor_v: float,
		width: float, layer: int) -> void:
	var dir := Vector2.from_angle(deg_to_rad(deg))
	var side := dir.orthogonal()
	var reach := int(Vector2(w, h).length() * 0.5) + 1
	var mid := Vector2(w, h) * 0.5
	var n := int(reach / gap)
	for row in range(-n, n + 1):
		var wob := sin(row * 2.7) * 0.05
		var line: PackedVector2Array = []
		for k in range(-reach, reach + 1):
			var p := mid + dir * k + side * (row * gap + sin(k * 0.05 + row) * 0.7)
			var on := p.x >= 1 and p.y >= 1 and p.x < w - 1 and p.y < h - 1 and dark[int(p.y) * w + int(p.x)] > floor_v + wob
			if on:
				line.append(p)
			if (not on or k == reach) and not line.is_empty():
				if line.size() > 18:   # (what a shared edge leaves of the hidden one)
					strokes.append({"line": line, "width": width, "layer": layer})
				line = PackedVector2Array()
