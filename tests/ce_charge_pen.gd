extends Node
# Inspect the two original charged packets and clean, independent lookalikes.
func _ready() -> void:
	_review.call_deferred()


func _review() -> void:
	var samples: Array = JSON.parse_string(OS.get_environment("ORDAN_PEN_SAMPLE"))
	for sample: Dictionary in samples:
		_packet(sample)
	_controls(samples)
	get_tree().quit(0)


func _packet(sample: Dictionary) -> void:
	var options: Dictionary = sample.opts
	var pen := Recognizer.new(options.symbols)
	var stroke := Stroke.from_net(sample.packet,Recognizer.READ_H)
	pen.debug = true
	var result := pen.recognize(stroke,options)
	print("READ ",JSON.stringify(result.to_dict()))
	print("CUT ",JSON.stringify(pen.last_debug))
	print("PARTS ",JSON.stringify(pen.last_parts))
	pen.debug = false
	var f := StrokeFeatures.new(stroke)
	for st: Dictionary in f.stops:
		if float(st.dur)<pen._comma or int(st.k1)>=f.last_k:
			continue
		var before := f.path(f.first_k,int(st.k0)-1)
		var after := f.path(int(st.k1)+1,f.last_k)
		var a: PackedVector2Array = after.pts
		var b: PackedVector2Array = before.pts
		var box := pen._bbox(b)
		var chord := a[-1]-a[0]
		var hold := pen._after_hold(after,before,stroke)
		var duration: float = after.ts[-1]-after.ts[0]
		var time_drawn: float = before.ts[-1]-before.ts[0]
		print("INK ",JSON.stringify({"stop":st,"before":b.size(),"closed":b[0].distance_to(b[-1])/box.size.length(),
			"box":box,"launch":chord,"after":a,"seconds":duration,"times":after.ts,
			"speed_ratio":chord.length()*time_drawn/(duration*before.len),"jump":pen._jump,"held":hold,
			"comma":not pen._is_tail_only(after,before,stroke)}))
		for lo in range(a.size()-3):
			for hi in range(maxi(lo+4,a.size()-2),a.size()+1):
				var g := a.slice(lo,hi)
				var delta := g[-1]-g[0]
				var length := GlyphShapes.length(g)
				if length<=0.0:
					continue
				print("SHAPE ",JSON.stringify({"from":lo,"until":hi,"fraction":delta.length()/chord.length(),
					"orthogonal":absf(chord.cross(g[-1]-a[0]))/chord.length_squared(),
					"arc":length,"line":delta.length()/length,"turn":rad_to_deg(chord.angle_to(delta)),
					"bow":Recognizer._bow_of(g),"bend":Recognizer._bend_of(g,length),"curve":Recognizer._half_bend(g),
					"read":pen._classify_tail(g,b,box,stroke.caster_screen)}))


func _controls(samples: Array) -> void:
	var pen := Recognizer.new(samples[0].opts.symbols)
	for pair: Array in [[["triangle"],"bolt",0.75],[["triangle"],"burst",0.75],[["triangle"],"wall",0.75],
			[["triangle","M"],"burst",0.0],[["triangle","M"],"bolt",0.0],[["triangle","M"],"bolt",0.75],
			[["barb"],"bolt",0.75],[["barb"],"burst",0.75],[["barb"],"wall",0.75],
			[["barb","M"],"burst",0.0],[["barb","M"],"bolt",0.0],[["barb","M"],"bolt",0.75],
			[["triangle","barb"],"burst",0.0],[["square"],"bolt",0.75]]:
		for n: int in [12,36]:
			var spec := {"symbols":pair[0],"size":0.34,"speed":1.65,"noise":0.12,"ending":pair[1],"charge_s":pair[2],"comma_s":0.75,"events":true}
			var control := StrokeSynth.new(n).draw(spec)
			var compared := pen.recognize(control,samples[1 if pair[0][0]=="barb" else 0].opts)
			print("CONTROL ",JSON.stringify([pair,n,compared.to_dict()]))
