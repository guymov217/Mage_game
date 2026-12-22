extends Node
## The title and the boot flow (docs/style/title_and_maker.md 1, 2; scripts/ordan/title/title_screen.gd,
## scripts/ordan/hub/academy_session.gd): the boot builds the title over the live academy (no player wizard); the first
## run goes LANGUAGE -> TITLE[Start] -> MAKER -> COURT and writes the look; later runs skip the language and the maker
## (Continue -> the last place); the menu answers the keyboard and the gamepad; Pause > Quit comes back to the title (a
## duel asks first); every language's name is drawn in a face that has its letters; the menu and the maker's labels
## fit in every language.

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _until(cond: Callable, max_frames := 600) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().process_frame
	return bool(cond.call())


func _key(kc: Key, ctrl := false, shift := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = kc
		e.physical_keycode = kc
		e.pressed = down
		e.ctrl_pressed = ctrl
		e.shift_pressed = shift
		get_viewport().push_input(e)
	await get_tree().process_frame


func _pad(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		get_viewport().push_input(e)
	await get_tree().process_frame


func _session(boot: String) -> AcademySession:
	return AcademySession.start(self, true, boot)


func _check_theme(s: AcademySession, returning := false) -> void:
	if not t.check(is_instance_valid(s.theme), "the academy has a theme on " + s.boot):
		return
	var song := s.theme.stream as AudioStreamOggVorbis
	if not t.check(song != null, "the main theme was imported"):
		return
	t.eq(s.theme.bus, &"Music", "the theme respects the Music bus")
	t.eq(song.get_meta("ordan_piece", ""), "theme_own", "the main theme is Ordan's own recording")
	t.check(song.loop and is_equal_approx(song.loop_offset, 118.4), "loop from bar 38")
	t.check(is_equal_approx(s.theme.entry_s, song.loop_offset if returning else 0.0), "start at the intro or rejoin at the loop")


func _done(s: Node) -> void:
	Loc.apply("en")
	s.queue_free()
	await _steps(3)
	Physique.forced = ""


func test_boot_builds_the_title_over_the_academy() -> void:
	t.check(AcademySession.is_first_run(), "a new save is a first run (no look in it)")
	var s := _session("boot")
	await _steps(5)
	t.eq(s.state, "language", "the first run opens on the language pick")
	t.check(s.title != null and s.overlay == s.title, "the title is up (the session's overlay)")
	var hub := s.scene as AcademyHub
	t.check(hub != null, "the academy is built behind it")
	t.check(hub != null and hub.wizard == null, "with no player wizard")
	t.check(s.title.cam != null and s.title.cam.current, "seen by the title camera")
	# The 16 languages, each in its own script, each glyph in the face it is drawn with (never a tofu box).
	t.eq(s.title.langs.size(), 16, "16 languages")
	var bad: Array = []
	for l: Array in s.title.langs:
		var code := String(l[0])
		var name_ := ((l[1] as Control).get_child(0) as Label).text
		if not HubFonts.covers(HubFonts.face(false, code), name_):
			bad.append(code)
	t.check(bad.is_empty(), "every language's name has its letters in its face (missing: %s)" % [bad])
	t.eq(s.title.focused_id(), Loc.resolve("auto"), "the system's language is focused first")
	# The camera moves (a slow loop), the logo is there and fits the screen.
	var p0 := s.title.cam.global_position
	await _steps(60)
	t.check(s.title.cam.global_position.distance_to(p0) > 0.01, "the title camera moves")
	t.check(s.title.logo != null and s.title.logo.cell > 0.0, "the carved logo is built and fitted")
	await _done(s)


func test_the_first_run_goes_language_title_maker_court() -> void:
	var s := _session("boot")
	await _steps(5)
	t.eq(s.state, "language", "language first")
	_check_theme(s)
	var theme := s.theme
	# Keyboard: to Deutsch (the 7th name: one row down, two to the right in the 4-wide grid... from English).
	s.title._set_lang_focus(0, false)
	await _key(KEY_DOWN)
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	t.eq(s.title.focused_id(), "de", "the arrows move over the grid to Deutsch")
	await _key(KEY_ENTER)
	t.eq(Loc.code(), "de", "the language is set")
	var st: Dictionary = Save.get_value("settings", {})
	t.eq(str(st.get("language", "")), "de", "and saved")
	t.eq(s.state, "title", "then the title")
	t.eq(s.title.menu_ids(), ["start", "settings", "quit"], "the first run's title: Start, Settings, Quit")
	t.eq(s.title.focused_id(), "start", "Start is focused")
	t.eq(((s.title.items[0][1] as Control).get_child(0) as Label).text, Loc.t("Start"), "in German (%s)" % Loc.t("Start"))
	await _key(KEY_ENTER)
	t.check(await _until(func() -> bool: return s.state == "maker"), "Start opens the maker")
	t.check(s.theme == theme, "language, title and maker share one theme player")
	t.check(s.maker != null and s.maker.first_run, "the first-run maker")
	t.check(s.maker != null and s.maker.button_ids().has("done") and not s.maker.button_ids().has("cancel"), "Done only, no Cancel")
	var hub := s.scene as AcademyHub
	t.check(hub.wizard != null and hub.player_plan().distance_to(AcademyHub.ROBING_DAIS) < 0.8, "his wizard on the robing dais (%s)" % hub.player_plan())
	t.check(hub.caster == null, "no walking while the maker is open")
	t.check(AcademySession.is_first_run(), "nothing written yet")
	s.maker.set_key("robe", "wine")
	s.maker.set_key("hat", "crooked")
	await _key(KEY_ENTER, true)
	t.check(await _until(func() -> bool: return s.state == "hub" and not s._busy), "Done: into the academy")
	t.check(s.theme == theme, "Done keeps the same theme player")
	t.check(not AcademySession.is_first_run(), "the look is written")
	t.eq(String(AcademySession.saved_look().robe), "wine", "the robe he chose is saved")
	t.eq(str(Save.get_value("hub_place", "")), "court", "he arrives in the court")
	t.check(hub.wizard != null and hub.player_plan().length() < 0.6, "his wizard at the court's arrival (%s)" % hub.player_plan())
	t.eq(String(hub.wizard.look.hat), "crooked", "in the look he made")
	t.check(hub.caster != null, "and he walks")
	await _done(s)


func test_later_runs_skip_the_language_and_the_maker() -> void:
	var look := LookData.preset("hermit", "Tamsin Reed")
	Save.set_value("look", look)
	Save.set_value("hub_place", "library")
	var s := _session("boot")
	await _steps(5)
	t.eq(s.state, "title", "no language pick")
	t.eq(s.title.menu_ids()[0], "continue", "Continue, not Start")
	t.eq(s.title.focused_id(), "continue", "Continue focused")
	await _key(KEY_ENTER)
	t.check(await _until(func() -> bool: return s.state == "hub" and not s._busy), "Continue: into the academy")
	t.check(s.maker == null, "no maker")
	var hub := s.scene as AcademyHub
	var lib: Vector2 = AcademyHub.ARRIVALS["library"][0]
	t.check(hub.wizard != null and hub.player_plan().distance_to(lib) < 0.8, "at the last place, the library (%s)" % hub.player_plan())
	t.eq(LookData.build_key(hub.wizard.look), LookData.build_key(look), "in his saved look")
	await _done(s)


func test_the_menu_by_keyboard_and_gamepad() -> void:
	Save.set_value("look", LookData.default_look())
	var s := _session("title")
	await _steps(5)
	t.eq(s.state, "title", "--title opens the title")
	t.eq(s.title.focused_id(), "continue", "Continue focused")
	await _key(KEY_DOWN)
	t.eq(s.title.focused_id(), "settings", "Down: Settings")
	await _key(KEY_S)
	t.eq(s.title.focused_id(), "quit", "S: Quit")
	await _key(KEY_DOWN)
	t.eq(s.title.focused_id(), "quit", "the last stays the last (no wrap onto Continue)")
	await _pad(JOY_BUTTON_DPAD_UP)
	t.eq(s.title.focused_id(), "settings", "the d-pad: Settings")
	await _pad(JOY_BUTTON_A)
	t.check(s.ui.paused and s.ui.menu == "settings", "A on Settings: the settings pages (%s)" % s.ui.menu)
	t.eq(s.title.mode, "settings", "the title steps back behind them")
	await _pad(JOY_BUTTON_B)
	t.check(not s.ui.paused, "B: back")
	t.eq(s.title.mode, "title", "to the title's menu")
	await _key(KEY_UP)
	t.eq(s.title.focused_id(), "continue", "Up: Continue")
	# The mouse: hovering a word focuses it.
	(s.title.items[2][1] as Control).mouse_entered.emit()
	t.eq(s.title.focused_id(), "quit", "hover focuses")
	await _done(s)


func _check_underlines(title: TitleScreen) -> void:
	for i in title.items.size():
		var item := title.items[i][1] as Control
		var label := item.get_child(0) as Label
		var line := item.get_child(1) as ColorRect
		var active := i == title.focus and title.mode == "title"
		var width := label.get_minimum_size().x if active else 0.0
		t.check(is_equal_approx(line.size.x, width) and (item.get_child(2) as Polygon2D).visible == active,
				"the underline and diamond agree immediately on " + String(item.name))


func test_saved_still_title_keeps_the_language_picker_and_stick_live() -> void:
	var before: Variant = Save.get_value("settings", {})
	Save.set_value("settings", {"language": "en", "camera_motion": "off"})
	var s := _session("boot")
	await _steps(5)
	var title := s.title
	title.set_process(false)
	var first := title.cam.global_transform
	title._process(Tuning.f("title.loop_s") * 0.5)
	t.check(title.mode == "language" and title.cam.global_transform == first and title.dip.color.a == 0.0,
			"saved choice holds the academy behind the 16 languages")
	await _key(KEY_ENTER)
	t.check(title.mode == "title" and title.logo.visible and title.logo.reveal_t < 0.0,
			"keyboard confirm shows the whole title immediately")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = 1.0
	title.handle_input(stick)
	t.eq(title.focused_id(), "settings", "the stick moves from Start to Settings")
	_check_underlines(title)
	title._process(0.4)
	title.handle_input(stick)
	t.eq(title.focused_id(), "quit", "holding the camera still leaves repeat timing intact")
	_check_underlines(title)
	t.eq(title.cam.global_transform, first, "the camera stays put after choosing a language")
	Save.set_value("settings", before)
	await _done(s)


func test_live_title_motion_change_clears_the_cut_and_stale_focus() -> void:
	var before: Variant = Save.get_value("settings", {})
	Save.set_value("settings", {"camera_motion": "normal"})
	var s := _session("title")
	await _steps(5)
	var title := s.title
	title.set_process(false)
	title.set_focus(2, false)
	var old := title._underline
	title.set_focus(1, false)
	t.check(old != null and not old.is_valid(), "quick focus changes cancel the old line")
	var per := Tuning.f("title.loop_s") / float(TitleScreen.SHOTS.size())
	title._process(per - title.t + 0.05)
	t.check(title.dip.color.a > 0.0, "normal motion reaches a real camera cut")
	var held := title.cam.global_transform
	await _pad(JOY_BUTTON_A)
	t.check(title.mode == "settings" and s.ui.paused, "open Settings from the title")
	for mode in ["reduced", "off"]:
		s._on_pause("motion")
		t.eq(Save.get_value("settings", {}).camera_motion, mode, "Settings cycles to " + mode)
		title._process(per + 1.0)
		t.check(title.cam.global_transform == held and title.dip.color.a == 0.0, "no pan, cut or dark veil in " + mode)
		_check_underlines(title)
	s._on_pause("motion")
	title._process(0.02)
	t.check(is_zero_approx(title.dip.color.a), "normal motion resumes clear of the interrupted cut")
	title._process(2.0)
	t.check(title.cam.global_position.distance_to(held.origin) > 0.01, "the camera resumes on the same title")
	await _pad(JOY_BUTTON_B)
	t.eq(title.focused_id(), "settings", "return keeps focus on Settings")
	_check_underlines(title)
	Save.set_value("settings", before)
	await _done(s)


func test_language_settings_fit_and_follow_the_active_language() -> void:
	var before: Variant = Save.get_value("settings", {})
	Save.set_value("settings", {"language":"th", "swap_buttons":true})
	var s := _session("title")
	await _steps(5)
	s._on_title("settings")
	await _key(KEY_E)
	await _steps(3)
	t.eq(s.ui.menu, "language", "Settings opens the language list")
	t.eq(s.ui.focused_id(), "lang:th", "the active language is focused even on the last row")
	var hints := s.ui.pause.get_node("PauseHints") as HBoxContainer
	var buttons := s.ui.pause.find_children("*", "Button", true, false)
	t.eq(buttons.size(), Loc.LANGS.size() + 1, "every language and Back")
	var occupied: Array[Rect2] = []
	var last := Vector2.ZERO
	for node in buttons:
		var b := node as Button
		var id := String(b.get_meta("id"))
		var rect := b.get_global_rect()
		t.check(rect.has_area() and s.ui.pause.get_global_rect().encloses(rect)
				and rect.end.y < hints.global_position.y, id + " is on screen above the footer")
		for other in occupied:
			t.check(not rect.intersects(other), id + " has its own hit area")
		occupied.append(rect)
		if id.begins_with("lang:"):
			t.eq(b.text, Loc.name_of(id.trim_prefix("lang:")), id + " uses its native name")
			t.eq(b.button_pressed and b.has_node("CurrentLanguage"), id == "lang:th", id + " selection")
		if id == "lang:th":
			last = rect.get_center()
	await _key(KEY_LEFT)
	t.eq(s.ui.focused_id(), "lang:uk", "keyboard moves across the bottom row")
	t.eq(Loc.code(), "th", "moving focus keeps the selected language")
	await _pad(JOY_BUTTON_DPAD_UP)
	t.eq(s.ui.focused_id(), "lang:tr", "the d-pad moves up one row")
	t.eq((hints.get_child(2).get_child(0) as Label).text, "B", "the back hint changes with the device")
	await _pad(JOY_BUTTON_A)
	t.eq(Loc.code(), "tr", "A applies the language")
	t.eq(s.ui.focused_id(), "lang:tr", "the rebuilt menu keeps focus")
	await _steps(3)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	t.eq(s.ui.focused_id(), "back", "the last row leads to Back")
	await _key(KEY_E)
	t.eq(s.ui.focused_id(), "language", "Back returns to the same setting")
	await _key(KEY_E)
	await _steps(3)
	t.eq(s.ui.focused_id(), "lang:tr", "reopening selects the saved language")
	# Click the last row with a mouse, independent of the draw-button swap.
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = last
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		get_viewport().push_input(ev, true)
	t.eq(Loc.setting(), "th", "the pointer reaches the last language")
	t.check(Save.get_value("settings", {}).swap_buttons, "unrelated preferences survive")
	await _pad(JOY_BUTTON_B)
	t.eq(s.ui.menu, "settings", "B returns to Settings")
	Save.set_value("settings", before)
	await _done(s)


func test_pause_quit_returns_to_the_title() -> void:
	Save.set_value("look", LookData.default_look())
	var s := _session("hub")
	await _steps(30)
	t.eq(s.state, "hub", "--hub: straight into the academy")
	_check_theme(s)
	var theme := s.theme
	var hub := s.scene as AcademyHub
	t.check(hub.wizard != null, "his wizard")
	s.open_pause()
	var ids: Array = []
	for it: Array in s.ui.items:
		ids.append(String(it[0]))
	t.check(ids.has("quit"), "the pause has Quit (%s)" % [ids])
	s._on_pause("quit")
	t.check(await _until(func() -> bool: return s.state == "title"), "Quit in the hub: the title at once")
	t.check(s.scene == hub, "the same live academy behind it (no reload)")
	t.check(s.theme == theme, "leaving the academy for the title keeps the theme")
	t.check(hub.wizard == null, "his wizard gone from it")
	await _key(KEY_ENTER)
	t.check(await _until(func() -> bool: return s.state == "hub" and not s._busy), "Continue: back in")
	# From a duel: it asks first, and counts as a loss.
	s._to_duel("duel")
	t.check(await _until(func() -> bool: return s.state == "duel" and not s._busy), "into a duel")
	t.check(s.theme == null and not is_instance_valid(theme), "the academy theme is gone before battle")
	s.open_pause()
	s._on_pause("quit")
	t.eq(s.ui.menu, "quit_duel", "Quit in a duel asks first")
	s._on_pause("quit_yes")
	t.check(await _until(func() -> bool: return s.state == "title" and not s._busy), "then the title, the academy rebuilt behind it")
	t.check(s.scene is AcademyHub, "the academy behind the title")
	_check_theme(s, true)
	await _done(s)


func test_the_arrive_choice_is_three_way() -> void:
	Save.set_value("look", LookData.default_look())
	Save.set_value("hub_place", "yard")
	t.eq(AcademySession.arrive_place(), "yard", "the default: where I left")
	var s := _session("hub")
	await _steps(5)
	t.eq(s._arrive_label(), "Arrive where I left", "the pause says so")
	s._on_pause("arrive")
	t.eq(AcademySession.arrive_place(), "court", "then the court")
	s._on_pause("arrive")
	t.eq(AcademySession.arrive_place(), "hall", "then the great hall")
	s._on_pause("arrive")
	t.eq(AcademySession.arrive_place(), "yard", "then where I left again")
	Save.set_value("hub_place", "towers")
	t.eq(AcademySession.arrive_place(), "court", "a place this build does not have: the court")
	s.close_pause()
	await _done(s)


func test_the_menu_and_the_maker_fit_in_every_language() -> void:
	Save.set_value("look", LookData.default_look())
	var s := _session("maker")
	await _steps(5)
	t.eq(s.state, "maker", "--maker opens the maker")
	_check_theme(s)
	var m := s.maker
	var wide: Array = []
	for l: Array in Loc.LANGS:
		var code := String(l[0])
		Loc.apply(code)
		for i in LookMaker.SECTIONS.size():
			m.set_section(i)
			var col: Control = m.root.get_node("Column")
			var w := col.size.x
			for n: Node in col.find_children("*", "Label", true, false):
				var lb := n as Label
				if lb.autowrap_mode == TextServer.AUTOWRAP_OFF and lb.get_minimum_size().x > w + 1.0:
					wide.append("%s '%s' %.0f > %.0f" % [code, lb.text, lb.get_minimum_size().x, w])
			for n: Node in col.find_children("*", "Button", true, false):
				if (n as Button).get_minimum_size().x > w + 1.0:
					wide.append("%s '%s'" % [code, (n as Button).text])
	t.check(wide.is_empty(), "every label of the maker fits its column in all 16 languages: %s" % [wide.slice(0, 6)])
	await _done(s)
	# The title's words fit the screen in every language (German, Russian, Portuguese the longest).
	Save.set_value("look", LookData.default_look())
	var s2 := _session("title")
	await _steps(5)
	var vs := s2.title.vsize()
	var out: Array = []
	for l: Array in Loc.LANGS:
		Loc.apply(String(l[0]))
		s2.title._build()
		for it: Array in s2.title.items:
			var c: Control = it[1]
			if c.position.x < vs.x * 0.05 or c.position.x + c.size.x > vs.x * 0.95:
				out.append("%s %s" % [l[0], it[0]])
	t.check(out.is_empty(), "the title's menu inside the safe area in every language: %s" % [out])
	await _done(s2)
