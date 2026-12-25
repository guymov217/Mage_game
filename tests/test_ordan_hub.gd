extends Node
## The academy hub (scripts/ordan/maps/academy_hub.gd; docs/style/hud_hub.md part B): the walk from the spawn to the
## great hall along the brass line, every interactable reachable on foot, the duel dais's queue and the arch, the practice
## yard (a bolt breaks a dummy, the academy repairs it), everything a Breakable, the budgets, a calm screen.

var t

const DuelKit := preload("res://tests/duel_c_kit.gd")
const YARD_PATH := [Vector2(0, 0), Vector2(-10, 0.5), Vector2(-10, -4), Vector2(-15, -7), Vector2(-19, -9)]
const LECTERN_PATH := [Vector2(0, 0), Vector2(-12.5, 8.5), Vector2(-15.4, 8.5)]


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _hub() -> AcademyHub:
	return AcademyHub.open(self, true)


func _done(n: Node) -> void:
	n.queue_free()
	await _steps(2)
	Physique.forced = ""


## Walk `path` with the player's own controls; returns the seconds it took (or -1 past `limit_s`), and the seconds at
## which the plan's y first passed `mark_y` in out[0].
func _walk(h: AcademyHub, path: Array, limit_s: float, mark_y := INF, out := []) -> float:
	h.walk_path(path)
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var s := 0.0
	out.append(-1.0)
	while h.walking():
		await get_tree().physics_frame
		s += dt
		if out[0] < 0.0 and h.player_plan().y >= mark_y:
			out[0] = s
		if s > limit_s:
			h.walk_path([])
			h.caster.keys.w = false
			return -1.0
	return s


## Turn the camera to look at `p` (as a player does with the mouse), a few frames for the camera to settle.
func _look_at(h: AcademyHub, p: Vector3) -> void:
	for i in 6:
		var d := p - h.magister.global_position
		h.magister.yaw = atan2(d.x, d.z)
		h.magister.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		h.magister.place(0.0)
		await get_tree().process_frame


func test_the_walk_from_the_spawn_to_the_great_hall() -> void:
	var h := _hub()
	await _steps(30)
	t.check(h.player_plan().length() < 0.3, "the wizard stands at the spawn (%s)" % h.player_plan())
	var fwd := Vector3(sin(h.wizard.face_yaw), 0, cos(h.wizard.face_yaw))
	t.check(fwd.dot(Vector3(0, 0, -1)) > 0.95, "he faces the great hall")
	# The brass line's length: the doc's 25 m.
	var L := 0.0
	for i in AcademyHub.PATH_TO_HALL.size() - 1:
		L += (AcademyHub.PATH_TO_HALL[i + 1] as Vector2).distance_to(AcademyHub.PATH_TO_HALL[i])
	t.check(absf(L - Tuning.f("hub.spawn_to_hall_m")) < 1.0, "the line to the hall's doors is %.1f m (doc %.0f)" % [L, Tuning.f("hub.spawn_to_hall_m")])
	h.wizard.sprint = false
	var out := []
	var s := await _walk(h, AcademyHub.PATH_TO_HALL, 30.0, AcademyHub.HALL_DOOR.y, out)
	t.check(s > 0.0, "walking, he reaches the hall")
	t.check(out[0] > 0.0 and out[0] <= Tuning.f("hub.walk_to_hall_max_s"), "walking (no stride), the hall's doors in %.1f s (<= %.0f)" % [out[0], Tuning.f("hub.walk_to_hall_max_s")])
	t.check(h.player_pos().y > Tuning.f("hub.hall_floor_m") + 0.6, "up the steps onto the hall's floor (trunk at %.2f m)" % h.player_pos().y)
	await _done(h)
	h = _hub()
	await _steps(30)
	h.wizard.sprint = true
	out = []
	s = await _walk(h, AcademyHub.PATH_TO_HALL, 30.0, AcademyHub.HALL_DOOR.y, out)
	t.check(out[0] > 0.0 and out[0] < 0.75 * Tuning.f("hub.walk_to_hall_max_s"), "at the hub stride, %.1f s" % out[0])
	await _done(h)


func test_every_interaction_is_reachable_on_foot() -> void:
	var h := _hub()
	await _steps(4)
	# A walkability grid over the ward: a cell is floor where a ray down finds ground and a standing wizard's capsule fits;
	# neighbours connect within a step's height. Flood from the spawn.
	var space := h.get_world_3d().direct_space_state
	var cell := 0.5
	var x0 := AcademyHub.WARD.position.x + 0.5
	var y0 := AcademyHub.WARD.position.y + 0.5
	var nx := int((AcademyHub.WARD.size.x - 1.0) / cell)
	var ny := int((AcademyHub.WARD.size.y - 1.0) / cell)
	var floor_h := PackedFloat32Array()
	floor_h.resize(nx * ny)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.5
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = cap
	sq.collision_mask = VoxelPart.LAYER_WORLD
	for j in ny:
		for i in nx:
			var px := x0 + cell * float(i)
			var py := y0 + cell * float(j)
			var top := HubKit.at(px, py, 2.6)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3(0, -4.0, 0), VoxelPart.LAYER_WORLD))
			var fh := NAN
			if not hit.is_empty():
				fh = (hit.position as Vector3).y
				sq.transform = Transform3D(Basis(), Vector3(top.x, fh + 0.3 + 0.75, top.z))
				if not space.intersect_shape(sq, 1).is_empty():
					fh = NAN
			floor_h[j * nx + i] = fh
	var seen := PackedByteArray()
	seen.resize(nx * ny)
	var si := int(round((0.0 - x0) / cell))
	var sj := int(round((0.0 - y0) / cell))
	var queue: Array[int] = [sj * nx + si]
	seen[sj * nx + si] = 1
	t.check(not is_nan(floor_h[sj * nx + si]), "the spawn is floor")
	var reached: Array[Vector3] = []
	while not queue.is_empty():
		var c: int = queue.pop_back()
		var ci := c % nx
		var cj := c / nx
		reached.append(HubKit.at(x0 + cell * float(ci), y0 + cell * float(cj), floor_h[c]))
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni: int = ci + d.x
			var nj: int = cj + d.y
			if ni < 0 or nj < 0 or ni >= nx or nj >= ny:
				continue
			var n := nj * nx + ni
			if seen[n] == 1 or is_nan(floor_h[n]) or absf(floor_h[n] - floor_h[c]) > 0.22:
				continue
			seen[n] = 1
			queue.append(n)
	t.check(reached.size() > 4000, "a large walkable academy (%d cells of %.1f m)" % [reached.size(), cell])
	var missing: Array[String] = []
	for s: HubSpot in h.spots:
		var ok := false
		for p in reached:
			if Vector2(p.x - s.global_position.x, p.z - s.global_position.z).length() < s.reach - 0.3:
				ok = true
				break
		if not ok:
			missing.append("%s %s at %s" % [s.kind, s.title if s.title != "" else s.verb, s.global_position])
	t.check(missing.is_empty(), "every interactable (%d) is within reach of floor walkable from the spawn %s" % [h.spots.size(), missing])
	# Every place's door is on the walkable floor's edge: the hall's floor, the vestibule, the yard.
	for place in [[Vector2(0, 40), "the great hall"], [AcademyHub.LECTERN + Vector2(1.5, 0), "the library's vestibule"], [Vector2(-27, -15), "the practice yard"]]:
		var q: Vector2 = place[0]
		var i2 := int(round((q.x - x0) / cell))
		var j2 := int(round((q.y - y0) / cell))
		t.check(seen[j2 * nx + i2] == 1, "%s is reached on foot" % place[1])
	await _done(h)


func test_the_duel_dais_queues_finds_a_duel_and_opens_the_arch() -> void:
	var h := _hub()
	await _steps(30)
	h.wizard.sprint = true
	var asked: Array[String] = []
	h.duel_requested.connect(func(mode: String) -> void: asked.append(mode))
	t.check(h.arch_grille.get_children().any(func(c): return c is CollisionShape3D and not c.disabled), "the arch's grille is shut")
	var s := await _walk(h, AcademyHub.PATH_TO_DAIS, 25.0)
	t.check(s > 0.0 and s < Tuning.f("hub.walk_to_hall_max_s"), "at the stride, from the spawn to the Duel dais in %.1f s" % s)
	t.eq(h.queued, "duel", "standing on it joins its queue")
	await _steps(int(Tuning.f("hub.local_match_s") * 120.0) + 30)
	t.check(h.found, "the academy's bot is found after %.0f s" % Tuning.f("hub.local_match_s"))
	await _steps(4)
	t.check(h.arch_grille.get_children().all(func(c): return not (c is CollisionShape3D) or c.disabled), "the grille lifts out of the arch")
	var sp: HubSpot = h.pick_spot()
	t.check(sp != null and sp.verb == "Enter the duel", "the prompt offers to enter the duel")
	t.check(asked.is_empty(), "not entered yet")
	await _steps(int(Tuning.f("hub.accept_on_dais_s") * 120.0) + 30)
	t.check(asked.size() == 1 and asked[0] == "duel", "staying on the dais enters the duel, once (%s)" % [asked])
	# The sealed Ranked dais never queues.
	t.check(bool(h.daises["ranked"].locked), "the Ranked dais is sealed")
	h.leave_queue()
	await _steps(4)
	t.check(h.queued == "" and not h.found, "leaving the queue")
	await _done(h)


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)
	await get_tree().process_frame


func _until(s: AcademySession, state: String) -> bool:
	for i in 600:
		if s.state == state and not s._busy:
			return true
		await get_tree().process_frame
	return false


func test_session_walks_into_a_bot_match_and_back_to_the_same_dais() -> void:
	var s := AcademySession.start(self, true)
	await _steps(30)
	var h := s.scene as AcademyHub
	var walk := await _walk(h, AcademyHub.PATH_TO_DAIS, 25.0)
	t.check(walk > 0.0 and h.queued == "duel", "the session walks onto the Duel dais")
	await _steps(ceili(Tuning.f("hub.local_match_s") * Engine.physics_ticks_per_second) + 4)
	await _key(KEY_F)
	if not t.check(await _until(s, "duel") and s.scene is DuelMatch, "[F] enters a match"):
		await _done(s)
		return
	var m := s.scene as DuelMatch
	t.check(m.bot != null and m.bot.tier == Tuning.i("bot.default_tier") and not m.networked, "a local bot at the starting rank")
	t.check(m.court.caster.human and m.court.casting.draw_then_aim, "the player draws and aims against it")
	t.eq(m.rounds_to_win(), 2, "best of three")
	var results := []
	m.match_ended.connect(func(w: int, sc: Array) -> void: results.append([w, sc]))
	m.opts["between_s"] = 0.1
	for r in [1, 2]:
		if not t.check(await DuelKit.wait_round(self, m, r), "round %d opens" % r):
			await _done(s)
			return
		var ci := m.court.caster
		t.check(s.input._caster() == ci, "the hub controls follow the current court")
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
		t.check(await DuelKit.wait_phase(self, m, "fight", 480) and m.bowed == [true, true], "both bow, including the bot")
		if r == 1:
			ci.press(ci.wand_hand())
			t.check(ci.drawing, "drawing before Esc")
			await _key(KEY_ESCAPE)
			var step := m.step_n
			var bot_clock := m.bot.clock
			await _steps(12)
			t.check(s.ui.paused and not ci.drawing and m.step_n == step and m.bot.clock == bot_clock, "Esc cancels the line and stops the offline duel")
			await _key(KEY_ESCAPE)
			await _steps(4)
			t.check(not s.ui.paused and m.step_n > step, "Esc resumes the duel")
		m.wizard(1).f.die("decap")
	t.check(await DuelKit.wait_phase(self, m, "match_over", 240), "the HUD gets the verdict before leaving")
	t.check(await _until(s, "hub"), "a completed duel returns to the academy")
	t.check(is_instance_valid(s.theme) and is_equal_approx(s.theme.entry_s, 118.4), "rejoin the academy theme at its loop")
	t.check(results == [[0, [2, 0]]] and DuelMatch.current == null, "one victory and no lingering match (%s)" % [results])
	h = s.scene as AcademyHub
	if h == null:
		await _done(s)
		return
	await _steps(ceili((Tuning.f("hub.local_match_s") + Tuning.f("hub.accept_on_dais_s")) * Engine.physics_ticks_per_second) + 4)
	t.check(h.player_plan().distance_to(AcademyHub.PATH_TO_DAIS.back()) < Tuning.f("hub.dais_r_m") and h.queued == "", "back on the same dais without requeueing")
	await _key(KEY_F)
	if not t.check(await _until(s, "duel"), "an explicit [F] starts another duel"):
		await _done(s)
		return
	t.check(s.theme == null, "the theme releases the Music bus on rematch")
	m = s.scene as DuelMatch
	m.match_ended.connect(func(w: int, sc: Array) -> void: results.append([w, sc]))
	await _key(KEY_ESCAPE)
	s.ui.pause_action.emit("forfeit")
	t.check(s.ui.menu == "forfeit" and not m.decided, "forfeit asks first")
	s.ui.pause_action.emit("forfeit_yes")
	t.check(m.decided and m.winner == 1 and m.last.cause == "forfeit", "the confirmed forfeit is a loss")
	t.check(await _until(s, "hub") and not get_tree().paused and not s.ui.paused, "a forfeit returns to a live academy")
	t.check(is_instance_valid(s.theme) and is_equal_approx(s.theme.entry_s, 118.4), "forfeit also resumes the theme at its loop")
	t.check(results == [[0, [2, 0]], [1, [0, 0]]], "one result per match with no invented rounds (%s)" % [results])
	await _done(s)


func test_the_practice_yard_breaks_and_the_academy_repairs() -> void:
	var h := _hub()
	await _steps(30)
	t.check(not h.in_yard(), "the court is not the yard (the wand is sheathed there)")
	h.wizard.sprint = true
	var s := await _walk(h, YARD_PATH, 25.0)
	t.check(s > 0.0, "he walks into the practice yard (%.1f s)" % s)
	t.check(h.in_yard(), "and is in it")
	var dummy: Breakable = null
	for b in h.kit.placed:
		if is_instance_valid(b) and b.model == "hub_dummy" and Vector2(b.global_position.x, -b.global_position.z).distance_to(Vector2(-22.5, -11.0)) < 0.5:
			dummy = b
	t.check(dummy != null, "a straw dummy in the yard")
	var rec: HubRepair.Rec = h.repair.rec_of(dummy)
	t.check(rec != null and rec.zone == "yard", "the academy keeps it")
	var done0 := h.repair.done_count
	for k in 4:
		if not is_instance_valid(rec.b) or rec.b.broken:
			break
		h.practice_bolt(rec.b.global_position + Vector3(0, 1.0, 0))
		await _steps(60)
	t.check(not is_instance_valid(dummy) or dummy.broken, "the practice bolts break it")
	t.check(rec.hurt, "it waits for its repair")
	await _steps(int((Tuning.f("hub.repair_quiet_s") + Tuning.f("hub.repair_anticip_s") + Tuning.f("hub.repair_fly_s") + Tuning.f("hub.repair_stagger_s")) * 120.0) + 60)
	t.check(h.repair.done_count == done0 + 1 and is_instance_valid(rec.b) and not rec.b.broken, "after %.0f s quiet the academy repairs it" % Tuning.f("hub.repair_quiet_s"))
	t.check(rec.b != dummy and rec.b.model == "hub_dummy" and rec.b.global_position.distance_to(rec.slot.global_transform * rec.xform.origin) < 0.01, "whole again, where it stood")
	t.check(not rec.hurt, "and it can break again")
	await _done(h)


func test_everything_is_breakable_and_within_budget() -> void:
	var h := AcademyHub.new()
	add_child(h)
	h.build(true)       # with its lights and dressing (headless: no pieces fly)
	await _steps(2)
	var c := h.counts()
	t.check(c.breakables > 300, "the academy is built of Breakables (%d)" % c.breakables)
	t.check(c.breakables <= Tuning.i("hub.max_breakables"), "<= %d in the whole hub" % Tuning.i("hub.max_breakables"))
	t.check(c.yard_breakables <= Tuning.i("hub.yard_max_breakables") and c.yard_breakables > 20, "the yard's %d <= %d" % [c.yard_breakables, Tuning.i("hub.yard_max_breakables")])
	t.check(c.lights <= Tuning.i("hub.max_lights"), "%d lights <= %d" % [c.lights, Tuning.i("hub.max_lights")])
	t.check(c.shadowed <= Tuning.i("hub.max_shadowed"), "%d shadowed lights <= %d" % [c.shadowed, Tuning.i("hub.max_shadowed")])
	# Everything standing that is not bedrock, the ward or a marker is a Breakable.
	var loose: Array[String] = []
	for n in h.get_children():
		if n is StaticBody3D and not (n is Breakable) and n.name != "Bedrock" and n.name != "WardPlane" and not String(n.name).begins_with("WardPlane"):
			loose.append(String(n.name))
	t.check(loose.is_empty(), "no static, unbreakable structure %s" % [loose])
	var asleep := 0
	for b in h.kit.placed:
		if is_instance_valid(b) and not b.is_physics_processing():
			asleep += 1
	t.check(asleep == h.kit.placed.size(), "every Breakable sleeps until hit (%d/%d)" % [asleep, h.kit.placed.size()])
	var hall_kinds := {}
	for b in h.kit.placed:
		hall_kinds[b.model] = true
	for m in ["hub_portal", "hub_duel_arch", "hub_grille", "hub_dais", "hub_board", "hub_pool", "hub_lectern", "hub_dummy", "hub_roof_l", "hub_stair", "hub_troof_meta", "hub_troof_lab"]:
		t.check(hall_kinds.has(m), "%s is a Breakable" % m)
	await _done(h)


func test_a_calm_screen_shows_nothing_and_the_book_opens() -> void:
	var s := AcademySession.start(self, true)
	await _steps(30)
	var h := s.scene as AcademyHub
	t.check(h != null and s.in_hub, "the session opens in the academy")
	await get_tree().process_frame
	t.eq(s.ui.shown_count(), 1, "a calm screen has the one line of what is next")
	s.set_guidance(false)
	await get_tree().process_frame
	t.eq(s.ui.shown_count(), 0, "and with the guidance off no screen element at all")
	s.set_guidance(true)
	t.check(not h.magister.overlay.visible, "no crosshair outside the practice yard")
	h.wizard.sprint = true
	var ws := await _walk(h, LECTERN_PATH, 20.0)
	t.check(ws > 0.0, "he walks into the library's vestibule (%.1f s, at %s)" % [ws, h.player_plan()])
	await _steps(30)
	await _look_at(h, HubKit.at(AcademyHub.LECTERN.x, AcademyHub.LECTERN.y, 1.15))
	await get_tree().process_frame
	t.check(s.focus != null and s.focus.verb == "Open the book", "looking at the lectern, the prompt offers the book (%s)" % (s.focus.verb if s.focus != null else "none"))
	t.check(s.ui.prompt != null, "the prompt shows")
	s.use()
	await get_tree().process_frame
	t.check(h.book_open and s.ui.book != null, "[E] opens the book")
	t.check(s.ui.prompt == null, "no prompt over the open book")
	h._toggle_book()
	await get_tree().process_frame
	t.check(not h.book_open and s.ui.book == null, "and closes it")
	s.open_pause()
	await get_tree().process_frame
	var ids: Array = s.ui.items.map(func(it): return it[0])
	t.check(ids.has("resume") and ids.has("settings") and ids.has("arrive") and ids.has("quit"), "the pause overlay: Resume, Settings, Arrive in, Quit (%s)" % [ids])
	t.check(not ids.has("leave_queue"), "Leave the queue only when queued")
	t.eq(s.ui.focused_id(), "resume", "the focus starts on Resume (keyboard and gamepad)")
	s.pause_back()
	t.check(not s.ui.paused, "Esc / B closes it")
	s.queue_free()
	await _steps(2)
	Physique.forced = ""
