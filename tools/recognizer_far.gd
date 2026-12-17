extends SceneTree
## Recognizer round 2: readings of strokes that are no symbol (circles, ellipses, scribbles), same CSV as
## recognizer_eval.gd:  godot --headless --path . --script res://tools/recognizer_far.gd -- <n per kind> <seed> <out.csv>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[1])
	var rec := Recognizer.new()
	rec.debug = true
	var lines: PackedStringArray = ["hand,sym,ending,i,got,conf,raw,runner,runner_conf,quality,us,got_ending,feat,gaps"]
	for kind: String in ["circle", "ellipse", "scribble", "smooth_scribble"]:
		for i in n:
			var pts := PackedVector2Array()
			var ctr := Vector2(rng.randf_range(500, 1100), rng.randf_range(300, 600))
			match kind:
				"circle", "ellipse":
					var rr := rng.randf_range(60.0, 200.0)
					var asp := 1.0 if kind == "circle" else rng.randf_range(0.45, 0.8)
					var rot := rng.randf_range(0.0, PI)
					var turns := rng.randf_range(0.97, 1.12)
					var a0 := rng.randf_range(0.0, TAU)
					var dirn := 1.0 if rng.randf() < 0.5 else -1.0
					var m := rng.randi_range(50, 110)
					for k in m + 1:
						var t := a0 + dirn * TAU * turns * float(k) / float(m)
						var v := Vector2(cos(t) * rr, sin(t) * rr * asp).rotated(rot)
						pts.append(ctr + v * (1.0 + rng.randfn(0.0, 0.02)))
				"scribble":
					var p := ctr
					var v := Vector2.RIGHT.rotated(rng.randf_range(0, TAU)) * 6.0
					for k in 120:
						v = (v.rotated(rng.randf_range(-0.9, 0.9)) * rng.randf_range(0.8, 1.2)).limit_length(12.0)
						p += v
						pts.append(p)
				"smooth_scribble":
					var p2 := ctr
					var hd := rng.randf_range(0, TAU)
					var w := 0.0
					for k in 140:
						w = clampf(w + rng.randfn(0.0, 0.08), -0.35, 0.35)
						hd += w
						p2 += Vector2.RIGHT.rotated(hd) * 7.0
						pts.append(p2)
			var st := Stroke.new()
			st.screen_size = Vector2(1600, 900)
			st.crosshair = st.screen_size * 0.5
			st.caster_screen = Vector2(800, 765)
			var dur := rng.randf_range(0.6, 1.2)
			for k in pts.size():
				st.add(pts[k], dur * float(k) / float(pts.size() - 1))
			st.released_at = dur + 0.01
			var res := rec.recognize(st)
			var g: RecognitionResult.Glyph = res.glyphs[0]
			var feat: String = str(rec.last_debug.get("feat", "")).replace(",", ";")
			lines.append("far,%s,burst,%d,%s,%.4f,%.4f,%s,%.4f,%d,%d,%s,%s,%s" % [kind, i, g.symbol, g.confidence, float(rec.last_debug.get("raw", -1.0)), g.runner_up, g.runner_up_confidence, res.quality, rec.last_us, res.ending, feat, str(rec.last_debug.get("gaps", ""))])
	var f := FileAccess.open(a[2], FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	quit()
