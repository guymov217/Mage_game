extends BotEyes
## The Rector sees the SAME ribbon as her camera. Its path is compared with
## prefixes of the canonical gestures. No access to the player's recognition
## result, pending spell, stroke timestamps, mouse buttons or planned ending.

const SAMPLES := 21
static var _templates := {}
var allowed := []
var tell_frac := 0.60
var _last := -1
var _serial := 0
var _next := 0.0
var _shown := ""
var _saw_at := 0.0


func _init(delay: float, symbols: Array, tell: float) -> void:
	super(delay)
	allowed = symbols.duplicate()
	tell_frac = tell
	for symbol: String in allowed:
		if _templates.has(symbol):
			continue
		var raw := GlyphShapes.build(symbol)
		var rows := []
		for percent in [30,40,50,55,60,65,70,80,90,100]:
			var cut := float(percent)/100.0
			rows.append({"cut":cut,"points":_resample(raw,cut)})
		_templates[symbol] = rows


## Equal distance along the ink, normalized for size but never rotated or
## mirrored. Repeated samples while the player hesitates carry no evidence.
static func _resample(path: PackedVector2Array, fraction: float) -> PackedVector2Array:
	var marks := PackedFloat32Array([0.0])
	var out := PackedVector2Array()
	for i in range(1,path.size()):
		marks.append(marks[i-1]+path[i-1].distance_to(path[i]))
	var span := marks[-1]*fraction
	if span<0.001:
		return out
	var j := 1
	var bounds := Rect2(path[0],Vector2.ZERO)
	for n in SAMPLES:
		var x := span*n/(SAMPLES-1)
		while j<marks.size()-1 and marks[j]<x:
			j += 1
		var f := (x-marks[j-1])/maxf(0.00001,marks[j]-marks[j-1])
		var p := path[j-1].lerp(path[j],f)
		bounds = bounds.expand(p)
		out.append(p)
	var width := maxf(0.001,maxf(bounds.size.x,bounds.size.y))
	for n in SAMPLES:
		out[n] = (out[n]-bounds.get_center())/width
	return out


func read_path(path: PackedVector2Array) -> String:
	if path.size()<7:
		return ""
	var points := _resample(path,1.0)
	if points.is_empty():
		return ""
	var best := INF
	var runner_up := INF
	var school := ""
	var progress := 0.0
	for symbol: String in allowed:
		var score := INF
		var cut := 0.0
		for row: Dictionary in _templates[symbol]:
			var shape: PackedVector2Array = row.points
			if shape.size()!=SAMPLES:
				continue
			var error := 0.0
			for k in SAMPLES:
				error += points[k].distance_squared_to(shape[k])
				if error>=score or error>=runner_up:
					break
			if error<score:
				score = error
				cut = row.cut
		if score<best:
			runner_up = best
			best = score
			school = GlyphBank.school_of(symbol)
			progress = cut
		elif score<runner_up:
			runner_up = score
	if progress<tell_frac or best>SAMPLES*0.021 or runner_up-best<SAMPLES*0.004:
		return ""
	return school


## BotEyes.see checks line of sight, readable range and fog before this
## method, and queues this exact snapshot for the full reaction interval.
func observe(now: float, sighting: Dictionary) -> Dictionary:
	var foe: Dictionary = sighting.foe
	if not foe.is_empty():
		# Even a wrongly tinted trace is read by geometry alone. A charged
		# orb is a tell in its own right but cannot disclose the answer.
		foe.colors = []
		foe.pair = ""
		if not foe.orb.is_empty():
			foe.orb = {"visible":true}
		if foe.drawing and is_instance_valid(enemy_input) and is_instance_valid(enemy_input.trace):
			var trace := enemy_input.trace
			if trace.get_instance_id()!=_last:
				_last = trace.get_instance_id()
				_serial += 1
				_shown = ""
				_next = now
			if _shown=="" and now>=_next and trace.part_count()==1:
				_next = now+0.04
				_shown = read_path(trace.pts)
				if _shown!="":
					_saw_at = now
			if _shown!="":
				foe.glyph = _shown
				foe.mark = _serial
				foe.visible_at = _saw_at
	return super.observe(now,sighting)
