extends Node
## Diagnostic only. godot --headless --path . --fixed-fps 120 -- --probe glyph_fidelity
## GLYPH_LEVEL=1 (ordinary mouse), GLYPH_N=1 samples, GLYPH_SEED=20261226,
## GLYPH_PAIRS=bolt,beam (all / none / comma-separated list), GLYPH_OUT=<output.jsonl>.
## GLYPH_PAIR_CUE=1 adds a second pass for pair/beam using the same hand,
## modeling a wait for the ring plus reaction time. The guess stays separate.
## GLYPH_LIVE_HOLD=1 also samples the live HUD at 16 Hz during the final second.
## Read means ordered recognition. Delivered means the outgoing spell matched
## including payload. Clean excludes ambiguous mixtures too. No damage test.
const Replay := preload("res://tests/casting/glyph_replay.gd")
var _groups := {}
var _misses := {}
var _bad_input := 0
var _out: FileAccess


func _record(group: String, row: Dictionary) -> void:
	row.group = group
	if _out:
		_out.store_line(JSON.stringify(row))
	var stats: Dictionary = _groups.get(group,{"n":0,"read":0,"delivered":0,"clean":0,"wrong_final":0,"wrong_glyph":0,"bolt_as_ray":0,"ray_as_bolt":0,"no_cast":0,
		"closed_wrong":0,"beam_without_ring":0,"early_bolt":0,"late_bolt":0})
	stats.n += 1
	stats.read += int(row.read_ok)
	stats.delivered += int(row.delivered)
	stats.clean += int(row.clean)
	stats.no_cast += int(row.sent == 0)
	if row.status in ["no_press","duplicate","no_cast"]:
		_bad_input += 1
	if row.has("read"):
		var read: Array = row.read
		stats.wrong_final += int(read[2] != row.form)
		stats.wrong_glyph += int(read[0] != row.subject or read[1] != row.payload)
		stats.bolt_as_ray += int(row.form == "bolt" and read[2] == "beam")
		stats.ray_as_bolt += int(row.form == "beam" and read[2] == "bolt")
		if row.form in ["bolt","beam"]:
			stats.closed_wrong += int(float(row.hold) >= 1.0 and read[2] != "beam")
			stats.beam_without_ring += int(float(row.hold) < 1.0 and read[2] == "beam")
			if row.form == "beam" and read[2] == "bolt":
				var early := float(row.tail.dwell) < Tuning.f("casting.beam_hold_s")
				stats.early_bolt += int(early)
				stats.late_bolt += int(not early)
	_groups[group] = stats
	if row.clean:
		return
	var got: Array = row.get("actual",[])
	var why: String = row.status if got.is_empty() else "%s>%s/%s %s"%[got[0],got[1],got[2],row.quality]
	var key := "%s>%s/%s -> %s"%[row.subject,row.payload,row.form,why]
	if not _misses.has(key):
		if _misses.size()<15:
			print("GLYPH_MISS ",group," seed=",row.seed," ",key)
		_misses[key] = 0
	_misses[key] += 1


func _ready() -> void:
	var base := int(OS.get_environment("GLYPH_SEED")) if OS.has_environment("GLYPH_SEED") else 20261226
	var n := maxi(1,int(OS.get_environment("GLYPH_N")))
	var level := clampf(float(OS.get_environment("GLYPH_LEVEL")),0.0,2.0) if OS.has_environment("GLYPH_LEVEL") else 1.0
	var pair_option := OS.get_environment("GLYPH_PAIRS")
	var pair_cue := OS.get_environment("GLYPH_PAIR_CUE") == "1"
	var live_hold := OS.get_environment("GLYPH_LIVE_HOLD") == "1"
	var forms := Grammar.ending_ids()
	var pairs: Array = ["bolt","beam"]
	if pair_option == "all":
		pairs = forms
	elif pair_option == "none":
		pairs = []
	elif pair_option != "":
		pairs = Array(pair_option.split(",",false))
	for form: String in pairs:
		if not forms.has(form):
			push_error("Unknown ending "+form)
			get_tree().quit(2)
			return
	if OS.has_environment("GLYPH_OUT"):
		_out = FileAccess.open(OS.get_environment("GLYPH_OUT"),FileAccess.WRITE)
		if not _out:
			push_error("Cannot write GLYPH_OUT")
			get_tree().quit(2)
			return
	var symbols := GlyphBank.launch_symbols()+GlyphBank.academy_symbols()
	var begin := clampi(int(OS.get_environment("GLYPH_START")),0,symbols.size())
	var stop := clampi(int(OS.get_environment("GLYPH_END")),begin,symbols.size()) if OS.has_environment("GLYPH_END") else symbols.size()
	var start := Time.get_ticks_msec()
	var count := 0
	for first: String in symbols.slice(begin,stop):
		for i in n:
			# One fresh court per first symbol. Every sample also resets the
			# player's resources so a prior release cannot change this result.
			var player := Replay.new(self)
			player.sample_ring = live_hold
			for form: String in forms:
				var sample_seed := hash([base,first,form,i])
				_record("single/"+form,player.draw(first,"",form,sample_seed,level))
				count += 1
			# Same imperfect flick, once released promptly and once held
			# until the ring plus the player's reaction time. Keep the blind
			# Beam timings in the ordinary matrix above separate.
			var held_seed := hash([base,first,"ring",i])
			_record("ring/bolt",player.draw(first,"","bolt",held_seed,level,{"release_in_motion":false,"dwell_s":0.12}))
			_record("ring/beam",player.draw(first,"","beam",held_seed,level,{"beam_cue":true}))
			count += 2
			for second: String in symbols:
				for form: String in pairs:
					var sample_seed := hash([base,first,second,form,i])
					_record("pair/"+form,player.draw(first,second,form,sample_seed,level))
					count += 1
					if pair_cue and form == "beam":
						_record("pair_cue/beam",player.draw(first,second,form,sample_seed,level,{"beam_cue":true}))
						count += 1
			player.close()
			player = null
			await get_tree().process_frame
		if _out:
			_out.flush()
		print("GLYPH_PROGRESS ",first," ",count)
	if _out:
		_out.close()
	print("GLYPH_SUMMARY ",JSON.stringify({"symbols":symbols.size(),"begin":begin,"end":stop,"forms":forms,"pairs":pairs,"level":level,
		"pair_cue":pair_cue,"live_hold":live_hold,"n":n,"seed":base,"drawings":count,"input_errors":_bad_input,"groups":_groups,"elapsed_ms":Time.get_ticks_msec()-start}))
	get_tree().quit(0 if _bad_input==0 and count>0 else 1)
