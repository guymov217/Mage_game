extends RefCounted
## A single tournament page lives across duels. Only the server fills in the
## tree. Waiting players see scores without loading another pair's arena.
const Hall := preload("res://scripts/duel/league/queue_view.gd")


static func open(parent: Node) -> Node:
	var board := Bracket.new()
	board.name = "CupView"
	parent.add_child(board)
	return board


class Bracket extends Hall:
	signal veto_requested(arena: String)

	const Weekend := preload("res://scripts/duel/league/cup_weekend.gd")
	const MID := Vector2(800, 420)
	const MAPS := ["courtyard", "library"]
	var _cup := {}
	var _bounds: Array[Rect2] = []
	var _deadline := 0
	var _choice := ""
	var _interactive := false


	func _ready() -> void:
		hide()
		super()


	func show_cup(d: Dictionary) -> void:
		if _blocked or is_queued_for_deletion():
			return
		var ms := maxi(0, int(d.get("ms", 0)))
		_deadline = Time.get_ticks_msec() + ms
		var packet := d.duplicate(true)
		packet.erase("ms")
		if packet == _cup:
			show()
			_update_clock()
			return
		var same_bout: bool = not _cup.is_empty() and _cup.session == packet.session \
			and _cup.tree.index == packet.tree.index and _cup.me == packet.me
		if not same_bout:
			_choice = ""
		_cup = packet
		_refresh()


	func _refresh() -> void:
		var prior := get_viewport().gui_get_focus_owner()
		var previous := String(prior.name) if prior is Button and prior in _buttons else ""
		var was_choosing := _interactive
		_begin("cup")
		_layout()
		_header()
		_bracket()
		_actions()
		_update_clock()
		show()
		# A clock tick must never change a ban. A live score update or a
		# disconnection may redraw the tree without moving focus either.
		if _interactive and not was_choosing:
			_focus_first()
		elif not previous.is_empty() and page.has_node(previous):
			var button := page.get_node(previous) as Button
			if button in _buttons:
				button.grab_focus()
		elif _cup.phase == "complete":
			_focus_first()


	func _focus_first() -> void:
		# Leave is the only button during live play. A stray Enter from
		# the last cast should never forfeit a wizard's next duel.
		if _interactive or _cup.get("phase") == "complete":
			super()


	func _process(dt: float) -> void:
		if not visible or _cup.is_empty():
			return
		_elapsed += dt
		if _elapsed >= _tick:
			_tick = _elapsed + 1.0 / 24.0
			_emblem.queue_redraw()
			_update_clock()


	func _update_clock() -> void:
		if not is_instance_valid(_clock):
			return
		var seconds := ceili(maxi(0, _deadline - Time.get_ticks_msec()) / 1000.0)
		_clock.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
		if seconds >= 3600:
			_clock.text = "%02d:%02d:%02d" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]
		_clock.add_theme_color_override("font_color", ROSE if seconds <= 10 else GOLD)


	func _name_of(id: int) -> String:
		if id == -2:
			return Loc.t("Bye")
		if id < 0:
			return "—"
		if _cup.phase == "register" and id < _cup.tree.humans and not _cup.present[id]:
			if _cup.has("weekend") and id < _cup.weekend.booked:
				return Loc.t("Wizard") + " " + _cup.names[id].trim_prefix("Wizard ") + "  ·"
			return Loc.t("Open seat")
		var tag: String = _cup.names[id]
		if tag.begins_with("Bot "):
			return Loc.t("Bot") + " " + tag.trim_prefix("Bot ")
		if tag.begins_with("Wizard "):
			return Loc.t("Wizard") + " " + tag.trim_prefix("Wizard ")
		return tag


	func _header() -> void:
		var champion: bool = _cup.get("title", false) or (_cup.phase == "complete" and _cup.tree.champion == _cup.me)
		var title := Loc.t("Private tournament")
		var points: int = _cup.points
		if _cup.has("weekend"):
			title = Loc.t("Weekend rehearsal") if _cup.weekend.rehearsal else Loc.t("Weekend tournament")
			champion = _cup.weekend.award.champion
			points = _cup.weekend.award.points
		_text("Title", title, 800, 92, 720, 60, 42, PAPER, true, true)
		_text("Local", Loc.t("You") + "    " + _name_of(_cup.me), 233, 87, 360, 37, 26, SEA, true)
		_text("Distinction", Loc.t("Academy Champion") if champion else Loc.t("Unranked"),
			233, 124, 360, 28, 19, GOLD if champion else SOFT, true)
		_text("Points", Loc.t("Tournament points") + "    %d" % points, 1367, 87, 360, 37, 24, GOLD, true)
		var connected := "%d / %d" % [_cup.present.count(true), _cup.tree.humans]
		var bots := int(_cup.tree.size) - int(_cup.tree.humans)
		var status := Loc.t("Wizard") + "   " + connected + "     ·     " + Loc.t("Bot") + "   %d" % bots
		if _cup.has("weekend"):
			status = Loc.t("Registered") + "   %d / %d     ·     " % [_cup.weekend.booked, _cup.tree.humans] + Loc.t("Online") + "   %d" % _cup.present.count(true)
		_text("Registration", status,
			1367, 124, 360, 28, 19, SOFT)
		_emblem = _seal(Vector2(800, 253), 64.0, GOLD, true)
		_text("Final", Loc.t("Final"), 800, 328, 245, 35, 24, GOLD, true, true)
		_text("FinalRules", Loc.t("Best of five"), 800, 479, 260, 30, 20, SOFT, true)
		if _cup.phase == "complete" and _cup.tree.champion >= 0:
			_text("Winner", Loc.t("Winner"), 800, 541, 380, 33, 22, GOLD, true)
			_text("Champion", _name_of(_cup.tree.champion), 800, 574, 404, 57, 38, PAPER, true, true)


	## Both halves feed the same central final. Bout indices follow the
	## authority's breadth-first order so no extra wire geometry is needed.
	func _layout() -> void:
		_bounds.clear()
		var large: bool = _cup.tree.size == 16
		var columns := [148, 358, 558] if large else [206, 508]
		var widths := [186, 168, 164] if large else [236, 230]
		var count := int(_cup.tree.size) >> 1
		var stages := [Loc.t("Round of 16"), Loc.t("Quarterfinals"), Loc.t("Semifinals")]
		for column in columns.size():
			var caption: String = stages[stages.size() - columns.size() + column]
			for side in 2:
				var x := int(columns[column]) if side == 0 else int(SIZE.x - columns[column])
				_text("Stage%d_%d" % [column, side], caption, x, 161, widths[column], 30, 19, SOFT, true)
			var half := count >> 1
			for i in count:
				var cx := float(columns[column])
				if i >= half:
					cx = SIZE.x - cx
				var cy := MID.y + (i % half - (half - 1) * 0.5) * (480.0 / half)
				var extent := Vector2(widths[column], 86 if large else 94)
				_bounds.append(Rect2(Vector2(cx, cy) - extent * 0.5, extent))
			count = half
		_bounds.append(Rect2(MID - Vector2(124, 48), Vector2(248, 96)))


	func _bracket() -> void:
		for i in _bounds.size():
			var pair: Dictionary = _cup.tree.bouts[i]
			var rect := _bounds[i]
			var live: bool = _cup.phase == "play" and i == _cup.tree.index
			var competed: bool = pair.winner >= 0 and pair.reason in ["played", "simulated"]
			var score: Array = _cup.score if live else pair.score
			for seat in 2:
				var id := int(pair.a if seat == 0 else pair.b)
				var won: bool = id >= 0 and id == pair.winner
				var away: bool = id >= 0 and id < _cup.tree.humans and not _cup.present[id] and _cup.phase != "register"
				var faded: bool = (pair.winner != -1 and not won) or id < 0 or away
				var tone := GOLD if won else (DULL if faded else PAPER)
				if id == _cup.me:
					tone = SEA
				elif not faded and not won and id >= _cup.tree.humans:
					tone = LILAC
				var y := int(rect.position.y + rect.size.y * seat * 0.5)
				var h := int(rect.size.y * 0.5)
				var key := "Seat%d_%d" % [i, seat]
				var mark := ""
				if away or (pair.reason in ["absent", "forfeit"] and not won and id >= 0):
					mark = "×"
				elif (live or competed) and score.size() == 2:
					mark = str(score[seat])
				var pad := 28 if not mark.is_empty() else 6
				_text(key, _name_of(id), int(rect.get_center().x - (pad - 16) * 0.5), y,
					int(rect.size.x) - 16 - pad, h, 24 if i == _bounds.size() - 1 else 21, tone, true)
				if not mark.is_empty():
					_text(key + "Score", mark, int(rect.end.x) - 17, y, 28, h, 21, ROSE if mark == "×" else tone, true)


	func _actions() -> void:
		var idx := int(_cup.tree.index)
		var bouts: Array = _cup.tree.bouts
		var pair: Dictionary = bouts[idx] if idx < bouts.size() else {}
		var mine: bool = not pair.is_empty() and _cup.me in [pair.a, pair.b]
		var status := ""
		var hint := ""
		var footer := ""
		_interactive = _cup.phase == "veto" and mine and not _cup.picked and _choice.is_empty()
		if not pair.is_empty():
			footer = Loc.t("Duel") + "  %d / %d" % [idx + 1, bouts.size()] + "     ·     "
			footer += Loc.t("Best of five") if idx == bouts.size() - 1 else Loc.t("Best of three")
			if _cup.arena in MAPS:
				footer += "     ·     " + DraftView.arena_title(_cup.arena)
		match _cup.phase:
			"register", "paused":
				status = Loc.t("Waiting for friends") if _cup.phase == "register" else Loc.t("Waiting for the other player")
				hint = Loc.t("After 3 minutes, an absent player forfeits.")
				if _cup.phase == "register" and _cup.has("weekend"):
					footer = Loc.t("Rehearsal only. No rewards.") if _cup.weekend.rehearsal else Loc.t("Registered") + "     ·     " + Loc.t("After 3 minutes, an absent player forfeits.")
					status = Loc.t("Waiting for the other player") if _cup.weekend.check_in else Weekend.label(_cup.weekend.start)
					if not _cup.weekend.check_in:
						hint = Loc.t("Your seat is saved. Return here by the start time.")
			"veto":
				if _interactive:
					status = Loc.t("Ban one arena")
					hint = Loc.t("Different bans? A draw chooses the arena.")
					for i in MAPS.size():
						_button("Veto%d" % i, "[%d]   " % (i + 1) + DraftView.arena_title(MAPS[i]),
							594 + i * 412, 745, 376, _veto.bind(MAPS[i]))
				elif mine:
					status = Loc.t("Waiting for your opponent to lock in.")
					if not _choice.is_empty():
						hint = Loc.t("Your choice") + "    " + DraftView.arena_title(_choice)
				else:
					status = Loc.t("Choosing an arena")
			"draft":
				status = Loc.t("Ban one school") if mine else Loc.t("School bans")
			"result":
				if idx > 0 and bouts[idx - 1].winner >= 0:
					status = Loc.t("Winner") + "     " + _name_of(bouts[idx - 1].winner)
				else:
					status = Loc.t("Match cancelled")
				if not pair.is_empty():
					hint = Loc.t("Next") + "     " + _name_of(pair.a) + "    /    " + _name_of(pair.b)
			"complete":
				if _cup.tree.champion < 0:
					status = Loc.t("Match cancelled")
				elif _cup.tree.champion == _cup.me:
					status = Loc.t("Victory")
					if not _cup.has("weekend") or _cup.weekend.award.champion:
						hint = Loc.t("Academy Champion")
				else:
					status = Loc.t("Tournament complete")
		if _cup.phase in ["veto", "draft", "play"] and not pair.is_empty() and not _interactive:
			var vs := "%d   –   %d" % [_cup.score[0], _cup.score[1]] if _cup.phase == "play" else "·"
			var names := _name_of(pair.a) + "     " + vs + "     " + _name_of(pair.b)
			if _cup.phase == "play" or not mine:
				hint = footer
				footer = status if not status.is_empty() else Loc.t("Duel")
				status = names
		_text("Bout", footer, 800, 656, 1020, 32, 20, SOFT, true)
		if _cup.phase in ["register", "paused", "veto", "draft", "result"] and _deadline > Time.get_ticks_msec():
			_clock = _text("Timer", "03:00", 196, 737, 250, 68, 40, GOLD, true)
		_text("Status", status, 800, 703 if _interactive else 726, 910, 38 if _interactive else 54, 28 if _interactive else 34, PAPER, true)
		_text("Hint", hint, 800, 810 if _interactive else 783, 1020, 34, 21, SOFT)
		_button("Leave", Loc.t("Leave") + "   [Esc]", 1404, 745, 248, _leave)


	func _draw_ledger() -> void:
		super()
		if _cup.is_empty():
			return
		var bouts: Array = _cup.tree.bouts
		for i in _bounds.size() - 1:
			var here := _bounds[i]
			var next := _bounds[(i + _bounds.size() + 1) >> 1]
			var sign_x := 1.0 if here.get_center().x < MID.x else -1.0
			var start := here.get_center() + Vector2(sign_x * here.size.x * 0.5, 0)
			var end := next.get_center() + Vector2(-sign_x * next.size.x * 0.5, next.size.y * (-0.25 if i % 2 == 0 else 0.25))
			var bend := (start.x + end.x) * 0.5
			var who := int(bouts[i].winner)
			var tone := SEA if who == _cup.me else (GOLD if who >= 0 else Color(DULL, 0.48))
			page.draw_polyline([start, Vector2(bend, start.y), Vector2(bend, end.y), end], tone, 2.0, true)
			_lozenge(page, Vector2(bend, start.y), 4.0, tone)
		for i in _bounds.size():
			var rect := _bounds[i]
			var pair: Dictionary = bouts[i]
			var active: bool = i == _cup.tree.index and _cup.phase != "register"
			var accent := SEA if _cup.me in [pair.a, pair.b] else GOLD
			var edge := accent if active or i == _bounds.size() - 1 else Color(SOFT, 0.42)
			if active:
				page.draw_style_box(_box(Color(accent, 0.09), Color(accent, 0.36)), rect.grow(5))
			page.draw_style_box(_box(SLATE if pair.a >= 0 or pair.b >= 0 else NIGHT, edge, 2 if active else 1), rect)
			page.draw_line(rect.get_center() - Vector2(rect.size.x * 0.46, 0), rect.get_center() + Vector2(rect.size.x * 0.46, 0), Color(edge, 0.48))
			for seat in 2:
				var id := int(pair.a if seat == 0 else pair.b)
				if id < 0:
					continue
				var y := rect.position.y + rect.size.y * seat * 0.5
				var row := Rect2(rect.position.x, y, rect.size.x, rect.size.y * 0.5)
				if id == _cup.me or id == pair.winner:
					var tint := SEA if id == _cup.me else GOLD
					page.draw_rect(row.grow(-2), Color(tint, 0.105))
					_lozenge(page, Vector2(row.position.x + 11, row.get_center().y), 6.0, tint)


	func _veto(id: String) -> void:
		if not visible or _blocked or not _interactive or id not in MAPS:
			return
		_choice = id
		_refresh()
		veto_requested.emit(id)


	func _input(ev: InputEvent) -> void:
		if not visible or _blocked or _cup.is_empty():
			return
		if ev is InputEventKey and ev.pressed and not ev.echo:
			var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
			if _interactive and code in [KEY_1, KEY_2]:
				get_viewport().set_input_as_handled()
				_veto(MAPS[int(code == KEY_2)])
				return
		elif ev is InputEventJoypadButton and ev.pressed:
			var nav := InputEventKey.new()
			nav.pressed = true
			match ev.button_index:
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP: nav.keycode = KEY_LEFT
				JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN: nav.keycode = KEY_RIGHT
				JOY_BUTTON_A: nav.keycode = KEY_ENTER
				JOY_BUTTON_B: nav.keycode = KEY_ESCAPE
				_: return
			super(nav)
			return
		super(ev)
