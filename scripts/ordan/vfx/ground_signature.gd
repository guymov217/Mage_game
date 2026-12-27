extends RefCounted
## Relief around the working floor. A foreground upright and its lower
## answering figures share the owner's two instance buffers. All dimensions
## are in local metres once transformed. No scene nodes, lights or clocks.
const COLORS := preload("res://scripts/duel/school_style.gd").PALETTE
const Wake := preload("res://scripts/duel/mixed_wake.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SIDES := [-1.0, 1.0]
const CAP := 120

var first := ""
var second := ""
var _ink := Color.WHITE
var _rim := Color.WHITE
var _air := false
var _jaw := false
var _frame := Transform3D.IDENTITY
var _write: Callable
var _glow := 1.0
var _crest: Wake


static func valid(a: String, b: String) -> bool:
	return a in COLORS and (b.is_empty() or b in COLORS)


func _init(a: String, b: String) -> void:
	first = a
	second = b
	# Advanced mixed fields already carry a separate contact trace.
	if b in Wake.EDGES and (a == b or (a in Wake.Profile.NATIVE and b in Wake.Profile.NATIVE)):
		_crest = Wake.new(b, true)


## In a Rune, the existing carved plate reaches the true trigger edge.
## In a Raise the roots erupt as the surface opens, then stand just clear
## of the physical shaft. A warning pulls the whole rune pivot toward a foot.
func draw(write: Callable, radius: float, size: int, t: float, arrive: float, warn: float,
		flight: float, dim: float, rising: bool, low: bool) -> void:
	if arrive <= 0.01 or flight >= 1.0 or radius <= 0.0:
		return
	_write = write
	_glow = dim * (1.0 + warn * 0.45) * (1.0 - flight)
	var count := 4 if low else 4 + 2 * size
	var step := TAU / float(count)
	var body := minf(radius, 1.45)
	var up := minf(0.55 + 0.54 * body, 1.28)
	for i in count:
		var answering := not second.is_empty() and i % 2 == 1
		var sc := second if answering else first
		_ink = Color(COLORS[sc][0])
		_rim = Color(COLORS[sc][1])
		_air = sc == "air"
		_jaw = answering and sc == "necromancy" and first == sc
		var wind := t * 3.2 + float(i) * 2.4
		var beat := 0.5 + 0.5 * sin(wind)
		var dist := (1.025 if rising else (0.55 if answering else 0.705)) * radius
		var ang := step * (float(i) + 0.35) + 0.18 * flight
		var axis := Basis(UP, ang)
		var h := arrive * (1.0 - flight)
		var span := minf(body, up) * (0.90 if answering else 1.0)
		var lift := up * (0.76 if answering else 1.0 + 0.08 * beat) * (1.0 + 0.42 * warn)
		var foot := axis.z * dist + UP * (0.009 + 0.32 * flight)
		var depth := span * (0.43 if rising else 0.85)
		_frame = Transform3D(axis * Basis.from_scale(Vector3(span, lift, depth) * h), foot)
		# A dark foundation and an inlaid stroke keep the filigree readable
		# when the same hue is already bright on the floor.
		_box(Vector3(0, 0.018, 0), Vector3(0.29, 0.054, 0.15), _ink.darkened(0.42))
		_box(Vector3(0, 0.05, 0.018), Vector3(0.20, 0.023, 0.13), _rim, 0.68)
		if answering and _crest != null and not _jaw:
			_answer(beat)
		else:
			_figure(sc, wind, beat)
	_write = Callable()


func _box(p: Vector3, dims: Vector3, c: Color, e := 0.0, tilt := 0.0) -> void:
	var axis := _frame.basis * Basis(Z, tilt) * Basis.from_scale(dims)
	_write.call(_frame * p, axis, c, 0.0 if _air else e * _glow)


## Bevelled strokes join in a vertical plane. An independent Z offset
## leaves a little space between the vanes of feathers, leaves and wings.
func _link(a: Vector2, b: Vector2, w: float, c: Color, e := 0.0, z := 0.0) -> void:
	var p := (a + b) * 0.5
	_box(Vector3(p.x, p.y, z), Vector3(a.distance_to(b) + w * 0.35, w, w * 1.18), c, e, (b - a).angle())


func _gem(x: float, y: float, s: float, k := 1.35) -> void:
	_box(Vector3(x, y, 0.04), Vector3.ONE * s, _rim, k, PI * 0.25)


## Two matching schools grow opposed wings from a shared jewel. A
## different second glyph unfurls its own wake across a short standard.
## At most twelve strokes in place of one figure, also on low detail.
func _answer(beat: float) -> void:
	var h := 0.195 + 0.044 * beat
	if first == second:
		_link(Vector2(0, 0.04), Vector2(0, h), 0.058, _ink, 0.4)
		for side: float in SIDES:
			var root := Vector2(0, h)
			for i in 5:
				var p := _crest.sample(float(i + 1) / 5.0)
				var tip := Vector2(side * p.x * 0.016, h + p.x * 0.006 + p.y * 0.015)
				_link(root, tip, 0.04, _rim if i == 4 else _ink, 0.65 + i * 0.14)
				root = tip
		_gem(0, h, 0.092)
	else:
		var last := Vector2(-0.135, h)
		_link(Vector2(0, 0.045), last, 0.05, _ink)
		for i in range(1, _crest.points.size()):
			var p := _crest.points[i]
			var tip := Vector2(-0.135 + p.x * 0.022, h + p.y * 0.016)
			_link(last, tip, 0.043, _rim if i % 2 == 0 else _ink, 0.85)
			last = tip
		_gem(last.x, last.y, 0.067)


## At most twelve strokes per figure. Identity comes from silhouette and
## motion even when both schools have similar colours.
func _figure(sc: String, phase: float, beat: float) -> void:
	var f := 0.035 * sin(phase)
	match sc:
		"fire":
			# Three tongues fold into a rising cinder.
			for s: float in SIDES:
				_link(Vector2(0.07*s, 0.055), Vector2(0.14*s + f, 0.21 - s*f), 0.064, _ink, 0.85)
			_link(Vector2(0, 0.065), Vector2(-f, 0.23), 0.104, _ink, 0.95)
			_link(Vector2(-f, 0.22), Vector2(f, 0.35 + f), 0.067, _rim, 1.25)
			_gem(f, 0.435 + f, 0.041)
		"water":
			for s: float in SIDES:
				var crest := Vector2(0.09*s, 0.28 + s*f)
				_link(Vector2(0, 0.055), crest, 0.066, _ink, 0.6)
				_link(crest, Vector2(0.18*s, 0.26 + s*f), 0.043, _rim, 1.2)
				_gem(0.19*s, 0.15 + s*f, 0.048)
			_gem(0, 0.37 + f, 0.076)
		"earth":
			for i in 3:
				var h := (0.32 if i == 1 else 0.15 + i*0.023) + f
				var x := (i - 1)*0.138
				_box(Vector3(x, h*0.5+0.045, 0), Vector3(0.128, h, 0.17), _ink, 0, x)
				_box(Vector3(x*0.84, h+0.06, 0), Vector3(0.125, 0.033, 0.165), _rim, 0.89, x)
		"air":
			# Open, pale, non-emissive gusts.
			for i in 3:
				var h := 0.11 + i*0.115
				var x := 0.048*sin(phase+i)
				_link(Vector2(-0.165+x, h), Vector2(0.082+x, h+0.043), 0.044, _rim)
				_link(Vector2(0.082+x, h+0.043), Vector2(0.145+x, h+0.10), 0.036, _ink)
		"ice":
			_link(Vector2(0, 0.067), Vector2(0, 0.405+f), 0.067, _rim, 1.25)
			for s: float in SIDES:
				_link(Vector2(0, 0.135), Vector2(0.152*s, 0.278), 0.062, _ink, 0.85)
				_link(Vector2(0.103*s, 0.225), Vector2(0.099*s, 0.321), 0.034, _rim, 1.15)
				_gem(0.151*s, 0.28, 0.045)
		"telekinesis":
			# A square of detached stone between curled fingers.
			_box(Vector3(0, 0.276+f, 0), Vector3.ONE*0.126, _ink, 0.72, phase*0.35)
			for s: float in SIDES:
				_link(Vector2(0.05*s, 0.085), Vector2(0.17*s, 0.167+f), 0.05, _ink, 0.89)
				_link(Vector2(0.17*s, 0.167+f), Vector2(0.19*s, 0.29+f), 0.042, _rim, 1.18)
		"blades":
			for s: float in SIDES:
				var hilt := Vector2(-0.09*s, 0.105)
				_link(hilt, Vector2((0.135+f)*s, 0.37), 0.06, _ink, 0.0, s*0.041)
				_link(hilt-Vector2(0.065, -0.04*s), hilt+Vector2(0.065, -0.04*s), 0.032, _rim, 0.9, s*0.041)
				_gem((0.135+f)*s, 0.37, 0.045)
		"lightning":
			var bend := Vector2(-0.077+f, 0.25)
			_link(Vector2(-0.08, 0.06), Vector2(0.062, 0.24), 0.068, _ink, 0.96)
			_link(Vector2(0.062, 0.24), bend, 0.052, _rim, 1.4)
			_link(bend, Vector2(0.087, 0.418), 0.061, _ink, 1.2)
			_link(Vector2(0, 0.332), Vector2(0.16, 0.31+f), 0.032, _rim, 1.24)
			_gem(0.087, 0.418, 0.048)
		"levitation":
			for i in 3:
				var h := 0.075 + i*0.128 + beat*0.048
				var w := 0.15 - 0.025*i
				for s: float in SIDES:
					_link(Vector2(w*s, h), Vector2(0, h+0.086), 0.045, _rim if i==2 else _ink, 0.75+0.2*i)
		"metal":
			for s: float in SIDES:
				var end := Vector2((0.14-f)*s, 0.288)
				_link(Vector2(0.061*s, 0.075), end, 0.088, _ink)
				_link(end, Vector2((0.08-f)*s, 0.33), 0.052, _rim, 0.9)
			_box(Vector3(f, 0.434, 0), Vector3(0.29, 0.048, 0.056), _rim, 1.07, 2.1*f)
		"psychic":
			for s: float in SIDES:
				for j: float in SIDES:
					_link(Vector2(0.207*s, 0.23), Vector2(0, 0.23 + j*(0.138+f)), 0.041, _ink, 0.85)
			_gem(1.65*f, 0.23, 0.086)
		"shadow":
			# A jagged silhouette pinned by a descending nail.
			for i in 3:
				_box(Vector3(0.089*(i-1), 0.125, 0), Vector3(0.08, 0.16+0.046*i, 0.085), _ink, 0.0, -0.37)
			_box(Vector3(-0.03, 0.29+f, 0.05), Vector3(0.049, 0.28, 0.043), _rim, 0.94, 0.38)
			_box(Vector3(-0.08, 0.412+f, 0.05), Vector3(0.143, 0.043, 0.062), _rim, 1.22, 0.38)
		"necromancy":
			# Alternate a claw and a chattering death mask on the double.
			# Both fit the original twelve-stroke relief budget.
			if _jaw:
				_box(Vector3(0,0.292,0), Vector3(0.32,0.195,0.142), Color("d8c29c"))
				_box(Vector3(0,0.401,0), Vector3(0.232,0.079,0.126), Color("fff1d3"))
				_box(Vector3(0,0.129+0.028*beat,0.014), Vector3(0.22,0.063,0.128), _rim,0.44)
				_box(Vector3(0,0.22,0.083), Vector3(0.047,0.062,0.04),Color("102127"),0.0,PI*0.25)
				for s: float in SIDES:
					_box(Vector3(0.083*s,0.299,0.081), Vector3(0.102,0.083,0.05),Color("132332"),0.0,s*0.23)
					_box(Vector3(0.077*s,0.297,0.114), Vector3(0.043,0.039,0.022),Color("65ffb4"),1.13+0.33*beat)
					_box(Vector3(0.124*s,0.218,0.046), Vector3(0.052,0.106,0.068),_ink,0.69,s*0.25)
					_box(Vector3(0.054*s,0.185,0.065), Vector3(0.043,0.053,0.048),_rim,0.37)
			else:
				_link(Vector2(-0.015,0.043),Vector2(0.012,0.144),0.082,Color("647865"))
				_box(Vector3(0.01,0.18,0),Vector3(0.198,0.099,0.115),Color("dbd9b8"),0.16)
				for i in 4:
					var x := (i-1.5)*0.057
					var curl := 0.5+0.5*sin(phase+i*0.43)
					var mid := Vector2(x*(1.55-0.37*curl),0.325+0.03*sin(i*1.46)-0.029*curl)
					var tip := mid + Vector2(x*(0.52-1.26*curl),0.091-0.051*curl)
					_link(Vector2(x,0.217),mid,0.048,_rim,0.51)
					_link(mid,tip,0.037,Color("65ffb4"),0.72+curl*0.43,0.026)
				var thumb := Vector2(-0.185+f,0.207)
				_link(Vector2(-0.071,0.161),thumb,0.059,_rim,0.52)
				_link(thumb,thumb+Vector2(0.019+0.023*beat,0.058),0.041,_ink,1.13,0.021)
		"life":
			for s: float in SIDES:
				_link(Vector2(0, 0.057), Vector2(0.158*s, 0.194), 0.067, _ink)
				_link(Vector2(0.158*s, 0.194), Vector2(0.145*s, 0.297+f), 0.064, _ink)
				_link(Vector2(0.145*s, 0.297+f), Vector2(0.055*s, 0.237+f), 0.043, _rim, 1.02)
			_gem(0, 0.363+f, 0.089)
		"blood":
			for i in 4:
				_gem(0.064*sin(phase+i), 0.088+0.076*i, 0.043, 0.8)
			_box(Vector3(0, 0.381+f, 0), Vector3.ONE*0.132, _ink, 0.82, 0.785)
			_gem(0, 0.382+f, 0.051)
		"arcane":
			for s: float in SIDES:
				var side := Vector2((0.14+f)*s, 0.267)
				_link(Vector2(0, 0.085), side, 0.049, _ink, 1.0)
				_link(side, Vector2(0, 0.438), 0.049, _rim, 1.33)
				_link(Vector2(0.149*s, 0.073), Vector2(0.074*s, 0.163), 0.037, _ink, 1.1)
			_gem(0, 0.266, 0.069)
		"time":
			for i in 2:
				_box(Vector3(0, 0.082+0.315*i, 0), Vector3(0.287, 0.046, 0.082), _ink)
			for s: float in SIDES:
				_link(Vector2(0.11*s, 0.107), Vector2(-0.11*s, 0.383), 0.033, _rim, 0.85)
			_gem(0, 0.224-f*2.5, 0.057)
		"gravity":
			for i in 3:
				var h := 0.177 + 0.11*i - 0.04*beat
				for s: float in SIDES:
					_link(Vector2((0.09 + i*0.044)*s, h), Vector2(0, h-0.076), 0.043, _ink, 0.7+i*0.14)
			_gem(0, 0.097, 0.084)
		"space":
			for s: float in SIDES:
				var offset := 0.113*s
				_box(Vector3(offset, 0.24+s*f, 0), Vector3(0.049, 0.305, 0.074), _ink, 0.92)
				_box(Vector3(0.064*s, 0.393+s*f, 0), Vector3(0.147, 0.045, 0.072), _rim, 1.23)
				_gem(-s*0.176, 0.197+s*f, 0.05)
		"alchemy":
			# The twin glass boots of the immobilising field.
			for s: float in SIDES:
				_box(Vector3(s*0.087, 0.166, 0), Vector3(0.102, 0.20, 0.113), _ink, 0.57)
				_box(Vector3(s*0.13, 0.085, 0), Vector3(0.142, 0.086, 0.151), _ink, 0.82)
				_box(Vector3(s*0.087, 0.268, 0), Vector3(0.143, 0.039, 0.148), _rim, 1.0)
				_gem(s*0.084, 0.358+s*f, 0.046)
		"size":
			for i in 3:
				var r := (0.108 - 0.027*i) * (1.0 + f*2.5)
				_box(Vector3(-0.119 + i*0.117, 0.132 + i*0.11, 0), Vector3.ONE*r, _ink, 0.75)
			_link(Vector2(-0.12, 0.30), Vector2(-0.056, 0.38), 0.036, _rim, 1.12)
			_link(Vector2(-0.056, 0.38), Vector2(-0.12, 0.39), 0.036, _rim, 1.12)
			_link(Vector2(-0.056, 0.38), Vector2(-0.034, 0.30), 0.036, _rim, 1.12)
		"illusion":
			for s: float in SIDES:
				var x := (0.097+f)*s
				_box(Vector3(x, 0.226, -s*0.052), Vector3(0.142, 0.248, 0.036), _ink, 0.69, -0.19*s)
				_box(Vector3(x, 0.28, 0.09), Vector3(0.085, 0.034, 0.031), _rim, 1.25, 0.2*s)
				_gem(x, 0.401-s*f, 0.054)
		"sound":
			for i in 5:
				var h := 0.106 + 0.224*absf(sin(phase+i*0.76))
				var x := (i-2)*0.078
				_box(Vector3(x, 0.05+h*0.5, 0), Vector3(0.054, h, 0.062), _ink, 0.7)
				_gem(x, 0.09+h, 0.042)
		"nature":
			_link(Vector2(0, 0.045), Vector2(f, 0.381), 0.053, _ink)
			for s: float in SIDES:
				_link(Vector2(0, 0.189+s*0.04), Vector2(s*0.154+f, 0.276+s*0.047), 0.081, _ink, 0.58)
				_link(Vector2(0, 0.075), Vector2(0.19*s, 0.031), 0.043, _rim, 0.75)
			_gem(f, 0.394, 0.084)
		"light":
			for i in 4:
				_box(Vector3(0, 0.268, 0), Vector3(0.389, 0.044, 0.051), _ink, 0.95, PI*0.25*i+phase*0.19)
			_gem(0, 0.268, 0.136, 1.38)
		"animation":
			_box(Vector3(0, 0.427, 0), Vector3(0.315, 0.042, 0.068), _ink, 0, f*4.0)
			for s: float in SIDES:
				var hand := Vector2(0.119*s, 0.224+f*s)
				_link(Vector2(0.12*s, 0.423), hand, 0.022, _rim, 0.88)
				_link(hand, Vector2(0, 0.141), 0.048, _ink)
			_gem(0, 0.251, 0.086)
			_box(Vector3(0, 0.128, 0), Vector3(0.086, 0.147, 0.09), _ink)
		"beasts":
			_link(Vector2(-0.12, 0.069), Vector2(0.077, 0.15), 0.087, _ink)
			_link(Vector2(0.077, 0.15), Vector2(-0.037+f, 0.296), 0.076, _ink)
			_box(Vector3(0.007+f, 0.32, 0), Vector3(0.163, 0.105, 0.127), _ink)
			for s: float in SIDES:
				_link(Vector2(0.065*s+f, 0.358), Vector2(0.117*s+f, 0.438), 0.038, _rim, 0.96)
			_gem(0.049+f, 0.327, 0.047)
		"chaos":
			for i in 3:
				var a := phase*0.42 + TAU/3.0*i
				_box(Vector3(cos(a)*0.127, 0.25+sin(a)*0.127, 0), Vector3.ONE*0.092, _ink, 0.82, -a)
			_gem(0, 0.25, 0.098)
