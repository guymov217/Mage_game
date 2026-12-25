extends SceneTree
## How near each symbol's drawings come to every other symbol's, and to shapes that are not symbols yet (CAND below):
## what a new glyph is chosen by (docs/tech/glyph_reading.md "A16").
##   godot --headless --path . --script res://tests/casting/glyph_neighbours.gd -- [n]
## For a shape: the score its hand-varied drawings get from the nearest templates of the others, both ways.
const N_DRAW := 10
var rng := RandomNumberGenerator.new()


static func ring(c: Vector2, r: float, a0: float, sweep: float, n := 30) -> PackedVector2Array:
	var o := PackedVector2Array()
	for k in n + 1:
		o.append(c + Vector2.from_angle(deg_to_rad(a0 + sweep * k / n)) * r)
	return o


static func cand(id: String) -> PackedVector2Array:
	var p := PackedVector2Array()
	match id:
		"dumbbell":     # two rings and the way between them
			p = ring(Vector2(0.2, 0.5), 0.2, 0, 360)
			p.append_array(ring(Vector2(1.1, 0.5), 0.2, 180, 360))
		"dumbbell_s":   # one over the way, one under it
			p = ring(Vector2(0.2, 0.3), 0.2, 90, 360)
			p.append_array(ring(Vector2(1.0, 0.7), 0.2, 270, 360))
		"stairs":
			p = PackedVector2Array([Vector2(0, 0), Vector2(0.35, 0), Vector2(0.35, 0.5), Vector2(0.7, 0.5), Vector2(0.7, 1), Vector2(1.05, 1)])
		"meander":      # a gate inside a gate
			p = PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0.35, 1), Vector2(0.35, 0.4), Vector2(0.65, 0.4)])
		"ribbon":
			p = PackedVector2Array([Vector2(0.1, 1), Vector2(0.75, 0.4)])
			p.append_array(ring(Vector2(0.5, 0.25), 0.28, 20, -220))
			p.append(Vector2(0.9, 1))
		"key":          # a ring, its shaft, a tooth
			p = ring(Vector2(0.25, 0.25), 0.25, 0, 360)
			p.append_array(PackedVector2Array([Vector2(1.2, 0.25), Vector2(1.2, 0.6)]))
		"ring_v":       # a ring on a post, to the foot
			p = ring(Vector2(0.3, 0.25), 0.25, 90, 360)
			p.append_array(PackedVector2Array([Vector2(0.3, 1.1), Vector2(0.65, 1.1)]))
		"crown":
			p = PackedVector2Array([Vector2(0, 0), Vector2(0.1, 0.8), Vector2(0.9, 0.8), Vector2(1, 0), Vector2(0.5, 0.45), Vector2(0, 0)])
		"bowtie":
			p = PackedVector2Array([Vector2(0, 0), Vector2(1, 0.7), Vector2(1, 0), Vector2(0, 0.7), Vector2(0, 0)])
		"gates":        # two doorways side by side
			p = PackedVector2Array([Vector2(0, 1), Vector2(0, 0.2), Vector2(0.4, 0.2), Vector2(0.4, 1), Vector2(0.8, 1), Vector2(0.8, 0.2), Vector2(1.2, 0.2), Vector2(1.2, 1)])
		"trefoil":
			for k in 121:
				var t := TAU * k / 120.0
				p.append(Vector2(0.5, 0.5) + Vector2.from_angle(t - PI / 2) * 0.5 * absf(cos(1.5 * t)))
		"cup_ring":     # a bowl that ends in a ring
			p = ring(Vector2(0.5, 0.3), 0.5, 180, -180)
			p.append_array(ring(Vector2(0.72, 0.3), 0.26, 0, -300))
		"three_marks":  # three claws that hang from one bar
			p = PackedVector2Array([Vector2(0, 0.9), Vector2(0.15, 0), Vector2(0.5, 0), Vector2(0.4, 0.9), Vector2(0.5, 0), Vector2(0.95, 0), Vector2(0.75, 0.9)])
		"paw":          # three arches
			p = ring(Vector2(0.17, 0.5), 0.17, 180, 180, 12)
			p.append_array(ring(Vector2(0.51, 0.5), 0.17, 180, 180, 12))
			p.append_array(ring(Vector2(0.85, 0.5), 0.17, 180, 180, 12))
		"arrow_down":
			p = PackedVector2Array([Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0.15, 0.6), Vector2(0.5, 1), Vector2(0.85, 0.6)])
		"plumb":        # a line that falls into a ring
			p = PackedVector2Array([Vector2(0.3, 0), Vector2(0.3, 0.6)])
			p.append_array(ring(Vector2(0.3, 0.85), 0.25, -90, 360))
		"cup":
			p = PackedVector2Array([Vector2(0, 0), Vector2(0, 0.55)])
			p.append_array(ring(Vector2(0.4, 0.55), 0.4, 180, -180))
			p.append(Vector2(0.8, 0))
		"vee":
			p = PackedVector2Array([Vector2(0, 0), Vector2(0.42, 1), Vector2(0.84, 0)])
		"well":         # the ground, a fall, the ground
			p = PackedVector2Array([Vector2(0, 0), Vector2(0.35, 0)])
			p.append_array(ring(Vector2(0.6, 0.6), 0.25, 180, -180))
			p.append_array(PackedVector2Array([Vector2(0.85, 0), Vector2(1.2, 0)]))
		"hook":
			p = PackedVector2Array([Vector2(0.7, 0), Vector2(0.7, 0.7)])
			p.append_array(ring(Vector2(0.4, 0.7), 0.3, 0, 200))
		"spring":
			for i in 121:
				var t := 6.0 * PI * i / 120.0
				p.append(Vector2(0.35 * cos(t), 0.06 * t + 0.16 * sin(t)))
		"anchor":       # down the shaft, round one arm, back over the foot to the other
			p = PackedVector2Array([Vector2(0.5, 0), Vector2(0.5, 1.0)])
			p.append_array(ring(Vector2(0.5, 0.55), 0.45, 90, 80, 10))
			p.append_array(ring(Vector2(0.5, 0.55), 0.45, 170, -160, 20))
		"press":        # a bar, and the bar it comes down on
			p = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0, 1), Vector2(1, 1)])
		"mountain":     # a weight upon the ground
			p = PackedVector2Array([Vector2(0, 1), Vector2(0.35, 1), Vector2(0.6, 0.3), Vector2(0.85, 1), Vector2(1.2, 1)])
		"fish":         # from the tail over the back to the nose, under the belly and out to the other fin
			for k in 41:
				var t := lerpf(-0.32, 1.32, k / 40.0) * PI
				p.append(Vector2(-cos(t) * 0.0, 0) + Vector2(0.5 - 0.5 * sin(t), 0.5 - 0.42 * cos(t) * (1.0 if absf(t - PI / 2) < PI / 2 else 1.0)))
		"aries":        # a ram's horns
			p = ring(Vector2(0.25, 0.3), 0.22, 120, 240, 20)
			p.append(Vector2(0.55, 1.0))
			p.append_array(ring(Vector2(0.85, 0.3), 0.22, 180, 240, 20))
		"taurus":       # horns upon a head
			p = ring(Vector2(0.5, 0.0), 0.42, 175, -85, 12)
			p.append_array(ring(Vector2(0.5, 0.72), 0.3, -90, -360, 26))
			p.append_array(ring(Vector2(0.5, 0.0), 0.42, 85, -80, 12))
		"fang":         # a jaw: two long teeth and the short ones between
			p = PackedVector2Array([Vector2(0, 0), Vector2(0.18, 1), Vector2(0.36, 0.2), Vector2(0.5, 0.45), Vector2(0.64, 0.2), Vector2(0.82, 1), Vector2(1, 0)])
		"cat":          # a head with two ears
			p = PackedVector2Array([Vector2(0.05, 0.45), Vector2(0.0, 0), Vector2(0.3, 0.2), Vector2(0.7, 0.2), Vector2(1, 0), Vector2(0.95, 0.45)])
			p.append_array(ring(Vector2(0.5, 0.45), 0.45, 0, 180, 20))
		"snake":        # three bends and a raised head
			p = ring(Vector2(0.15, 0.7), 0.15, 180, 180, 10)
			p.append_array(ring(Vector2(0.45, 0.7), 0.15, 180, -180, 10))
			p.append_array(ring(Vector2(0.75, 0.7), 0.15, 180, 180, 10))
			p.append_array(PackedVector2Array([Vector2(0.95, 0.85), Vector2(1.1, 0.7), Vector2(1.1, 0.0), Vector2(0.8, 0.12)]))
		"three":        # a small bow upon a big one
			p = ring(Vector2(0.38, 0.2), 0.2, 200, 235, 18)
			p.append_array(ring(Vector2(0.36, 0.68), 0.32, -80, 235, 26))
		"grow":         # a small bow, then one twice as big, with a point between them
			p = ring(Vector2(0.3, 0.16), 0.16, 190, 250, 18)
			p.append_array(ring(Vector2(0.32, 0.67), 0.36, -95, 245, 26))
		"glass":        # a ring and its handle
			p = ring(Vector2(0.4, 0.4), 0.32, 45, 360)
			p.append(Vector2(1.05, 1.05))
	return p


func vary(p: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	var rot := rng.randfn(0, deg_to_rad(9.0))
	var asp := exp(rng.randfn(0, 0.12))
	var sh := rng.randfn(0, 0.08)
	var d := QPointRecognizer.resample(p, 64)
	var ph := [rng.randf() * TAU, rng.randf() * TAU]
	for k in d.size():
		var u := float(k) / d.size()
		var q := Vector2(d[k].x * asp + sh * d[k].y, d[k].y / asp).rotated(rot)
		o.append(q + Vector2(sin(u * 11.0 + ph[0]), sin(u * 9.0 + ph[1])) * 0.03)
	var a := int(rng.randf() * 4)
	return o.slice(a, o.size() - int(rng.randf() * 5))


func _init() -> void:
	rng.seed = 5
	var a := OS.get_cmdline_user_args()
	var syms := GlyphShapes.all_symbols()
	var ids: Array = Array(a) if a.size() > 0 else ["dumbbell", "dumbbell_s", "stairs", "meander", "ribbon", "key", "ring_v", "crown", "bowtie", "gates", "trefoil", "cup_ring", "three_marks", "paw", "arrow_down", "plumb"]
	var q := QPointRecognizer.new(Tuning.f("casting.qscore_zero_rms"))
	var tm := {}
	for s: String in syms + ids:
		var base := GlyphShapes.build(s) if s in syms else cand(s)
		tm[s] = []
		for k in 8:
			tm[s].append(QPointRecognizer.make_cloud(base if k == 0 else vary(base), true))
	for s: String in ids + (syms if a.is_empty() else []):
		var base := GlyphShapes.build(s) if s in syms else cand(s)
		var rows := []
		for o: String in syms:
			if o == s:
				continue
			var obase := GlyphShapes.build(o)
			var sum := 0.0
			var top := 0.0
			for k in N_DRAW:
				var c1 := QPointRecognizer.make_cloud(vary(base), true)
				var c2 := QPointRecognizer.make_cloud(vary(obase), true)
				var b1 := INF
				var b2 := INF
				for t in tm[o]:
					b1 = minf(b1, q.cloud_match(c1, t, b1))
					b1 = minf(b1, q.cloud_match(QPointRecognizer.mirror_cloud(c1), t, b1))
				for t in tm[s]:
					b2 = minf(b2, q.cloud_match(c2, t, b2))
				var v := q.score_from_distance(minf(b1, b2))
				sum += v
				top = maxf(top, v)
			rows.append([sum / N_DRAW, top, o])
		rows.sort()
		rows.reverse()
		var line := "%-12s" % s
		for k in 6:
			line += "  %s %.2f(%.2f)" % [rows[k][2], rows[k][0], rows[k][1]]
		print(line)
	quit()
