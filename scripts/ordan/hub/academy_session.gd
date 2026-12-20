class_name AcademySession
extends Node
## The game as a place (docs/DESIGN.md "האקדמיה כתפריט"; docs/style/hud_hub.md B1, B2, B8): the academy hub, a duel
## found in its great hall, and back. It owns the screen layer (HubUI) and the academy's keys (HubInput) and swaps the
## scene under them: the hub (AcademyHub) or the duel (the Duelling Courtyard, a local duel against the academy's
## stand-in until matchmaking and bots exist). The pause overlay works in both.

var headless := true
var scene: Node3D                # AcademyHub or Courtyard
var in_hub := true
var duel_mode := ""
var ui: HubUI
var input: HubInput
var focus: HubSpot
var card_for: HubSpot            # the spot whose card is up
var _card_forced := false
var _busy := false


static func start(parent: Node, headless_: bool) -> AcademySession:
	var s := AcademySession.new()
	s.name = "AcademySession"
	s.headless = headless_
	parent.add_child(s)
	return s


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Loc.apply()
	ui = HubUI.new()
	add_child(ui)
	input = HubInput.new()
	input.session = self
	add_child(input)
	var arrive := "court"
	var st = Save.get_value("settings", {})
	if st is Dictionary and str(st.get("arrive", "court")) == "hall":
		arrive = "hall"
	open_hub(arrive)


func open_hub(arrive: String) -> void:
	_drop_scene()
	var hub := AcademyHub.open(self, headless, arrive)
	hub.ui = ui
	hub.duel_requested.connect(_to_duel)
	hub.book_toggled.connect(_on_book)
	scene = hub
	in_hub = true
	move_child(input, -1)
	move_child(ui, -1)


func _drop_scene() -> void:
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


func _on_book(open: bool) -> void:
	ui.show_book(open)
	ui.show_prompt("")
	ui.show_card("", "")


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
	if not in_hub or scene == null or not is_instance_valid(scene) or ui.paused:
		return
	var hub := scene as AcademyHub
	if hub.book_open:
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
	if focus == null or (card_for == focus):
		ui.show_prompt("")
	else:
		ui.show_prompt(focus.prompt_verb(), "F" if focus.verb == "Enter the duel" else "E")
	# The queue seal (top-right) while queued.
	if hub.queued != "":
		var full := Tuning.f("hub.queue_cup_s") * float(Tuning.i("hub.queue_cups"))
		ui.show_seal(true, clampf(hub.queue_t / full, 0.0, 1.0), hub.found)
	else:
		ui.show_seal(false)


# ================================================================================================ into a duel and back

func _to_duel(mode: String) -> void:
	if _busy:
		return
	_busy = true
	duel_mode = mode
	Sfx.ui("whoosh", 0.4)
	await ui.fade_to(1.0, Tuning.f("hub.fade_s")).finished
	_drop_scene()
	scene = Courtyard.open(self, headless)
	DuelSpells.attach(scene as Courtyard)   # (the duel's executor: every cast plays as its physical spell and its look)
	in_hub = false
	move_child(input, -1)
	move_child(ui, -1)
	ui.fade_to(0.0, Tuning.f("hub.fade_s"))
	_busy = false


## Back from a duel (forfeited, or over): on the dais it left from, facing the arch.
func back_to_academy() -> void:
	if _busy:
		return
	_busy = true
	await ui.fade_to(1.0, Tuning.f("hub.fade_s")).finished
	open_hub("dais_" + duel_mode if duel_mode != "" else "court")
	ui.fade_to(0.0, Tuning.f("hub.fade_s"))
	_busy = false


# ================================================================================================ the pause overlay

func open_pause(which := "main") -> void:
	var list: Array = []
	match which:
		"main":
			list.append(["resume", "Resume"])
			list.append(["settings", "Settings"])
			if in_hub and scene is AcademyHub and (scene as AcademyHub).queued != "":
				list.append(["leave_queue", "Leave the queue"])
			if in_hub:
				list.append(["arrive", _arrive_label()])
			else:
				list.append(["forfeit", "Forfeit"])
			list.append(["quit", "Quit"])
		"settings":
			list.append(["language", "Language"])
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
	ui.open_pause(list, which)
	ui.show_prompt("")
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _arrive_label() -> String:
	var st = Save.get_value("settings", {})
	var hall: bool = st is Dictionary and str(st.get("arrive", "court")) == "hall"
	return "Arrive in the great hall" if hall else "Arrive in the court"


func pause_back() -> void:
	if ui.menu == "main":
		close_pause()
	elif ui.menu == "language":
		open_pause("settings")
	else:
		open_pause("main")


func close_pause() -> void:
	ui.close_pause()
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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
	match id:
		"resume":
			close_pause()
		"settings":
			open_pause("settings")
		"language":
			open_pause("language")
		"back":
			pause_back()
		"leave_queue":
			if scene is AcademyHub:
				(scene as AcademyHub).leave_queue()
			close_pause()
		"arrive":
			var st = Save.get_value("settings", {})
			var d: Dictionary = st if st is Dictionary else {}
			d["arrive"] = "court" if str(d.get("arrive", "court")) == "hall" else "hall"
			Save.set_value("settings", d)
			open_pause("main")
		"forfeit":
			open_pause("forfeit")
		"forfeit_yes":
			close_pause()
			back_to_academy()
		"quit":
			get_tree().quit()
