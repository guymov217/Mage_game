class_name AcademySession
extends Node
## The game as a place (docs/DESIGN.md "האקדמיה כתפריט"; docs/style/hud_hub.md B1, B2, B8): the academy hub, a duel
## found in its great hall, and back. It owns the screen layer (HubUI) and the academy's keys (HubInput) and swaps the
## scene under them: the hub (AcademyHub) or an offline best of three against the academy's bot (DuelMatch).
## The pause overlay works in both. An explicitly configured league server adds a separate online lobby.
## The boot flow (docs/style/title_and_maker.md 1): the first run (no "look" in the save) goes LANGUAGE -> TITLE[Start]
## -> MAKER (the robing room) -> COURT; later runs TITLE[Continue] -> the last place. Pause > Quit comes back to the
## title (a duel asks first and forfeits). The title and the maker are its `overlay`: HubInput hands them the keys.

const StoryCourse := preload("res://scripts/ordan/hub/academy_course.gd")
const StoryGlyphs := preload("res://scripts/ordan/hub/story_glyphs.gd")
const Mix := preload("res://scripts/ordan/sound_mix.gd")
const MouseSensitivity := preload("res://scripts/ordan/mouse_sensitivity.gd")

const BookSize := preload("res://scripts/ordan/book/book_size.gd")
const BookStage := preload("res://scripts/ordan/book/book_stage.gd")
var headless := true
var scene: Node                  # AcademyHub, spell lab, embedded league client or local DuelMatch
var in_hub := true
var duel_mode := ""
var ui: HubUI
var input: HubInput
var focus: HubSpot
var card_for: HubSpot            # the spot whose card is up
var _card_forced := false
var signs: Control                 # what kind of thing is near (hub_signs.gd)
var _busy := false
var _paused_world := false
var boot := "hub"                # how it opened: "hub", "boot", "title", "maker", "first_run"
var state := ""                  # "language", "title", "maker", "hub", "lab", "duel", "league"
var first_run := false
var overlay: Node                # TitleScreen or LookMaker while one is up (HubInput hands it the keys)
var title: TitleScreen
var maker: LookMaker
var theme: ThemePlayer
var _place_t := 0.0
var _league_address := ""
const Exam = preload("res://scripts/ordan/hub/exam_board.gd")
const ChapterDuel := preload("res://scripts/ordan/hub/chapter_duel.gd")
const Vision = preload("res://scripts/ordan/vision.gd")
const NameSpot := preload("res://scripts/ordan/name_spot.gd")
const ClassGuide := preload("res://scripts/ordan/hub/class_guide.gd")
var class_guide: Control           # the objective line on the screen (class_guide.gd)
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Guide := preload("res://scripts/ordan/hub/academy_guide.gd")
var guide: Guide                  # the next step, the way to it and the porter in the hub (none in the demo)
var guide_hidden: bool:
	get: return not Path.enabled()


## `boot_`: "hub" (straight into the academy: --hub), "boot" (the boot flow: no arguments), "title" (the title even on
## a first-run save: --title), "maker" (the robing room with the maker open: --maker), "first_run" (--first-run).
static func start(parent: Node, headless_: bool, boot_ := "hub") -> AcademySession:
	var s := AcademySession.new()
	s.name = "AcademySession"
	s.headless = headless_
	s.boot = boot_
	parent.add_child(s)
	return s


## The player's look: the save's (cleaned, migrated), or the default (nothing written: 1.1).
static func saved_look() -> Dictionary:
	var v: Variant = Save.get_value("look", null)
	return LookData.migrate(v) if v is Dictionary else LookData.default_look()


## The first run is decided by one thing: the save has no "look" (1.1).
static func is_first_run() -> bool:
	return not (Save.get_value("look", null) is Dictionary)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_league_address = OS.get_environment("ORDAN_DUEL_ADDRESS").strip_edges()
	Loc.apply()
	ui = HubUI.new()
	add_child(ui)
	input = HubInput.new()
	input.session = self
	add_child(input)
	match boot:
		"lesson", "lab":
			enter_lab(boot == "lesson")
		"grimoire":
			open_hub("court")
			_on_book(true)
		"boot":
			first_run = is_first_run()
			open_title(first_run)
		"first_run":
			first_run = true
			open_title(true)
		"title":
			first_run = is_first_run()
			open_title(false)
		"maker":
			first_run = false
			_hub_bare()
			open_maker(false)
		_:
			open_hub(arrive_place())


## Where Continue (and --hub) arrives: the pause's "Arrive" choice; "left" (the default) is the saved last place.
static func arrive_place() -> String:
	var st = Save.get_value("settings", {})
	var pick := str(st.get("arrive", "left")) if st is Dictionary else "left"
	if pick == "court" or pick == "hall":
		return pick
	var place := str(Save.get_value("hub_place", "court"))
	return place if AcademyHub.ARRIVALS.has(place) else "court"


func open_hub(arrive: String) -> void:
	_drop_scene()
	var hub := AcademyHub.open(self, headless, arrive, true, saved_look(), not _league_address.is_empty())
	_wire_hub(hub)
	state = "hub"


func _wire_hub(hub: AcademyHub) -> void:
	var campus := hub.get_node_or_null("evening_classes")
	if campus != null:
		campus.call("set_story_stage",preload("res://scripts/ordan/hub/academy_course.gd").hub_stage())
	# This is also the entry point for --hub and --maker, which skip the title.
	if not is_instance_valid(theme):
		theme = ThemePlayer.make(self, state in ["duel", "league"])
	hub.process_mode = Node.PROCESS_MODE_PAUSABLE
	hub.ui = ui
	if Exam.unlocked():
		var desk := HubKit.at(hub.HALL.position.x+0.85,37.5,hub.hall_floor_y+1.7)
		hub.spots.append(HubSpot.make(hub,desk,"use","Academy Rector","","",1.35,exam_board))
		hub.spots[-1].set_meta("rector", true)
		hub.spots[-1].sort = "duel"
		if campus != null:
			campus.call("seat_rector", HubKit.at(hub.HALL.position.x+1.25,36.4,hub.hall_floor_y))
	hub.duel_requested.connect(_to_duel)
	hub.lab_requested.connect(func() -> void: enter_lab(_step_kind() == "lesson"))
	hub.course_requested.connect(func() -> void: enter_course(false, -1, "expert" if _step_kind() == "master" else ""))
	hub.night_watch_requested.connect(enter_course.bind(false,-1,"night_watch"))
	hub.workshop_requested.connect(open_workshop)
	hub.study_requested.connect(open_class)
	hub.tower_requested.connect(func(door: HubSpot): open_class(-1,door))
	hub.book_toggled.connect(_on_book)
	hub.maker_requested.connect(_on_mirror)
	scene = hub
	in_hub = true
	if boot != "demo":
		guide = Guide.new()
		hub.add_child(guide)
		guide.setup(self, hub)
		signs = preload("res://scripts/ordan/hub/hub_signs.gd").new()
		signs.set("session", self)
		ui.add_child(signs)
		ui.move_child(signs, 0)
		show_guidance()
	move_child(input, -1)
	move_child(ui, -1)


## The kind of step the compass is for ("" with the guide off, or when it has nothing to show).
func _step_kind() -> String:
	return String(guide.errand.get("kind", "")) if is_instance_valid(guide) and Path.enabled() else ""


## The objective line: up while the guide is on, or while the player follows a class picked in the journal.
func show_guidance(picked := false) -> void:
	var wanted := Path.enabled() or picked
	if wanted and not is_instance_valid(class_guide):
		class_guide = preload("res://scripts/ordan/hub/class_guide.gd").new()
		class_guide.set("session", self)
		# Prompts, pages and the travel cover draw above the guide.
		class_guide.process_mode = Node.PROCESS_MODE_ALWAYS
		ui.add_child(class_guide)
		ui.move_child(class_guide, 1 if is_instance_valid(signs) else 0)
	elif not wanted and is_instance_valid(class_guide):
		class_guide.queue_free()
		ui.remove_child(class_guide)
		class_guide = null
	if is_instance_valid(guide) and scene is AcademyHub and scene.wizard != null:
		guide.refresh()


func set_guidance(on: bool) -> void:
	Path.set_enabled(on)
	if is_instance_valid(class_guide):
		class_guide.call("follow", -1)
	if not on and is_instance_valid(guide) and guide.visiting():
		guide.lead()
	show_guidance()


## The academy with no player wizard (the title's backdrop, the maker's room before he is built).
func _hub_bare() -> AcademyHub:
	if scene is AcademyHub and is_instance_valid(scene):
		(scene as AcademyHub).drop_player()
		return scene as AcademyHub
	_drop_scene()
	var hub := AcademyHub.open(self, headless, "court", false, {}, not _league_address.is_empty())
	_wire_hub(hub)
	return hub


# ================================================================================================ the title (1, 2)

## The title over the live academy; `language_first`: the language pick before it (the first run only).
func open_title(language_first: bool) -> void:
	_close_overlay()
	var hub := _hub_bare()
	hub.leave_queue()
	ui.show_prompt("")
	ui.show_card("", "")
	title = TitleScreen.make(self, hub, first_run, language_first)
	title.chosen.connect(_on_title)
	title.language_chosen.connect(_on_language)
	overlay = title
	state = "language" if language_first else "title"
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_language(code: String) -> void:
	var st = Save.get_value("settings", {})
	var d: Dictionary = st if st is Dictionary else {}
	d["language"] = code
	Save.set_value("settings", d)
	Loc.apply(code)
	state = "title"
	if title != null:
		title.show_title()


func _on_title(id: String) -> void:
	match id:
		"start":
			_title_to_maker()
		"continue":
			_title_to_hub()
		"settings":
			title.settings_opened()
			open_pause("settings")
		"quit":
			_exit_application()


func _exit_application() -> void:
	get_tree().quit()


func _title_to_maker() -> void:
	if _busy:
		return
	_busy = true
	await ui.cover("maker", Tuning.f("hub.fade_s"))
	_close_overlay()
	open_maker(true)
	ui.reveal(Tuning.f("hub.fade_s"))
	_busy = false


func _title_to_hub() -> void:
	if _busy:
		return
	_busy = true
	if theme != null and is_instance_valid(theme):
		theme.duck()
	await ui.cover("academy", Tuning.f("hub.fade_s"))
	_close_overlay()
	var hub := scene as AcademyHub
	hub.spawn_player(arrive_place(), saved_look())
	state = "hub"
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.reveal(Tuning.f("hub.fade_s"))
	_busy = false


func _close_overlay() -> void:
	if title != null and is_instance_valid(title):
		title.close()
	title = null
	if maker != null and is_instance_valid(maker):
		maker.close()
	maker = null
	overlay = null


# ================================================================================================ the maker (5)

## The maker on the robing dais: the player's wizard rebuilt there in his look; `first` = the first run (Done only).
func open_maker(first: bool) -> void:
	var hub := scene as AcademyHub
	ui.show_prompt("")
	ui.show_card("", "")
	maker = LookMaker.make(self, hub, saved_look(), first)
	maker.applied.connect(_on_applied)
	maker.cancelled.connect(_on_cancelled)
	overlay = maker
	state = "maker"


## [E] at the mirror: a short fade, then the maker on the dais.
func _on_mirror() -> void:
	if _busy or overlay != null:
		return
	_busy = true
	await ui.cover("maker", Tuning.f("hub.fade_s") * 0.5)
	open_maker(false)
	ui.reveal(Tuning.f("hub.fade_s") * 0.5)
	_busy = false


func _on_applied(look: Dictionary) -> void:
	Save.set_value("look", look)
	LookNet.send_mine(0, look)
	maker = null
	overlay = null
	var hub := scene as AcademyHub
	if first_run:
		# Done: the arrival in the court (the arch's shimmer), in the look he made.
		first_run = false
		_busy = true
		await ui.cover("academy", Tuning.f("hub.fade_s"))
		if theme != null and is_instance_valid(theme):
			theme.duck()
		hub.respawn_player(look, "court")
		Save.set_value("hub_place", "court")
		ui.reveal(Tuning.f("hub.fade_s"))
		_busy = false
	else:
		hub.attach_controls()
	state = "hub"
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_cancelled() -> void:
	var hub := scene as AcademyHub
	var look := saved_look()
	maker = null
	overlay = null
	if hub.wizard == null or not is_instance_valid(hub.wizard) or LookData.build_key(hub.wizard.look) != LookData.build_key(look):
		hub.respawn_player(look, "dais_robing")
	else:
		hub.attach_controls()
	state = "hub"
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _drop_scene() -> void:
	if is_instance_valid(class_guide):
		class_guide.hide()
		class_guide.queue_free()
		class_guide = null
	_resume_world()
	focus = null
	card_for = null
	if ui != null:
		ui.show_prompt("")
		ui.show_card("", "")
		ui.show_book(false)
		ui.show_seal(false)
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		remove_child(scene)
	scene = null
	guide = null
	if is_instance_valid(signs):
		signs.hide()
		signs.queue_free()
	signs = null


## The same pages at the lectern, in the field, and between experiments.
func _on_book(open: bool) -> void:
	if open == (ui.book != null):
		return
	ui.show_prompt("")
	ui.show_card("", "")
	if state == "lab":
		scene.call("suspend", open)
	elif open:
		input.release_controls()
	if open:
		if not get_tree().paused:
			_paused_world = true
			get_tree().paused = true
		if headless:
			ui.show_book(true, state == "course")
		else:
			ui.book = BookStage.read(scene, state == "course")
		ui.book.connect("closed", close_book)
		ui.book.connect("practice", _book_to_lab)
		if state == "hub" and in_hub and boot != "demo":
			ui.book.connect("scroll_duel", _book_to_duel)
		if not headless:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		ui.show_book(false)
		_resume_world()
		if not headless:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func close_book() -> void:
	if scene is AcademyHub and scene.book_open:
		scene._toggle_book()
	else:
		_on_book(false)


func _book_to_lab(first: bool) -> void:
	close_book()
	if state == "lab":
		if first and not scene.get("lesson"):
			scene.call("toggle_lesson")
		return
	enter_lab(first)


func enter_lab(first := false) -> void:
	if _busy or (scene != null and not in_hub):
		return
	_busy = true
	if ui.book != null:
		close_book()
	if scene is AcademyHub:
		var place: String = scene.place_near()
		if place != "":
			Save.set_value("hub_place", place)
		input.release_controls()
		theme.fade_out(Tuning.f("hub.fade_s"))
		await ui.cover("lesson" if first else "practice", Tuning.f("hub.fade_s"))
		theme.stop()
		theme.queue_free()
		theme = null
		_drop_scene()
		await get_tree().process_frame
	in_hub = false
	state = "lab"
	var lab: Variant = load("res://scripts/ordan/book/spell_lab.gd").open(self, headless, first)
	scene = lab
	scene.process_mode = Node.PROCESS_MODE_PAUSABLE
	lab.court_ready.connect(_watch_lab)
	lab.leave.connect(leave_lab)
	lab.book_requested.connect(_on_book.bind(true))
	lab.duel_requested.connect(_to_duel.bind("training"))
	lab.story_available = boot != "demo"
	lab.lesson_finished.connect(_lesson_done)
	_watch_lab(lab.court)
	move_child(input, -1)
	move_child(ui, -1)
	await ui.reveal(Tuning.f("hub.fade_s")).finished
	_busy = false


func _watch_lab(c: Courtyard) -> void:
	var observer: Node = load("res://scripts/ordan/book/cast_record.gd").attach(c, [c.casting])
	observer.connect("entry", Callable(scene, "on_entry"))


func _lesson_done() -> void:
	Save.set_value("first_lesson_done", true)


func leave_lab() -> void:
	if _busy or state != "lab":
		return
	_busy = true
	await ui.cover("academy", Tuning.f("hub.fade_s"))
	_drop_scene()
	await get_tree().process_frame
	open_hub(arrive_place())
	await ui.reveal(Tuning.f("hub.fade_s")).finished
	_busy = false


## [E]: what the prompt shows.
func use() -> void:
	if focus == null or not in_hub:
		return
	if focus.kind == "use":
		if focus.action.is_valid():
			focus.action.call()
		Sfx.ui("tick", 0.3)
	else:
		_card_forced = true
		card_for = focus
		ui.show_card(focus.title, focus.body)


func _process(_dt: float) -> void:
	if not in_hub or scene == null or not is_instance_valid(scene) or ui.paused or overlay != null:
		return
	var hub := scene as AcademyHub
	if hub.wizard == null:
		return
	# The last place (1.3): saved when he passes an arrival point.
	_place_t -= _dt
	if _place_t <= 0.0:
		_place_t = 0.5
		var place := hub.place_near()
		if place != "" and place != str(Save.get_value("hub_place", "")):
			Save.set_value("hub_place", place)
	if ui.book != null:
		return
	var s := hub.pick_spot()
	if s != focus:
		focus = s
		_card_forced = false
	for sp: HubSpot in hub.spots:
		sp.focus_k = move_toward(sp.focus_k, 1.0 if sp == focus else 0.0, _dt * 4.0)
	# The plaque card: the first times you stop and look at it, by itself; after that on [E] Read.
	var still := false
	if hub.wizard != null and hub.wizard.f != null and hub.wizard.f.torso is RigidBody3D:
		var v := (hub.wizard.f.torso as RigidBody3D).linear_velocity
		still = Vector2(v.x, v.z).length() < Tuning.f("hub.still_mps")
	if focus != null and focus.kind != "use" and focus != card_for and still and focus.seen < Tuning.i("hub.plaque_auto_times"):
		focus.seen += 1
		card_for = focus
		ui.show_card(focus.title, focus.body)
	elif card_for != null and card_for != focus:
		card_for = null
		_card_forced = false
		ui.show_card("", "")
	# The prompt: one verb beside what you can use (none under an open card).
	if focus == null and boot in ["boot", "first_run"] and not Path.enabled() and not Save.get_value("first_lesson_done", false):
		ui.show_prompt("First lesson", "L")
	elif focus == null or (card_for == focus):
		ui.show_prompt("")
	elif is_instance_valid(class_guide) and focus == class_guide.get("destination") \
			and class_guide.call("story_at", int(class_guide.get("story_station"))):
		# A requested chapter contact can also be an optional class.
		ui.show_prompt(String(guide.step.title), "E", focus.who, "story")
	else:
		ui.show_prompt(focus.prompt_verb(), "F" if focus.verb == "Enter the duel" else "E", focus.who, signs.sort_of(focus) if is_instance_valid(signs) else "")
	_place_prompt.call_deferred(_dt)   # (once the camera has moved)
	# The queue seal (top-right) while queued.
	if hub.queued != "":
		var full := Tuning.f("hub.queue_cup_s") * float(Tuning.i("hub.queue_cups"))
		ui.show_seal(true, clampf(hub.queue_t / full, 0.0, 1.0), hub.found)
	else:
		ui.show_seal(false)


## The prompt stands beside whoever or whatever it belongs to (the first lesson's: beside the player), never on his own back and
## never on somebody else.
func _place_prompt(dt: float) -> void:
	var hub := scene as AcademyHub if is_instance_valid(scene) else null
	if hub == null or ui.prompt == null or hub.wizard == null or not is_instance_valid(hub.magister):
		return
	var me := NameSpot.body_box(hub.magister, hub.wizard)
	var item := focus.screen_box(hub.magister) if is_instance_valid(focus) else me
	if not item.has_area():
		return
	var blocked: Array[Rect2] = [me]
	if is_instance_valid(class_guide) and class_guide.is_visible_in_tree():
		blocked.append(class_guide.said_box)
		blocked.append(Rect2(class_guide.corner + ClassGuide.CARD.position * class_guide.scale_ui, ClassGuide.CARD.size * class_guide.scale_ui))
	for p: AcademyPerson in get_tree().get_nodes_in_group(&"academy_people"):
		# Words over somebody else would be his. (One no taller than they are is part of the view.)
		var him := p.screen_box(hub.magister)
		if him.size.y > ui.prompt.size.y * 1.5 and not (is_instance_valid(focus) and _plan_gap(p, focus) < 0.7):
			blocked.append(him)
	ui.place_prompt(item, blocked, dt)


static func _plan_gap(a: Node3D, b: Node3D) -> float:
	var d := a.global_position - b.global_position
	return Vector2(d.x, d.z).length()


# ================================================================================================ into a duel and back

func _book_to_duel(id: String) -> void:
	if _busy or boot == "demo" or state != "hub" or not in_hub or ui.book == null \
			or not scene is AcademyHub or not scene.queued.is_empty() or overlay != null:
		return
	var plan: Dictionary = load("res://scripts/ordan/book/scroll_duel.gd").options(id)
	if plan.is_empty():
		return
	close_book()
	_enter_academy_duel("training", plan)


func _to_duel(mode: String) -> void:
	await _enter_academy_duel(mode, {})


func _enter_academy_duel(mode: String, challenge: Dictionary) -> void:
	var online := mode == "ranked" and state == "hub" and not _league_address.is_empty()
	if _busy:
		return
	var chapter := -1
	if mode == "chapter":
		if state != "course" or boot == "demo" or overlay != null or ui.paused or ui.book != null:
			return
		var trial: CreatureDirector = scene.trial
		if not trial.finished or not trial.victory or not trial.has_meta("chapter_duel"):
			return
		chapter = trial.get_meta("chapter_duel")
		challenge = ChapterDuel.options(chapter)
		input.release_controls(trial.yard.caster)
	elif (not in_hub and state != "lab") or (not online and mode not in ["duel", "training"]):
		return
	_busy = true
	if online:
		input.release_controls()
		input.process_mode = Node.PROCESS_MODE_DISABLED
	duel_mode = mode
	Sfx.ui("whoosh", 0.4)
	if is_instance_valid(theme):
		theme.fade_out(Tuning.f("hub.fade_s"))
	await ui.cover("league" if online else "duel", Tuning.f("hub.fade_s"))
	if is_instance_valid(theme):
		theme.stop()
		theme.queue_free()
		theme = null
	_drop_scene()
	await get_tree().process_frame
	if online:
		_enter_league()
		return
	var options := {"mode": "bot", "full_replay": not headless, "foe": "bot", "bot_tier": Tuning.i("bot.default_tier"),
		"headless": headless, "wands": [preload("res://scripts/duel/wand_parts.gd").saved(Save)],
		"seed": int(Save.get_value("duel_matches_played", 0)) + 1}
	options.merge(challenge, true)
	var duel := DuelMatch.start(self, options)
	if chapter >= 0:
		duel.bot.brain = ChapterDuel.new(duel.bot.brain,chapter)
	duel.process_mode = Node.PROCESS_MODE_PAUSABLE
	duel.match_ended.connect(_on_match_ended.bind(duel))
	scene = duel
	in_hub = false
	state = "duel"
	move_child(input, -1)
	move_child(ui, -1)
	await ui.reveal(Tuning.f("hub.fade_s")).finished
	_busy = false


## The guest owns all input and its own draft, court and exit. It does
## not share the academy's pause screen or local DuelMatch lifecycle.
func _enter_league() -> void:
	in_hub = false
	state = "league"
	var client: Node = load("res://scripts/duel/league/league_client.gd").new()
	scene = client
	add_child(client)
	client.connect("departed", _return_from_league, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	ui.reveal(0.0)
	client.call("open_client", {"address": _league_address, "port": 27643, "embedded": true})
	_busy = false


func _return_from_league() -> void:
	if state != "league" or _busy:
		return
	_busy = true
	await ui.cover("academy", Tuning.f("hub.fade_s"))
	_drop_scene()
	await get_tree().process_frame
	open_hub("dais_ranked")
	input.process_mode = Node.PROCESS_MODE_ALWAYS
	await ui.reveal(Tuning.f("hub.fade_s")).finished
	_busy = false


## Let the HUD show Victory, Defeat or Draw. A confirmed forfeit already has a destination and a fade in progress.
func _on_match_ended(_winner: int, _score: Array, duel: DuelMatch) -> void:
	if _busy:
		return
	await get_tree().create_timer(Tuning.f("duel.match_end_s")).timeout
	if is_instance_valid(duel) and scene == duel and not _busy:
		if duel.show_review(back_to_academy):
			# The results must receive Escape before HubInput sees a pause.
			move_child(duel, -1)
		else:
			back_to_academy()


## Back from a duel (forfeited, or over): on the dais it left from, facing the arch.
func back_to_academy() -> void:
	if _busy or not (scene is DuelMatch):
		return
	_busy = true
	ui.close_pause()
	var destination := "court" if duel_mode in ["","rector","chapter"] else "dais_" + duel_mode
	if duel_mode == "training" and (scene.opts.get("school_lab",false) or scene.opts.has("rival_lesson")):
		destination = scene.opts.get("tower_return",destination)
	await _leave_duel()
	open_hub(destination)
	ui.reveal(Tuning.f("hub.fade_s"))
	_busy = false


## Leaving mid-match is a loss. The pause may have frozen hitstop at its lowest time scale, so fade in real time.
func _leave_duel() -> void:
	var duel := scene as DuelMatch
	if duel != null:
		if not duel.decided:
			if duel.ray_lesson():
				duel._stop_casting()
			else:
				duel.forfeit(0)
		duel.fade_music(Tuning.f("hub.fade_s"))
	await ui.cover("academy", Tuning.f("hub.fade_s"))


# ================================================================================================ the pause overlay

func open_pause(which := "main", focus_id := "") -> void:
	if _busy or (scene is DuelMatch and (scene as DuelMatch).decided):
		return
	# The local simulation stops, including the bot, projectiles and Jolt bodies. The menu itself always processes.
	if not ui.paused and overlay == null and not (scene is DuelMatch and (scene as DuelMatch).networked):
		input.release_controls()
		if not get_tree().paused:
			_paused_world = true
			get_tree().paused = true
	var list: Array = []
	match which:
		"main":
			list.append(["resume", "Resume"])
			list.append(["settings", "Settings"])
			if in_hub and scene is AcademyHub and (scene as AcademyHub).queued != "":
				list.append(["leave_queue", "Leave the queue"])
			if in_hub:
				list.append(["map", "Academy map"])
				list.append(["lesson", "First lesson"])
				list.append(["lab", "Enter the lab"])
				list.append(["book", "Open the book"])
				list.append(["arrive", _arrive_label()])
			elif scene is DuelMatch and scene.ray_lesson():
				list.append(["leave_ray", "Leave"])
			else:
				list.append(["forfeit", "Forfeit"])
			list.append(["quit", "Quit to the title"])
		"settings":
			list.append(["language", "Language"])
			list.append(["audio", "Sound"])
			var prefs: Variant = Save.get_value("settings",{})
			var swapped: bool = prefs is Dictionary and prefs.get("swap_buttons") is bool and prefs.swap_buttons
			list.append(["buttons","Draw with right click" if swapped else "Draw with left click"])
			match str(prefs.get("camera_motion","normal") if prefs is Dictionary else "normal"):
				"reduced": list.append(["motion","Reduced shake"])
				"off": list.append(["motion","Shake off"])
				_: list.append(["motion","Normal shake"])
			list.append(["vision", Vision.caption(prefs)])
			list.append(["names", "Spell names", {"off": "Off", "discoveries": "Discoveries"}.get(OrdanHud.name_mode(), "Always")])
			list.append(["book_size", "Book size", BookSize.label(prefs)])
			list.append(["guidance", "Guidance on" if Path.enabled() else "Guidance off"])
			list.append([MouseSensitivity.AIM,"Aim sensitivity",MouseSensitivity.percent(prefs,MouseSensitivity.AIM)])
			list.append([MouseSensitivity.DRAW,"Draw sensitivity",MouseSensitivity.percent(prefs,MouseSensitivity.DRAW)])
			list.append(["back", "Back"])
		"audio":
			var prefs: Variant = Save.get_value("settings", {})
			for row in [["mix_music","Music"],["mix_fx","Sound effects"],["mix_voices","Voices"],["mix_room","Ambience"]]:
				list.append([row[0], row[1], Mix.percent(prefs, row[0])])
			list.append(["back", "Back"])
		"quit_duel":
			list.append(["quit_yes", "Forfeit the duel"])
			list.append(["back", "Back"])
		"language":
			for l in Loc.LANGS:
				list.append(["lang:" + String(l[0]), String(l[1])])
			list.append(["back", "Back"])
		"forfeit":
			list.append(["forfeit_yes", "Forfeit the duel"])
			list.append(["back", "Back"])
	if not ui.pause_action.is_connected(_on_pause):
		ui.pause_action.connect(_on_pause)
	ui.open_pause(list, which, "Leave the duel? It counts as a loss." if which in ["quit_duel", "forfeit"] else "", focus_id)
	ui.show_prompt("")
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _arrive_label() -> String:
	var st = Save.get_value("settings", {})
	var pick := str(st.get("arrive", "left")) if st is Dictionary else "left"
	return {"hall": "Arrive in the great hall", "court": "Arrive in the court"}.get(pick, "Arrive where I left")


func pause_back() -> void:
	if ui.menu == "main":
		close_pause()
	elif ui.menu == "language":
		open_pause("settings")
	elif ui.menu == "audio":
		open_pause("settings", "audio")
	elif ui.menu == "settings" and title != null and is_instance_valid(title):
		close_pause()
	else:
		open_pause("main")


func close_pause() -> void:
	_resume_world()
	ui.close_pause()
	if title != null and is_instance_valid(title):
		title.settings_closed()      # (the title's Settings: back to its menu, the mouse stays)
		return
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _resume_world() -> void:
	if _paused_world:
		_paused_world = false
		get_tree().paused = false


func _exit_tree() -> void:
	_resume_world()


func _on_pause(id: String) -> void:
	Sfx.ui("tick", 0.3)
	if id.begins_with("lang:"):
		var st = Save.get_value("settings", {})
		var d: Dictionary = st if st is Dictionary else {}
		d["language"] = id.trim_prefix("lang:")
		Save.set_value("settings", d)
		Loc.apply(id.trim_prefix("lang:"))
		open_pause("language")
		return
	var previous := id.begins_with("previous:")
	if previous:
		id = id.trim_prefix("previous:")
	if Mix.CHANNELS.has(id):
		var saved: Variant = Save.get_value("settings", {})
		var prefs: Dictionary = saved.duplicate() if saved is Dictionary else {}
		Mix.step(prefs, id, previous)
		Save.set_value("settings", prefs)
		open_pause("audio", id)
		return
	if id == "guidance":
		set_guidance(not Path.enabled())
		open_pause("settings", id)
		return
	if id in ["buttons","motion","vision","names","book_size",MouseSensitivity.AIM,MouseSensitivity.DRAW]:
		var saved: Variant = Save.get_value("settings",{})
		var prefs: Dictionary = saved.duplicate() if saved is Dictionary else {}
		if id=="buttons":
			var swapped: bool = prefs.get("swap_buttons") is bool and prefs.swap_buttons
			prefs.swap_buttons = not swapped
			get_tree().set_group(&"ordan_button_preferences","swap_buttons",not swapped)
		elif id in [MouseSensitivity.AIM,MouseSensitivity.DRAW]:
			prefs[id] = MouseSensitivity.step(prefs,id,-1 if previous else 1)
			get_tree().call_group(&"ordan_mouse_preferences","set_mouse_preferences",prefs)
		elif id=="names":
			prefs.spell_names = {"always": "discoveries", "discoveries": "off", "off": "always"}[OrdanHud.name_mode()]
		elif id=="book_size":
			prefs.book_size = BookSize.next(prefs)
			get_tree().call_group(&"ordan_book_size","set_book_size",prefs)
		elif id=="vision":
			prefs.color_vision = Vision.next_mode(prefs.get("color_vision","standard"))
		else:
			var modes := ["normal","reduced","off"]
			prefs.camera_motion = modes[(modes.find(str(prefs.get("camera_motion","normal")))+1)%modes.size()]
			get_tree().call_group(&"ordan_motion_preferences","set_motion_preference",prefs.camera_motion)
		Save.set_value("settings",prefs)
		open_pause("settings",id)
		return
	match id:
		"resume":
			close_pause()
		"lab", "lesson":
			close_pause()
			enter_lab(id == "lesson")
		"map":
			close_pause()
			open_map()
		"book":
			close_pause()
			_on_book(true)
		"settings":
			open_pause("settings")
		"language":
			open_pause("language")
		"audio":
			open_pause("audio")
		"back":
			pause_back()
		"leave_queue":
			if scene is AcademyHub:
				(scene as AcademyHub).leave_queue()
			close_pause()
		"arrive":
			# Three-way (1.3): where I left -> the court -> the great hall -> where I left.
			var st = Save.get_value("settings", {})
			var d: Dictionary = st if st is Dictionary else {}
			d["arrive"] = {"left": "court", "court": "hall", "hall": "left"}.get(str(d.get("arrive", "left")), "left")
			Save.set_value("settings", d)
			open_pause("main")
		"forfeit":
			open_pause("forfeit")
		"leave_ray":
			if scene is DuelMatch and scene.ray_lesson():
				back_to_academy()
		"forfeit_yes":
			back_to_academy()
		"quit":
			# Back to the title (1.1): in the hub at once; a duel asks first and counts as a loss.
			if in_hub or (scene is DuelMatch and scene.ray_lesson()):
				ui.close_pause()
				quit_to_title()
			else:
				open_pause("quit_duel")
		"quit_yes":
			ui.close_pause()
			quit_to_title()


## Pause > Quit: the title again. From the hub, the same live academy (his place saved, his wizard gone); from a duel,
## a forfeit and the academy rebuilt behind a fade.
func quit_to_title() -> void:
	if _busy:
		return
	_busy = true
	if in_hub and scene is AcademyHub:
		_resume_world()
		var place := (scene as AcademyHub).place_near()
		if place != "":
			Save.set_value("hub_place", place)
	else:
		await _leave_duel()
		_drop_scene()
		ui.reveal(Tuning.f("hub.fade_s"))
	first_run = is_first_run()
	open_title(false)
	_busy = false


func open_workshop() -> void:
	if _busy or state!="hub" or overlay!=null or ui.paused or ui.book!=null:
		return
	input.release_controls()
	ui.show_prompt("")
	ui.show_card("","")
	var shop := preload("res://scripts/ordan/hub/wand_workshop.gd").new()
	overlay=shop
	add_child(shop)
	shop.closed.connect(_leave_workshop)
	if not get_tree().paused:
		_paused_world=true
		get_tree().paused=true
	if not headless:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE


func _leave_workshop() -> void:
	if scene is AcademyHub and is_instance_valid(scene.wizard):
		scene.wizard.show_wand_build(preload("res://scripts/duel/wand_parts.gd").saved(Save))
	overlay=null
	_resume_world()
	if not headless:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED


func enter_course(restart := false, review := -1, path := "") -> void:
	if _busy or overlay!=null or ui.paused or ui.book!=null:
		return
	var from_lesson: bool = state == "lab" and path == "story" and boot != "demo" and scene.story_shortcut()
	if not from_lesson and (not in_hub or state != "hub"):
		return
	if path=="story" and Exam.complete() and not Exam.graduated():
		_start_exam()
		return
	_busy=true
	input.release_controls()
	if from_lesson:
		scene.suspend(true)
	else:
		theme.fade_out(Tuning.f("hub.fade_s"))
	const Courses = preload("res://scripts/ordan/hub/academy_course.gd")
	var course: Courses
	match path:
		"seminar": course = load("res://scripts/ordan/hub/library_seminar.gd").new()
		"wind": course = load("res://scripts/ordan/hub/sky_seminar.gd").new()
		"koi": course = load("res://scripts/ordan/hub/ink_seminar.gd").new()
		"night_watch": course = load("res://scripts/ordan/hub/night_watch.gd").new()
		_: course = Courses.new()
	course.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(course)
	course.prepare(headless,restart,review,path)
	await ui.cover(course.destination(), Tuning.f("hub.fade_s"))
	if is_instance_valid(theme):
		theme.stop()
		theme.queue_free()
		theme=null
	_drop_scene()
	in_hub=false
	state="course"
	await get_tree().process_frame
	scene=course
	course.returned.connect(_leave_course)
	course.rector_requested.connect(_start_exam)
	if path in Courses.PATHS and boot != "demo":
		course.story_glyph_requested.connect(_open_story_glyph.bind("result"))
		course.chapter_duel_requested.connect(_to_duel.bind("chapter"))
		if not _league_address.is_empty():
			# An invitation only. The portal still requires a separate Use.
			course.casual_hall_requested.connect(_leave_course.bind("dais_ranked"))
	course.open_prepared()
	move_child(input,-1)
	move_child(ui,-1)
	await ui.reveal(Tuning.f("hub.fade_s")).finished
	_busy=false


func _leave_course(arrive := "court") -> void:
	if _busy or state!="course":
		return
	_busy=true
	await ui.cover("academy", Tuning.f("hub.fade_s"))
	_drop_scene()
	await get_tree().process_frame
	open_hub(arrive)
	await ui.reveal(Tuning.f("hub.fade_s")).finished
	_busy=false


## `lesson`: the class itself, even where the story's errand would be offered first.
func open_class(station := -1, tower: HubSpot = null, lesson := false) -> void:
	if _busy or state != "hub" or overlay != null or ui.paused or ui.book != null or not (scene is AcademyHub):
		return
	var hub := scene as AcademyHub
	if station < -2 or station >= hub.study_spots.size() or hub.queued != "":
		return
	input.release_controls()
	ui.show_card("","")
	ui.show_prompt("")
	card_for = null
	_card_forced = false
	# Keep the hub alive while the pupils talk and demonstrate. HubInput
	# consumes all events and holds the avatar still for this overlay.
	var requested_story: bool = not lesson and is_instance_valid(class_guide) and class_guide.call("story_at", station)
	if tower != null:
		overlay = preload("res://scripts/ordan/hub/tower_lesson.gd").new()
		ui.add_child(overlay)
		overlay.call("setup",tower,boot != "demo")
	elif requested_story or (not lesson and _step_kind() == "chapter" and int(guide.errand.station) == station):
		overlay = preload("res://scripts/ordan/hub/quest_offer.gd").new()
		ui.add_child(overlay)
		# An explicit chapter route is a map visit, whose ordinary errand
		# may still be the first lesson. Resolve its actual chapter offer.
		var offer := Path.find("chapter_%d" % int(class_guide.get("chapter"))) if requested_story else guide.errand
		overlay.call("setup", offer)
	elif station == -2:
		overlay = load("res://scripts/ordan/hub/sky_tutor.gd").new()
		ui.add_child(overlay)
	elif station == -1:
		overlay = preload("res://scripts/ordan/hub/academy_journal.gd").new()
		ui.add_child(overlay)
	else:
		overlay = preload("res://scripts/ordan/hub/study_group.gd").new()
		# An incidental class returns to the current objective. A class
		# picked in the journal can still lead on to the next teacher.
		overlay.set("on_way", _step_kind() in Path.STORY)
		ui.add_child(overlay)
		overlay.call("setup", station)
		var life := scene.get_node_or_null("evening_classes")
		if life != null:
			life.call("assignment", station)
			overlay.connect("retry",life.assignment.bind(station))
		overlay.connect("passed",_on_seal)
	overlay.connect("finished",_leave_class,CONNECT_ONE_SHOT)
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The academy map, over the court like the journal: the wizard stands still and the wand is let go first.
func open_map() -> void:
	if _busy or state != "hub" or overlay != null or ui.paused or ui.book != null or not (scene is AcademyHub):
		return
	var hub := scene as AcademyHub
	if hub.wizard == null or hub.found or hub.book_open or not is_instance_valid(guide):
		return
	input.release_controls()
	ui.show_card("","")
	ui.show_prompt("")
	card_for = null
	_card_forced = false
	overlay = preload("res://scripts/ordan/hub/academy_map.gd").new()
	overlay.set("guide", guide)
	ui.add_child(overlay)
	overlay.connect("finished",_leave_class,CONNECT_ONE_SHOT)
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE



## Read one margin. Enter still advances the campaign if the player never asks.
func _open_story_glyph(chapter: int, from_page := "") -> void:
	if _busy or overlay != null or ui.paused or ui.book != null or boot == "demo":
		return
	var school := ""
	var from_result := from_page == "result"
	if from_result:
		if state != "course" or not scene is StoryCourse or scene._changing or get_tree().paused:
			return
		var trial: CreatureDirector = scene.trial
		if not is_instance_valid(trial) or not trial.finished or not trial.victory or trial.get_meta("margin_chapter",-1) != chapter:
			return
		school = trial.get_meta("margin_school","")
		if school.is_empty() or StoryGlyphs.known().has(school):
			return
		input.release_controls(trial.yard.caster)
		get_tree().paused = true
		_paused_world = true
	else:
		if not in_hub or state != "hub" or not scene is AcademyHub or chapter < 0 or chapter >= Path.GIVERS.size():
			return
		school = StoryGlyphs.next_school(chapter)
		if school.is_empty():
			return
		input.release_controls()
	overlay = preload("res://scripts/ordan/hub/story_glyph_panel.gd").new()
	ui.add_child(overlay)
	overlay.connect("finished",_return_from_glyph.bind(chapter,from_page),CONNECT_ONE_SHOT)
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	overlay.call("setup",chapter,school)


func _return_from_glyph(_action: String, _target: int, chapter: int, from_page: String) -> void:
	var learned: bool = overlay.get("passed")
	overlay.queue_free()
	overlay = null
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if from_page == "result":
		if learned and is_instance_valid(scene) and is_instance_valid(scene.trial):
			scene.trial.remove_meta("margin_school")
		_resume_world()
		return
	if from_page == "journal":
		open_class()
		if is_instance_valid(overlay):
			overlay.set("page", 1)
			overlay.set("chapter", chapter)
			overlay.queue_redraw()


func _on_seal(station: int) -> void:
	var life := scene.get_node_or_null("evening_classes")
	if life != null:
		life.call("celebrate",station)
	if is_instance_valid(class_guide):
		var target: int = class_guide.get("target")
		if target >= 0 and target%4 == station%4:
			class_guide.call("follow", -1)
			show_guidance()


func _leave_class(action: String, target: int) -> void:
	var practice := {}
	if action == "tower_lab" and boot != "demo" and overlay.has_method("lab_options"):
		practice = overlay.call("lab_options")
	elif action == "tower_rival" and boot != "demo" and overlay.has_method("rival_options"):
		practice = overlay.call("rival_options")
	var place: Dictionary = overlay.call("picked") if action == "place" else {}
	var life := scene.get_node_or_null("evening_classes")
	if life != null:
		life.call("assignment",-1)
	overlay.queue_free()
	overlay = null
	show_guidance(is_instance_valid(class_guide) and (int(class_guide.get("target")) >= 0 or (is_instance_valid(guide) and guide.visiting())))
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	match action:
		"track":
			if target < 0:
				set_guidance(true)
				class_guide.call("follow_story")
			else:
				show_guidance(true)
				class_guide.call("follow",target)
		"hide_guide": set_guidance(false)
		"talk": open_class(target, null, true)
		"journal_glyph": _open_story_glyph(target,"journal")
		"storm_tutor": open_class(Path.LIO, null, true)
		"map": open_map()
		"place":
			show_guidance(true)
			class_guide.call("follow", -1)
			if is_instance_valid(guide):
				guide.visit(place)
		"next", "lead":
			if is_instance_valid(class_guide):
				class_guide.call("follow", -1)
			show_guidance()
			if action == "lead" and is_instance_valid(guide):
				guide.lead()
		"lesson": enter_lab(true)
		"tower_lab", "tower_rival":
			if not practice.is_empty():
				_enter_academy_duel("training",practice)
		"trial": enter_course(false,target)
		"story", "garden", "sky", "atlas", "ink", "moth", "mirror", "lecture", "visitors", "expert", "seminar", "wind", "koi": enter_course(false,-1,action)
		"rector": exam_board()
		"journal": open_class()


# The Great Hall lives only in this local session. The same bookmark
# opens the examination from the lecture, the journal and the duel board.
func exam_board() -> void:
	if _busy or overlay != null or state!="hub" or ui.paused or ui.book!=null or not Exam.unlocked():
		return
	if not scene is AcademyHub or not scene.queued.is_empty():
		return
	input.release_controls()
	ui.show_card("","")
	ui.show_prompt("")
	_exam_panel()


func _exam_panel(duel: DuelMatch = null) -> void:
	var panel := Exam.new()
	overlay = panel
	ui.add_child(panel)
	if duel:
		panel.summary(duel)
	panel.finished.connect(_exam_pick,CONNECT_ONE_SHOT)
	if not headless:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE


func _exam_pick(action: String, level: int) -> void:
	overlay.queue_free()
	overlay=null
	if not headless:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if action=="rector":
		_start_exam(level)
	elif scene is DuelMatch:
		back_to_academy()


func _start_exam(level := 0) -> void:
	if _busy or overlay!=null or ui.paused or ui.book!=null or not Exam.unlocked():
		return
	if state=="hub":
		if not scene is AcademyHub or not scene.queued.is_empty():
			return
	elif state=="duel":
		if not scene is DuelMatch or not scene.rector or not scene.decided:
			return
	elif state == "lab":
		if boot == "demo" or not scene.story_shortcut():
			return
	elif state!="course":
		return
	if level<0 or level>=Exam.TIERS.size() or (level>0 and not Exam.graduated()):
		return
	_busy=true
	input.release_controls()
	var fade := Tuning.f("hub.fade_s")
	if is_instance_valid(theme):
		theme.fade_out(fade)
	if scene is DuelMatch:
		scene.fade_music(fade)
	elif state == "lab":
		scene.suspend(true)
	await ui.cover("rector",fade)
	if is_instance_valid(theme):
		theme.stop()
		theme.queue_free()
		theme=null
	_drop_scene()
	in_hub=false
	duel_mode="rector"
	state="duel"
	await get_tree().process_frame
	var duel := DuelMatch.start(self,{"mode":"bot","foe":"bot","arena":"library","rector":true,
			"headless":headless,"rector_tier":Exam.TIERS[level],"seed":int(Time.get_ticks_msec()%2147483646)+1,
			"wands":[preload("res://scripts/duel/wand_parts.gd").saved(Save)],
			"room_looks":[saved_look(),preload("res://scripts/ordan/maps/great_hall.gd").rector_look()]})
	duel.process_mode=Node.PROCESS_MODE_PAUSABLE
	duel.match_ended.connect(_exam_ended.bind(duel),CONNECT_ONE_SHOT)
	scene=duel
	move_child(input,-1)
	move_child(ui,-1)
	if not headless:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await ui.reveal(fade).finished
	_busy=false


func _exam_ended(_winner: int, _score: Array, duel: DuelMatch) -> void:
	if _busy or scene!=duel:
		return
	var success := Exam.sign(duel)
	if success and Exam.graduated() and not headless:
		var seal := preload("res://scripts/ordan/hub/graduation_art.gd").celebrate(duel.court)
		if seal and duel.court.hud:
			# The brass insignia occupies the usual victory caption area.
			duel.court.hud.hide()
	input.release_controls()
	if not headless:
		await get_tree().create_timer(1.65 if success else 0.85,true,false,true).timeout
	if is_instance_valid(duel) and scene==duel and not _busy:
		_exam_panel(duel)
