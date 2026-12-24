extends "res://tests/campaign_hand.gd"
## Real campaign rooms, played by the scripted hand, photographed and counted. Not a suite and not a playtest.
##   BEATS     story beats, comma separated (data: AcademyCourse.ROOMS), default "2,3,6,15"
##   SECONDS   how long to play each (frame time), default 9
##   SHOTS     when to photograph, seconds, default "1,4,8"
##   SHOT_DIR  where the PNGs go (none: only count)
##   LANG_CODE a language code to play in
## Run: xvfb-run ... --fixed-fps 30 -- --probe campaign_frames
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Late := preload("res://tests/campaign_input_late.gd")
var _clock := 0.0


func _env(key: String, fallback: String) -> String:
	var v := OS.get_environment(key)
	return fallback if v.is_empty() else v


static func words(lines: PackedStringArray) -> int:
	var n := 0
	for line in lines:
		for bit in line.split(" ",false):
			for i in bit.length():
				if bit.unicode_at(i) > 64:
					n += 1
					break
	return n


func _process(dt: float) -> void:
	_clock += dt


func _ready() -> void:
	var lang := _env("LANG_CODE","en")
	if lang != "en":
		Loc.apply(lang)
	var early := Early.new()
	var late := Late.new()
	for text in _env("BEATS","2,3,6,15").split(","):
		var beat := int(text)
		var chapter := Course.STARTS.bsearch(beat,false)-1
		Save.set_value(Course.BOOK[chapter],beat-int(Course.STARTS[chapter]))
		var course := Course.new()
		add_child(course)
		course.start(false,false,-1,Course.PATHS[chapter])
		var d := course.trial
		current_beat = beat
		attach(d)
		d.yard.caster.capture_mouse = false
		_clock = 0.0
		stopped = false
		_film(d,beat,lang)
		var n := 0
		while not stopped and not d.finished:
			var plan: Dictionary = early.next(beat,d,n,d.clock) if beat < 16 else late.next(beat,d,n,d.clock)
			if plan.has("error"):
				break
			await act(d,plan)
			n += 1
		while not stopped:
			await get_tree().process_frame
		release_controls()
		course.queue_free()
		for i in 4:
			await get_tree().process_frame
	get_tree().quit()


func _film(d: CreatureDirector, beat: int, lang: String) -> void:
	var shots := _env("SHOTS","1,4,8").split_floats(",")
	var dest := OS.get_environment("SHOT_DIR")
	var limit := float(_env("SECONDS","9"))
	var frames_n := 0
	var total := 0
	var most := 0
	var kinds := {}
	while _clock < limit:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(d):
			return
		var lines: PackedStringArray = d._view.on_screen
		var count := words(lines)
		frames_n += 1
		total += count
		most = maxi(most,count)
		for line in lines:
			kinds[line] = true
		if not shots.is_empty() and _clock >= shots[0]:
			if dest != "":
				get_viewport().get_texture().get_image().save_png(dest.path_join("beat%02d_%s_%04.1f.png" % [beat,lang,shots[0]]))
			print("CALM_LINES ",JSON.stringify({"beat":beat,"at":shots[0],"words":count,"lines":lines}))
			shots.remove_at(0)
	print("CALM_WORDS ",JSON.stringify({"beat":beat,"mean":snappedf(float(total)/maxf(1,frames_n),0.1),"most":most,
		"different_lines":kinds.size(),"finished":d.finished}))
	stopped = true
