extends Node
# Only decoded packets and their own complete recognition options enter this probe.
func _ready() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var packets: Array = JSON.parse_string(OS.get_environment("ORDAN_CY_GLOBAL"))
	for entry: Dictionary in packets:
		var opts: Dictionary = entry.opts
		var reader := Recognizer.new(opts.symbols)
		var stroke := Stroke.from_net(entry.packet, Recognizer.READ_H)
		reader.debug = true
		var seen := reader.recognize(stroke, opts)
		print("GLOBAL ", JSON.stringify(seen.to_dict()))
		print("CUT ", JSON.stringify(reader.last_debug))
		reader.debug = false
		if OS.get_environment("ORDAN_CY_CUTS") == "1":
			_measure(reader, stroke, opts)
	_controls(packets[0].opts)
	get_tree().quit(0)


func _measure(pen: Recognizer, stroke: Stroke, opts: Dictionary) -> void:
	var f := StrokeFeatures.new(stroke)
	var strict: float = Tuning.f("casting.head_hit_error_scale") if opts.head_hit else 1.0
	for st: Dictionary in f.stops:
		if float(st.dur) < pen._comma or int(st.k0) <= f.first_k or int(st.k1) >= f.last_k:
			continue
		var before := f.path(f.first_k,int(st.k0)-1)
		var after := f.path(int(st.k1)+1,f.last_k)
		var a: PackedVector2Array = after.pts
		var b: PackedVector2Array = before.pts
		var total: float = after.len
		var box := pen._bbox(b)
		var v := a[-1] - a[0]
		var angle: Array = []
		var coords: Array = []
		for j in a.size():
			coords.append([a[j].x,a[j].y])
			if j > 0:
				var step := a[j] - a[j-1]
				angle.append([step.length(),rad_to_deg(v.angle_to(step)),v.cross(a[j]-a[0])/v.length_squared()])
		var corners := pen._corners(a,after.cum,total)
		print("INK ",JSON.stringify({"stop":st,"points":coords,"angles":angle,"times":Array(after.ts),"before":before.len,"dt":before.ts[-1]-before.ts[0],
			"size":box.size.length(),"total":total,"chord":v.length(),"curve":Recognizer._half_bend(a),"bow":Recognizer._bow_of(a),
			"bend":Recognizer._bend_of(a,total),"jump":pen._jump,"held":pen._after_hold(after,before,stroke),
			"comma":not pen._is_tail_only(after,before,stroke),"box":box,"strict":strict,"corners":corners,
			"rise":pen._speed_jump(after.vs,after.cum,total),"nova":pen._nova_cut(a,after.cum,total),"ring":pen._ring_centre(a)}))
		for i in range(0,a.size()-3):
			var sub := a.slice(i)
			var end := pen._classify_tail(sub,b,box,stroke.caster_screen)
			if a.size() < 19:
				print("THROW ",JSON.stringify([i,end,pen._single_arc(a,i,v),Recognizer._bow_of(sub),
					Recognizer._bend_of(sub,GlyphShapes.length(sub)),Recognizer._half_bend(sub)]))
			if i < 4 or sub.size() < 6:
				continue
			var core := a.slice(0,i+1)
			var rect := pen._bbox(core)
			var g := pen._search(core,opts.symbols,opts,strict)
			print("RIM ",JSON.stringify({"cut":i,"dist":after.cum[i],"end":core[-1].distance_to(core[0])/rect.size.length(),
				"turn":pen._turn_at(corners,i),"rings":pen._rings(a,i),"clear":pen._clears(sub,rect),
				"enclose":pen._encloses(sub,core),"curl":pen._curls_on(a,i),
				"read":[g.label,g.score,g.runner_up,g.runner_up_score]}))
			if pen._rings(a,i) and pen._clears(sub,rect):
				var broad := pen._search(core,opts.symbols,opts,strict,[],0,0.0,opts.symbols.size()*2)
				var exhaustive := pen.q.recognize_cloud(QPointRecognizer.make_cloud(core),{"labels":opts.symbols,"exhaustive":true,"strictness":strict,"penalty":broad.penalty})
				print("WIDE ",JSON.stringify({"cut":i,"all":[broad.label,broad.score,broad.runner_up,broad.runner_up_score],
					"full":[exhaustive.label,exhaustive.score,exhaustive.runner_up,exhaustive.runner_up_score]}))


func _controls(opts: Dictionary) -> void:
	var pen := Recognizer.new(opts.symbols)
	for item: Array in [[["barb"],"bolt",0.75],[["barb"],"wall",0.75],[["barb","M"],"burst",0.0],
			[["three_arcs","heart"],"nova",0.0],[["three_arcs","spiral"],"bolt",0.0],[["three_arcs","eye"],"bolt",0.0]]:
		var spec := {"symbols":item[0],"size":0.34,"speed":1.65,"noise":0.12,"ending":item[1],"charge_s":item[2],"comma_s":0.75,"events":true}
		var control := StrokeSynth.new(12).draw(spec)
		var reading := pen.recognize(control,opts)
		print("CONTROL ",JSON.stringify([item,reading.to_dict()]))
