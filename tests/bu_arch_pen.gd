extends Node
# Inspect a single previously recorded packet and clean, independent lookalikes.
func _ready() -> void:
	_review.call_deferred()


func _review() -> void:
	var sample: Dictionary = JSON.parse_string(OS.get_environment("ORDAN_PEN_SAMPLE"))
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
		var pts: PackedVector2Array = f.path(int(st.k1)+1,f.last_k).pts
		print("INK ",JSON.stringify(pts))
		for k in range(maxi(5,pts.size()-14),pts.size()+1):
			var g := pts.slice(0,k)
			var r := pen._search(g,options.symbols,options,1.0)
			var c := QPointRecognizer.make_cloud(g)
			var a := pen.q.score_label(c,"omega")
			var b := pen.q.score_label(c,"C")
			var full := pen.q.recognize_cloud(r.base_cloud,{"labels":options.symbols,"strictness":1.0,"penalty":r.penalty,"exhaustive":true})
			print("FULL ",JSON.stringify([k,full.label,full.score,full.runner_up,full.runner_up_score]))
			print("RANK ",JSON.stringify([k,r.label,r.score,r.runner_up,r.runner_up_score,r.penalty,a.score,b.score,GlyphStructure.describe(r.feat)]))
	for label: String in ["omega","C","horseshoe"]:
		for n: int in [12,24,36]:
			var spec := {"symbols":["question",label],"size":0.24,"speed":1.8,"noise":0.16,"ending":"bolt","comma_s":0.65,"events":true}
			var control := StrokeSynth.new(n).draw(spec)
			var compared := pen.recognize(control,options)
			print("CONTROL ",JSON.stringify([label,n,compared.to_dict()]))
	get_tree().quit(0)
