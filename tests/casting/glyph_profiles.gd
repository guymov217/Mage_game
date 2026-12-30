extends SceneTree
## Measures what each symbol's line is made of as hands draw it, and writes data/glyph_profiles.json, which GlyphStructure
## reads (docs/tech/glyph_reading.md A16). Run it again after a change to a glyph's shape (after tools/gen_glyphs.gd):
##   godot --headless --path . --script res://tests/casting/glyph_profiles.gd
## Three hand models that share no drawing code, each symbol alone, and the templates. A range runs from the lowest to the
## highest over the hands of each hand's CUT .. 1 - CUT share, so one hand's odd drawing does not widen it.
const HumanHand := preload("res://tests/casting/human_hand.gd")
const PenHand := preload("res://tests/casting/pen_hand.gd")
const N := 90
const CUT := 0.02
const S := preload("res://scripts/casting/recognizer/glyph_structure.gd")


func _features(st: Stroke) -> PackedFloat32Array:
	var f := StrokeFeatures.new(Stroke.from_net(st.to_net(), Recognizer.READ_H))
	return S.features(QPointRecognizer.make_cloud(f.path(0, f.last_k)["pts"]).pts)


## The older way to draw a symbol (GlyphShapes.SINGLE_PASS), by the hands that draw the new one.
class OldWay extends StrokeSynth:
	func glyph_path(symbol: String, size_frac: float, noise: float, polarity: String, h: float) -> Dictionary:
		GlyphShapes.old_way = true
		var out := super.glyph_path(symbol, size_frac, noise, polarity, h)
		GlyphShapes.old_way = false
		return out


func _init() -> void:
	var lines := PackedStringArray()
	for sym: String in GlyphShapes.all_symbols():
		var ways := PackedStringArray([_way(sym, false)])
		if sym in GlyphShapes.SINGLE_PASS:
			ways.append(_way(sym, true))
		lines.append('    "%s": [%s]' % [sym, ", ".join(ways)])
	var out := FileAccess.open(S.PROFILES, FileAccess.WRITE)
	out.store_string('{\n  "_about": "What the line of each symbol is made of, as hands draw it, one row for each way it may be drawn: [lowest, highest]. MEASURED by tests/casting/glyph_profiles.gd, do not hand-edit. crossings: with itself; runs_y / runs_x: strokes up and down / left and right; gap: end to start over the diagonal; turn: degrees turned one way (net, absolute); bend: degrees turned in all; aspect: log2 of width over height.",\n  "symbols": {\n%s\n  }\n}\n' % ",\n".join(lines))
	out.close()
	print("wrote ", S.PROFILES)
	quit()


func _way(sym: String, old: bool) -> String:
	# (hands of their own for every symbol: one added later leaves the others' ranges as they were)
	var seed_v := hash(sym) % 100000 + (7 if old else 0)
	var careful = HumanHand.new(seed_v + 1)
	var typical = HumanHand.new(seed_v + 2)
	var synth := StrokeSynth.new(seed_v + 3)
	var pen = PenHand.new(seed_v + 4)
	if old:
		careful.synth = OldWay.new(seed_v + 5)
		typical.synth = OldWay.new(seed_v + 6)
		synth = OldWay.new(seed_v + 3)
	var sets := [[], [], [], [], []]
	for i in N:
		sets[0].append(_features(careful.draw({"symbol": sym, "level": 0.5})))
		sets[1].append(_features(typical.draw({"symbol": sym, "level": 1.0})))
		sets[2].append(_features(synth.draw({"symbol": sym, "polarity": ["normal", "normal", "reversed", "mirrored"][i % 4]})))
		if PenHand.LAUNCH.has(sym) and not old:
			sets[3].append(_features(pen.draw({"symbol": sym})))
	for flat: Array in GlyphBank.info(sym)["legacy_templates" if old else "templates"]:
		sets[4].append(S.features(QPointRecognizer.make_cloud(GlyphBank._unpack(flat)).pts))
	var spans := PackedStringArray()
	for k: int in S.PROFILE:
		var lo := INF
		var hi := -INF
		for group: Array in sets:
			if group.is_empty():
				continue
			var xs := []
			for f: PackedFloat32Array in group:
				xs.append(absf(f[k]) if k == S.F_TURN else f[k])
			xs.sort()
			var skip := int(xs.size() * CUT)
			lo = minf(lo, xs[skip])
			hi = maxf(hi, xs[xs.size() - 1 - skip])
		if k == S.F_TURN and lo < 1.0:
			lo = 0.0   # (a line that bends as far each way: drawn without a fault, its turning is nothing)
		spans.append('"%s": [%s, %s]' % [S.feature_name(k), snappedf(lo, 0.01), snappedf(hi, 0.01)])
	return "{%s}" % ", ".join(spans)
