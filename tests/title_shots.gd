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


func _ready() -> void:
	seed(11)
	match mode:
		"title":
			Save.set_value("look", LookData.preset("scholar", "Aldric Venn"))
			Save.set_value("settings", {"language": "en"})
			s = AcademySession.start(self, false, "title")
			steps = [[7.5, func() -> void: await _shot("title_screen")], [8.0, _quit]]
		"maker":
			Save.set_value("settings", {"language": "en"})
			Save.set_value("look", LookData.preset("scholar", "Aldric Venn"))
			s = AcademySession.start(self, false, "maker")
			steps = [[0.5, func() -> void: s.maker.set_section(3)],
				[4.0, func() -> void: await _shot("wizard_maker")], [4.5, _quit]]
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


func _quit() -> void:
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
		steps.append([at, func() -> void:
			Loc.apply(c)
			s.title._build()
			s.title.logo.skip_reveal()])
		steps.append([at + 0.6, func() -> void: await _shot("lang_title_" + c)])
		at += 1.0
	# Then the maker, in each.
	steps.append([at, func() -> void:
		s._close_overlay()
		s.open_maker(false)])
	at += 2.5
	for code: String in codes:
		var c2 := code
		steps.append([at, func() -> void:
			Loc.apply(c2)
			s.maker.set_section(3)])
		steps.append([at + 0.7, func() -> void: await _shot("lang_maker_" + c2)])
		at += 1.2
	steps.append([at, _quit])


# ================================================================================================ twelve wizards

var _hub: AcademyHub
var _wiz: Array = []
var _cam: Camera3D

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
		# In a row across the court (plan y 9.5, clear of the Waystand and the lamp posts), facing south, 1.6 m apart.
		var px := -8.8 + 1.6 * float(i)
		var at := HubKit.at(px, 9.5)
		# (turned a little to his right, three quarters to the camera: the sleeves read as sleeves, not end-on rings)
		var w := Wizard.spawn(_hub, at, HubKit.at(px - 3.6, 0.0), Color.GRAY, i, "ice", String(l.name), "adept", l)
		_wiz.append(w)
		txt.append("%d|%s|%s|%s %s %s %s" % [i, looks[i][0], l.name, l.frame, l.face, l.hat, l.robe])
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
		if not only.is_empty() and not only.has(str(i)):
			continue
		steps.append([at_t, func() -> void:
			var px := -8.8 + 1.6 * float(k)
			_cam.fov = 46.0
			_cam.global_position = HubKit.at(px + 0.55, 6.7, 1.2)
			_cam.look_at(HubKit.at(px, 9.5, 1.1))
			fill.global_position = HubKit.at(px - 1.2, 7.4, 2.2)])
		steps.append([at_t + 0.25, func() -> void: await _shot("var_%02d" % k)])
		at_t += 0.5
	steps.append([at_t, _quit])


# ================================================================================================ the film

func _film() -> void:
	s = AcademySession.start(self, false, "first_run")
	var a := func(at: float, c: Callable) -> void: steps.append([at, c])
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
