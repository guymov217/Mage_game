extends "res://tests/campaign_hand.gd"
## Real campaign rooms, played by the scripted hand, photographed and counted. Not a suite and not a playtest.
##   BEATS     story beats, comma separated (data: AcademyCourse.ROOMS), default "2,3,6,15"
##   SECONDS   how long to play each (frame time), default 9
##   SHOTS     when to photograph, seconds, default "1,4,8"
##   SHOT_DIR  where the PNGs go (none: only count)
##   LANG_CODE a language code to play in
##   TELLS     also photograph this many threats, each move once, a third of a second into its warning
##   FILM      1: draw every frame (for --write-movie), read each card and lesson at three words a second and act only then
##   SCALE_3D  the room's own render scale in a film (1 when absent), for slow software rendering. The words stay sharp
##   AFTER     photograph this many seconds after the room was won or lost instead, and stop after the last
##   TRIALS    1: the creature of that beat, but in the free trials
##   FORCE     win, lose or die: end the room after the first spell instead of playing it (layout photographs of the endings)
##   FROM      in a film, leave the room undrawn until this second (the part before it is cut away)
##   TAB       1: hold Tab once the opening is over
##   IDLE      1: read the opening, then only look and step aside, to see what the creature does by itself
## Run: xvfb-run ... --fixed-fps 30 -- --probe campaign_frames
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Late := preload("res://tests/campaign_input_late.gd")
const WARM := 0.3   # seconds drawn before each photograph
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
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().scaling_3d_scale = float(_env("SCALE_3D","1"))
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
		if _env("TRIALS","") != "":
			# The same creature in the free trials: a boss that does not end a chapter.
			Save.set_value(Course.KEY,Course.route()[Course.ROOMS[beat]])
			course.start(false,false,-1,"")
		else:
			course.start(false,false,-1,Course.PATHS[chapter])
		var d := course.trial
		current_beat = beat
		attach(d)
		d.yard.caster.capture_mouse = false
		_clock = 0.0
		stopped = false
		_film(d,beat,lang)
		var n := 0
		if _env("FILM","") == "":
			await read_opening(d)
		while not stopped and not d.finished:
			if _env("IDLE","") != "":
				await act(d,{"wait":0.6})
				if not d.active.is_empty() and d.active[0].alive:
					await _align(d,d.active[0].pos(),30)
				continue
			if d.guide.wait in [TrialGuide.STORY,TrialGuide.LESSON]:
				await get_tree().process_frame
				continue
			var plan: Dictionary
			if _env("TRIALS","") != "" and not d.active.is_empty():
				await _rest(d,1.5)
				plan = {"school":"fire","form":"bolt","aim":d.active[0].pos(),"size":0.3}
			else:
				plan = early.next(beat,d,n,d.clock) if beat < 16 else late.next(beat,d,n,d.clock)
			if plan.has("error"):
				break
			if d.guide.wait == TrialGuide.CARD:
				# The first line drawn begins the fight: the glyph of the card, once it has been read.
				await _rest(d,1.0)   # (the card has been painted by then)
				await _rest(d,TrialGuide.words(" ".join(d._view.on_screen))/3.0)
				plan = {"school":d.guide.plan.school,"form":TrialGuide.key_of(d.guide.plan).get_slice("/",1),"aim":d.active[0].pos(),"size":0.3}
			await act(d,plan)
			n += 1
			if _env("FORCE","") != "":
				await _rest(d,0.4)
				var spec: SpellSpec = d.last_cast.spec if d.last_cast != null else null
				if _env("FORCE","") == "win":
					for a: Creature in d.active.duplicate():
						d.impact(a,spec.subject if spec else "fire",spec.form if spec else "bolt",1.0,a.pos(),d.aim(),"","",0,spec)
						d.defeat(a)
				if _env("FORCE","") == "die":
					d.wizard.f.die("probe")
					while not d.finished:
						await get_tree().process_frame
				if not d.finished:
					d._finish(_env("FORCE","") == "win")
		while not stopped:
			await get_tree().process_frame
		release_controls()
		course.queue_free()
		for i in 4:
			await get_tree().process_frame
	get_tree().quit()


static func _threat(a: Creature) -> String:
	if a.moves != null and a.moves.busy():
		return String(a.moves.cur.id)
	for key in ["move","phase_move","storm_move","state"]:
		if String(a.memory.get(key,"")) != "":
			return String(a.memory[key])
	return a.cid


func _film(d: CreatureDirector, beat: int, lang: String) -> void:
	var shots := _env("SHOTS","1,4,8" if _env("AFTER","")=="" else "9999").split_floats(",")
	var dest := OS.get_environment("SHOT_DIR")
	var limit := float(_env("SECONDS","9"))
	var frames_n := 0
	var total := 0
	var most := 0
	var kinds := {}
	var tells := int(_env("TELLS","0"))
	var told := {}
	var after := _env("AFTER","").split_floats(",",false)
	var over := false
	while _clock < limit:
		if d.finished and not over:
			over = true
			print("CALM_END ",_clock)
			if not after.is_empty():
				shots.clear()
				for t in after:
					shots.append(_clock+t)
				limit = shots[-1]+0.1
		if tells > told.size() and is_instance_valid(d) and not d.guide.calm():
			for a: Creature in d.active:
				if a.telegraph <= 0.0:
					continue
				var move := _threat(a)
				if told.has(move):
					continue
				told[move] = true
				shots.append(_clock+WARM+0.05)
				shots.sort()
				print("CALM_TELL ",JSON.stringify({"beat":beat,"at":snappedf(_clock+WARM+0.05,0.1),"who":a.cid,"move":move,"wind":a.telegraph}))
				break
		# Software rendering is slow. Draw only the last frames before a photograph (exposure and trails settle).
		var soon := _env("FILM","") != "" and _clock >= float(_env("FROM","0")) or not shots.is_empty() and dest != "" and shots[0]-_clock < WARM
		get_viewport().disable_3d = not soon
		if soon:
			await RenderingServer.frame_post_draw
		else:
			await get_tree().process_frame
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
			print("CALM_WALL ",Time.get_ticks_msec()/1000)
	print("CALM_WORDS ",JSON.stringify({"beat":beat,"mean":snappedf(float(total)/maxf(1,frames_n),0.1),"most":most,
		"different_lines":kinds.size(),"finished":d.finished}))
	get_viewport().disable_3d = false
	stopped = true
