extends Node
## Stills and the film of the title, the maker and the robing room (main.gd --probe title_shots; docs/style/
## title_and_maker.md 10). Drawing only; nothing here is a test. Everything is driven as a player would: the keys and
## buttons go through the viewport (HubInput, the overlay), the walk through the wizard's own controls.
##   SHOT_DIR=dir   where the PNGs go
##   MODE=title     the title (a later run: Continue), English: title_screen.png
##   MODE=maker     the maker over the robing dais, the Robe section: wizard_maker.png
##   MODE=langs     LANGS=de,ru,...: the title menu and the maker panel in each: lang_title_<code>.png, lang_maker_<code>.png
##                  (MAKER_ONLY=1: only the maker panels, for a run cut short on a loaded machine)
##   MODE=variety   12 wizards (the six presets and six Randomise looks) in the academy's light: var_<i>.png + var.txt
##   MODE=film      the whole first run and a visit to the robing room, ~56 s (record with --write-movie)

var shot_dir := OS.get_environment("SHOT_DIR")
var mode := OS.get_environment("MODE")
var s: AcademySession
var t := 0.0
var done := {}
var steps: Array = []          # [at_t, Callable] (film, langs)
var _i := 0
## FAST=1: the frames between the stills are not drawn (the logic, the physics and the camera still run), so a still
## costs its own few frames on a software renderer instead of every frame before it. The film never uses it.
var fast := OS.get_environment("FAST") == "1"
var shot_ts: Array = []       # the times the stills are taken (FAST: drawing turns on just before each)
## FILM_FROM / FILM_TO (seconds of a film run's own time): one window of the film. The run plays from its start as
## always but draws only from FILM_FROM and quits at FILM_TO, so a run killed on a loaded machine costs one window, not
## the whole film; the windows are cut from the movies' ends and joined after.
var film_from := float(OS.get_environment("FILM_FROM")) if OS.get_environment("FILM_FROM") != "" else -1.0
var film_to := float(OS.get_environment("FILM_TO")) if OS.get_environment("FILM_TO") != "" else -1.0


func _ready() -> void:
	seed(11)
	# PROBE_SKIP=yard,towers,...: places the stills never see, left out (a shared machine short of memory killed runs)
	AcademyHub.probe_skip = Array(OS.get_environment("PROBE_SKIP").split(",", false))
	match mode:
		"title":
			Save.set_value("look", LookData.preset("scholar", "Aldric Venn"))
			Save.set_value("settings", {"language": "en"})
			s = AcademySession.start(self, false, "title")
			steps = [[7.5, func() -> void: await _shot("title_screen")], [8.0, _quit]]
			shot_ts = [7.5]
		"maker":
			Save.set_value("settings", {"language": "en"})
			Save.set_value("look", LookData.preset("scholar", "Aldric Venn"))
			s = AcademySession.start(self, false, "maker")
			steps = [[0.5, func() -> void: s.maker.set_section(3)],
				[4.0, func() -> void: await _shot("wizard_maker")], [4.5, _quit]]
			shot_ts = [4.0]
		"langs":
			_langs()
		"variety":
			_variety()
		"film":
			_film()
		_:
			printerr("title_shots: MODE?")
			get_tree().quit(2)


func _process(dt: float) -> void:
	t += dt
	if fast:
		var near := false
		for st: float in shot_ts:
			if t >= st - 0.4 and t <= st + 0.3:
				near = true
		RenderingServer.render_loop_enabled = near
	elif film_from > 0.0:
		RenderingServer.render_loop_enabled = t >= film_from - 0.25
	while _i < steps.size() and t >= float(steps[_i][0]):
		var c: Callable = steps[_i][1]
		_i += 1
		await c.call()


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and shot_dir != "":
		img.save_png(shot_dir.path_join(nm + ".png"))
		print("SAVED ", nm)


## RESUME=1: a still already in SHOT_DIR is not taken again (a run killed half way on a loaded machine goes on
## from where it stopped).
func _have(nm: String) -> bool:
	return OS.get_environment("RESUME") == "1" and shot_dir != "" and FileAccess.file_exists(shot_dir.path_join(nm + ".png"))


func _quit() -> void:
	RenderingServer.render_loop_enabled = true
	Physique.forced = ""
	get_tree().quit(0)


func _key(kc: Key, ctrl := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = kc
		e.physical_keycode = kc
		e.pressed = down
		e.ctrl_pressed = ctrl
		get_viewport().push_input(e)


# ================================================================================================ the languages

func _langs() -> void:
	var codes := OS.get_environment("LANGS").split(",", false)
	Save.set_value("look", LookData.preset("old_master", "Aldric Venn"))
	Save.set_value("settings", {"language": "en"})
	s = AcademySession.start(self, false, "title")
	var at := 6.0
	for code: String in ([] if OS.get_environment("MAKER_ONLY") == "1" else codes):
		var c := code
		if _have("lang_title_" + c):
			continue
		steps.append([at, func() -> void:
			Loc.apply(c)
			s.title._build()
			s.title.logo.skip_reveal()])
		steps.append([at + 0.6, func() -> void: await _shot("lang_title_" + c)])
		shot_ts.append(at + 0.6)
		at += 1.0
	# Then the maker, in each.
	steps.append([at, func() -> void:
		s._close_overlay()
		s.open_maker(false)])
	at += 2.5
	for code: String in codes:
		var c2 := code
		if _have("lang_maker_" + c2):
			continue
		steps.append([at, func() -> void:
			Loc.apply(c2)
			s.maker.set_section(3)])
		steps.append([at + 0.7, func() -> void: await _shot("lang_maker_" + c2)])
		shot_ts.append(at + 0.7)
		at += 1.2
	steps.append([at, _quit])


# ================================================================================================ twelve wizards

var _hub: AcademyHub
var _wiz: Array = []
var _cam: Camera3D


## Where the i-th wizard stands across the court (plan x): 1.6 m apart; the first a step east of the lamp post at
## (-8.6, 7.9), which stood between him and the camera.
static func _var_x(i: int) -> float:
	return -7.4 if i == 0 else -8.8 + 1.6 * float(i)

func _variety() -> void:
	Save.set_value("settings", {"language": "en"})
	_hub = AcademyHub.open(self, false, "court", false)
	_cam = Camera3D.new()
	_hub.add_child(_cam)
	_cam.current = true
	var looks: Array = []
	var names := ["Aldric Venn", "Corwin Ashby", "Odo Fenn", "Brannoc Teague", "Ulric Stonemoor", "Elowen Larkspire"]
	var ids := LookData.preset_ids()
	for i in ids.size():
		looks.append([LookData.preset_label(String(ids[i])), LookData.preset(String(ids[i]), names[i % names.size()])])
	for i in 6:
		var l := LookData.random(4242 + i * 97)
		looks.append(["Randomise %d" % (i + 1), l])
	var txt := PackedStringArray()
	for i in looks.size():
		var l: Dictionary = looks[i][1]
		txt.append("%d|%s|%s|%s %s %s %s" % [i, looks[i][0], l.name, l.frame, l.face, l.hat, l.robe])
	# Each wizard spawned for his own shot and freed after it (twelve at once grew past what a shared machine allows):
	# in a row across the court (plan y 9.5, clear of the Waystand and the lamp posts), 1.6 m apart, turned a little to
	# his right, three quarters to the camera (the sleeves read as sleeves, not end-on rings).
	var spawn_one := func(i: int) -> void:
		for o in _wiz:
			if is_instance_valid(o):
				o.queue_free()
		_wiz.clear()
		var l: Dictionary = looks[i][1]
		var px := _var_x(i)
		_wiz.append(Wizard.spawn(_hub, HubKit.at(px, 9.5), HubKit.at(px - 3.6, 0.0), Color.GRAY, i, "ice", String(l.name), "adept", l))
	if shot_dir != "":
		var f := FileAccess.open(shot_dir.path_join("var.txt"), FileAccess.WRITE)
		f.store_string("\n".join(txt))
	# A lamp's warm fill from beside the camera (as a court lamp a few steps off would give): faces of every skin read.
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.86, 0.68)
	fill.light_energy = 0.55
	fill.omni_range = 6.0
	fill.shadow_enabled = false
	_hub.add_child(fill)
	var only := OS.get_environment("VAR_ONLY").split(",", false)
	var at_t := 3.0
	for i in looks.size():
		var k := i
		if (not only.is_empty() and not only.has(str(i))) or _have("var_%02d" % i):
			continue
		steps.append([at_t - 2.2, func() -> void: spawn_one.call(k)])
		steps.append([at_t, func() -> void:
			var px := _var_x(k)
			_cam.fov = 46.0
			_cam.global_position = HubKit.at(px + 0.55, 6.7, 1.2)
			_cam.look_at(HubKit.at(px, 9.5, 1.1))
			fill.global_position = HubKit.at(px - 1.2, 7.4, 2.2)])
		steps.append([at_t + 0.25, func() -> void: await _shot("var_%02d" % k)])
		shot_ts.append(at_t + 0.25)
		at_t += 2.7
	steps.append([at_t, _quit])


# ================================================================================================ the film

## FILM_SEG=1|2|3: the film in three runs (each its own movie, joined after): a run of ~60 s on a loaded machine was
## killed half way more than once. 1: the language pick, the title and Start (0-15.5 s of the whole). 2: from a first
## run's quick Start, the maker step by step, Done, into the court (16-36 s of the whole, shifted to start at 4 s; the
## first 2.6 s are cut). 3: the court with the look made in 2 (SHOT_DIR/film_look.json): the robing room, Apply, the
## pause, Quit to the title (36-58 s, shifted to start at 1 s). No FILM_SEG: the whole film in one run.
func _film() -> void:
	var seg := OS.get_environment("FILM_SEG")
	var all: Array = []
	_film_full(func(at: float, c: Callable) -> void: all.append([at, c]))
	match seg:
		"1":
			s = AcademySession.start(self, false, "first_run")
			for st: Array in all:
				if float(st[0]) <= 15.0:
					steps.append(st)
			steps.append([15.5, _quit])
		"2":
			s = AcademySession.start(self, false, "first_run")
			steps.append([0.6, func() -> void: s.title._set_lang_focus(0)])
			steps.append([0.9, func() -> void: _key(KEY_ENTER)])
			steps.append([2.0, func() -> void: _key(KEY_ENTER)])
			for st: Array in all:
				if float(st[0]) >= 16.0 and float(st[0]) < 36.0:
					steps.append([float(st[0]) - 12.0, st[1]])
			steps.append([22.0, func() -> void:
				var f := FileAccess.open(shot_dir.path_join("film_look.json"), FileAccess.WRITE)
				f.store_string(JSON.stringify(AcademySession.saved_look()))])
			steps.append([24.2, _quit])
		"3":
			var lk: Variant = JSON.parse_string(FileAccess.get_file_as_string(shot_dir.path_join("film_look.json")))
			Save.set_value("look", LookData.clean(lk) if lk is Dictionary else LookData.preset("witch", "Corwin Ashby"))
			Save.set_value("settings", {"language": "en"})
			Save.set_value("hub_place", "court")
			s = AcademySession.start(self, false, "hub")
			steps.append([0.05, func() -> void:
				if s.theme == null:
					s.theme = ThemePlayer.make(s)])
			for st: Array in all:
				if float(st[0]) >= 36.0:
					steps.append([float(st[0]) - 35.0, st[1]])
		_:
			s = AcademySession.start(self, false, "first_run")
			steps = all
	if film_to > 0.0:
		var kept: Array = []
		for st: Array in steps:
			if float(st[0]) < film_to:
				kept.append(st)
		kept.append([film_to, _quit])
		kept.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		steps = kept


func _film_full(a: Callable) -> void:
	# The language pick: across a few names, then English.
	a.call(2.0, func() -> void: _key(KEY_RIGHT))
	a.call(2.6, func() -> void: _key(KEY_RIGHT))
	a.call(3.2, func() -> void: _key(KEY_DOWN))
	a.call(3.8, func() -> void: _key(KEY_RIGHT))
	a.call(4.4, func() -> void: _key(KEY_UP))
	a.call(5.0, func() -> void: s.title._set_lang_focus(0))
	a.call(5.6, func() -> void: _key(KEY_ENTER))
	# The title (its camera, the logo, the music): Start.
	a.call(13.5, func() -> void: _key(KEY_ENTER))
	# The maker, step by step.
	a.call(16.0, func() -> void: _key(KEY_RIGHT))             # Body: the frame
	a.call(17.0, func() -> void: _key(KEY_DOWN))
	a.call(17.5, func() -> void: _key(KEY_RIGHT))             # skin
	a.call(18.3, func() -> void: _key(KEY_E))                 # Face
	a.call(19.2, func() -> void: _key(KEY_RIGHT))
	a.call(20.4, func() -> void: _key(KEY_E))                 # Hair
	a.call(21.0, func() -> void: _key(KEY_RIGHT))
	a.call(21.6, func() -> void: _key(KEY_E))                 # Robe
	a.call(22.4, func() -> void: _key(KEY_RIGHT))
	a.call(23.0, func() -> void: _key(KEY_RIGHT))
	a.call(23.8, func() -> void: _key(KEY_DOWN))              # trim
	a.call(24.4, func() -> void: _key(KEY_RIGHT))
	a.call(25.2, func() -> void: _key(KEY_E))                 # Hat
	a.call(26.0, func() -> void: _key(KEY_RIGHT))
	a.call(27.0, func() -> void:
		if s.maker != null:
			s.maker.fixed_seeds = true)                         # the same two looks in every window of the film
	a.call(27.4, func() -> void: _key(KEY_R))                 # Randomise twice
	a.call(29.4, func() -> void: _key(KEY_R))
	a.call(31.0, func() -> void: _key(KEY_TAB))               # Wand
	a.call(31.6, func() -> void: _key(KEY_TAB))               # Name
	a.call(32.4, func() -> void:
		if s.maker != null and s.maker.name_edit != null:
			s.maker.name_edit.text = "Corwin Ashby"
			s.maker._commit_name())
	a.call(33.4, func() -> void: _key(KEY_ENTER, true))       # Done
	# Into the court; walk to the robing room.
	a.call(36.0, func() -> void:
		var hub := s.scene as AcademyHub
		hub.walk_path(AcademyHub.PATH_TO_ROBING + [Vector2(AcademyHub.MIRROR.x - 2.2, AcademyHub.MIRROR.y)]))
	a.call(41.5, func() -> void:
		var hub := s.scene as AcademyHub
		if hub.magister != null:
			var d := hub.mirror_spot.global_position - hub.magister.global_position
			hub.magister.yaw = atan2(d.x, d.z))
	a.call(42.6, func() -> void: _key(KEY_E))                 # Change your look
	a.call(44.6, func() -> void:
		s.maker.set_section(3))                              # Robe
	a.call(45.4, func() -> void: _key(KEY_RIGHT))
	a.call(46.2, func() -> void: _key(KEY_RIGHT))
	a.call(47.4, func() -> void: _key(KEY_E))                 # Hat
	a.call(48.2, func() -> void: _key(KEY_RIGHT))
	a.call(49.6, func() -> void:
		s.maker.row = s.maker.rows().size() + 1
		s.maker.btn = s.maker.button_ids().find("apply")
		s.maker._show_focus())
	a.call(50.4, func() -> void: _key(KEY_ENTER))             # Apply
	a.call(52.0, func() -> void: _key(KEY_ESCAPE))            # the pause
	a.call(53.2, func() -> void: _key(KEY_DOWN))
	a.call(53.6, func() -> void: _key(KEY_DOWN))
	a.call(54.0, func() -> void: _key(KEY_DOWN))
	a.call(54.6, func() -> void:
		var f := get_viewport().gui_get_focus_owner()
		if f is Button:
			(f as Button).pressed.emit())                       # Quit to the title
	a.call(58.5, _quit)
