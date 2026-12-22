extends "res://tests/duel_a_kit.gd"
## Run via tools/league_probe.py. The two clients can send pen input, a
## draft choice, a queue request and a forfeit. Only this isolated test
## server scripts the ordinary round verdicts, after both real releases.
const PLAYERS := ["alice", "bob"]
const SCHOOLS := ["water", "earth"]
const ROTATION := ["courtyard", "library", "lake", "courtyard", "lake"]
const SCENES := {
	"courtyard": "res://scripts/ordan/courtyard.gd",
	"library": "res://scripts/ordan/maps/library_duel.gd",
	"lake": "res://scripts/ordan/maps/frozen_lake.gd",
}
var role := ""
var scratch := ""
var ledger := ""
var actor: Variant
var done_testing := false
var deadline := 0
var played := 0
var current_round := 0
var last_state := ""
var rounds := []
var holes := []
var refrozen := false
var party_start := Vector2.ZERO
var pulled := []
var party_before := {}
var pulse_time := -1.0

# Server only. The opaque handles never appear in logs.
var handles := []
var last_match := 0
var released := [false, false]
var casts := [0, 0]
var lake_casts := [0, 0]
var verdicts := 0
var round_decided := false

# Client only.
var joined := 0
var picked := 0
var completed := 0
var join_at := 0
var drawn := false
var fired := false
var forfeited := false
var sent := 0
var lake_sent := 0
var holes_at := -1.0
var frame_count := 0
var outcomes := []
var review_only := false
var review_step := 0
var review_seat := -1
var samples := []
var original_result := {}


func _isolated() -> bool:
	scratch = OS.get_environment("ORDAN_LEAGUE_PROBE_DIR").replace("\\", "/").simplify_path()
	if not scratch.is_absolute_path() or not scratch.get_file().begins_with("run-"):
		return false
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var expected := scratch.path_join(role) + "/"
	return user.to_lower().begins_with(expected.to_lower()) and DisplayServer.get_name() == "headless" \
		and Save.path == "user://test_save_%d.json" % OS.get_process_id()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	review_only = args.size() == i + 4 and args[i + 2] == "--review" and args[i + 3] == "--friend"
	if i < 2 or (not review_only and args.size() != i + 2) or args[i] not in ["server", "alice", "bob"]:
		_finish(false, "use tools/league_probe.py")
		return
	role = args[i]
	var port := int(args[i + 1])
	if port < 1024 or port > 65535 or not _isolated() or (review_only and Net.steam_ready):
		_finish(false, "expected isolated headless test profiles")
		return
	var kind := "server" if role == "server" else "client"
	var path := "res://scripts/duel/league/league_%s.gd" % kind
	if not ResourceLoader.exists(path):
		_finish(false, "missing league " + kind)
		return
	var script: Script = load(path)
	if script == null or not script.can_instantiate():
		_finish(false, "could not load league " + kind)
		return
	actor = script.new()
	add_child(actor)
	deadline = Time.get_ticks_msec() + (460000 if role == "server" else 315000)
	if role == "server":
		ledger = "user://league_probe_%d.json" % OS.get_process_id()
		if not actor.open_server({"probe": not review_only, "port": port, "path": ledger, "loopback": true}) or not _seed_players():
			_finish(false, "server setup")
			return
		print("LEAGUE_READY")
	else:
		var handle := FileAccess.get_file_as_string(scratch.path_join(role + ".handle"))
		if handle.length() != 32 or not handle.is_valid_hex_number(false):
			_finish(false, "missing test handle")
			return
		var server_id := FileAccess.get_file_as_string(scratch.path_join("server.id"))
		if server_id.length() != 32 or not server_id.is_valid_hex_number(false):
			_finish(false, "missing server identity")
			return
		Save.set_value("league_server_" + server_id, handle)
		Save.set_value("first_lesson_done", true)
		if review_only:
			# Install the same desktop ledger in a headless test process.
			# Neither the network nor the match uses short probe rules.
			actor._theme = ThemePlayer.make(actor)
			actor.view = preload("res://scripts/duel/league/queue_view.gd").open(actor)
			actor.view.join_requested.connect(actor.join)
			actor.view.leave_requested.connect(actor._leave)
			actor.received.connect(_terminal_pose)
		actor.open_client({"probe": not review_only, "port": port, "address": "127.0.0.1"})


func _seed_players() -> bool:
	var store: Variant = actor.store
	var server_file := FileAccess.open(scratch.path_join("server.id"), FileAccess.WRITE)
	if server_file == null:
		return false
	server_file.store_string(store.server_id)
	server_file.close()
	var seeds := 0 if review_only else 9
	var dummy: String = "" if review_only else store.issue()
	if not review_only and dummy.is_empty():
		return false
	for player: String in PLAYERS:
		var handle: String = store.issue()
		if handle.is_empty():
			return false
		handles.append(handle)
		for i in seeds:
			if not store.settle("seed-%s-%d" % [player, i], [handle, dummy], 0, false):
				return false
		var p: Dictionary = store.profile(handle)
		if p.games != seeds or p.wins != seeds or p.lesson or p.eligible:
			return false
		var file := FileAccess.open(scratch.path_join(player + ".handle"), FileAccess.WRITE)
		if file == null:
			return false
		file.store_string(handle)
		file.close()
	return true


func _physics_process(_dt: float) -> void:
	if done_testing or actor == null:
		return
	if Time.get_ticks_msec() >= deadline:
		_finish(false, "timeout in " + last_state)
		return
	var state: String = actor.state
	if state != last_state:
		last_state = state
		print("LEAGUE_STATE ", role, " ", state, " matches ", played)
	if state == "error":
		_finish(false, "network error")
	elif role == "server":
		_server()
	else:
		_client()


func _server() -> void:
	if played == (1 if review_only else 5) and FileAccess.file_exists(scratch.path_join("alice.done")) and FileAccess.file_exists(scratch.path_join("bob.done")):
		_verify_store()
		return
	var m: DuelMatch = actor.m
	if actor.state != "play" or not is_instance_valid(m) or m._building:
		return
	if last_match != m.get_instance_id():
		last_match = m.get_instance_id()
		played += 1
		current_round = 0
		if played > 5 or actor.ids.size() != 2 or not actor.ids.has(handles[0]) or not actor.ids.has(handles[1]):
			_finish(false, "different opponents")
			return
		if verdicts != mini(played - 1, 2) * 2:
			_finish(false, "missing scripted round")
			return
		if played == 5:
			for i in 2:
				party_before[PLAYERS[i]] = actor.store.profile(handles[i]).duplicate(true)
	if current_round != m.round_i:
		if not _verify_round(m):
			return
		current_round = m.round_i
		round_decided = false
		released = [false, false]
		for seat in 2:
			var cs: Caster = m.casters[seat]
			cs.cast.connect(_cast)
		print("LEAGUE_ROUND ", played, " ", current_round)
	if played == 3 and m.phase == "fight":
		_observe_ice(m)
	if played == 5 and m.phase == "fight":
		_observe_party(m)
	if played < 3 and m.phase == "fight" and not round_decided:
		if released[0] and released[1] and m.clock >= 2.8:
			var win: int = actor.ids.find(handles[played - 1])
			round_decided = true
			verdicts += 1
			if review_only:
				print("LEAGUE_REVIEW scripted verdict after both casts, round ", current_round)
			m.court.rules.round_over.emit(win, 1 - win, "body")
		elif m.clock > 15.0:
			_finish(false, "missing ordinary releases " + str(released))


func _cast(ev: CastEvent) -> void:
	if ev.slot not in [0, 1] or played > 3 or ev.stroke == null or ev.stroke.size() < 3 \
			or ev.spec.form != "bolt" or ev.spec.backfire or ev.charged_at < 0.0 or ev.auto_fired:
		_finish(false, "unexpected cast")
		return
	var who := handles.find(actor.ids[ev.slot])
	if played == 3:
		var expected := "fire" if lake_casts[who] == 0 else "ice"
		if lake_casts[who] >= 2 or ev.spec.subject != expected or (expected == "ice" and holes.size() != 2):
			_finish(false, "expected a fire bolt then an ice bolt per player")
			return
		lake_casts[who] += 1
	else:
		if released[ev.slot] or ev.spec.subject != "fire":
			_finish(false, "unexpected ordinary cast")
			return
		released[ev.slot] = true
		casts[who] += 1
	print("LEAGUE_CAST ", PLAYERS[who], " ", played, " ", current_round, " ", ev.spec.subject)


func _verify_round(m: DuelMatch) -> bool:
	var id: String = ROTATION[played - 1]
	var ranked := played == 4
	var party := played == 5
	if actor.arena != id or m.opts.arena != id or m.court.get_script().resource_path != SCENES[id] \
			or actor.ranked != ranked or m.opts.ranked != ranked or actor.party != party or m.opts.party != party:
		_finish(false, "wrong arena or queue in play")
		return false
	if m.court.has_node("PartyRules") != (party and role == "server"):
		_finish(false, "gravity events must run only on the party authority")
		return false
	var alice_seat: int = actor.ids.find(handles[0]) if role == "server" else (actor.local_seat if role == "alice" else 1 - actor.local_seat)
	var expected := [] if party else [SCHOOLS[alice_seat], SCHOOLS[1 - alice_seat]]
	if m.opts.get("bans", []) != expected or (role != "server" and actor.bans != expected):
		_finish(false, "wrong draft order")
		return false
	for cs: Caster in m.casters:
		if cs.schools_banned != expected or cs.ctx.ranked != ranked:
			_finish(false, "draft or ranked mode missing on caster")
			return false
	if id == "lake":
		var ice: Variant = m.court.get_node_or_null("LakeIce")
		if not is_instance_valid(ice) or not ice.snapshot().is_empty():
			_finish(false, "expected intact ice at round start")
			return false
	rounds.append([played, m.round_i, id, expected, DuelMatch.Arenas.layout(m.court)])
	return true


func _observe_ice(m: DuelMatch) -> void:
	# Sample the gameplay state independently on the host and both replicas.
	var cells: Array = m.court.get_node("LakeIce").snapshot()
	if cells.size() == 2 and holes.is_empty():
		for cell: Vector2i in cells:
			holes.append(str(cell))
		holes.sort()
		holes_at = m.clock
		print("LEAGUE_THAW ", holes)
	elif cells.is_empty() and holes.size() == 2 and not refrozen:
		refrozen = true
		print("LEAGUE_REFROZEN")
	elif cells.size() > 2 or (refrozen and not cells.is_empty()) or (not refrozen and m.clock > 12.0):
		_finish(false, "incomplete thaw and refreeze, open cells " + str(cells))


func _observe_party(m: DuelMatch) -> void:
	# No movement commands. Verify the first pulse on the authority and
	# measure the independent replicated body positions on both clients.
	var x := Vector2(m.wizard(0).f.torso.global_position.x, m.wizard(1).f.torso.global_position.x)
	if m.clock >= 3.0 and m.clock < 3.9:
		party_start = x
	var pulses := 0
	for event: Dictionary in m.round_log:
		if event.what != "party":
			continue
		pulses += 1
		if role != "server" or event.get("id") != "pull" or event.get("index") != 0 or pulses != 1:
			_finish(false, "unexpected gravity event")
			return
		if pulse_time < 0.0:
			pulse_time = m.clock
			if absf(pulse_time - 4.0) > 0.05:
				_finish(false, "first pull at " + str(pulse_time))
				return
	if m.clock >= 4.6 and pulled.is_empty():
		var change := Vector2(x.x - party_start.x, party_start.y - x.y)
		if party_start.y - party_start.x < 10.0 or change.x < 0.5 or change.y < 0.5:
			_finish(false, "both wizards must move inwards " + str(party_start) + " -> " + str(x))
			return
		pulled = [change.x, change.y]
		print("LEAGUE_PULL ", m.clock, " ", pulled)


func _verify_store() -> void:
	var saved: Variant = actor.store.get_script().new()
	var expected := 2 if review_only else 4
	if not saved.open(ledger) or saved.server_id != actor.store.server_id or casts != [expected, expected] or verdicts != expected:
		_finish(false, "server ledger or ordinary verdicts")
		return
	if not review_only and (lake_casts != [2, 2] or not refrozen):
		_finish(false, "lake releases or surface state")
		return
	if not review_only and (pulse_time < 0.0 or pulled.size() != 2):
		_finish(false, "missing party pull")
		return
	var reports := {}
	for i in 2:
		var p: Dictionary = saved.profile(handles[i])
		if not _profile_ok(p, PLAYERS[i], played) or p != actor.store.profile(handles[i]) or (not review_only and p != party_before[PLAYERS[i]]):
			_finish(false, "durable server profile")
			return
		reports[PLAYERS[i]] = _safe_profile(p)
	_finish(true, "verified", {"profiles": reports, "casts": casts, "lake_casts": lake_casts,
		"verdicts": verdicts, "pulse_time": pulse_time})


func _profile_ok(p: Dictionary, player: String, stage: int) -> bool:
	if review_only:
		return not p.is_empty() and p.lesson and not p.eligible and p.games == stage and p.wins == int(stage == 1 and player == "alice") \
			and p.placements == 0 and p.rating == 1500.0 and p.rd == 350.0
	var has_win := stage >= 2 or (stage == 1 and player == "alice")
	var wins := 9 + int(has_win) + int(stage >= 3 and player == "alice")
	if p.is_empty() or not p.lesson or p.eligible != has_win or p.wins != wins:
		return false
	if p.games != 9 + mini(3, stage) or p.season.is_empty() or p.rank != "Initiate":
		return false
	if stage < 4:
		return p.placements == 0 and p.rating == 1500.0 and p.rd == 350.0
	return p.placements == 1 and p.rd < 350.0 and (p.rating < 1500.0 if player == "alice" else p.rating > 1500.0)


func _safe_profile(p: Dictionary) -> Dictionary:
	return {"rating": p.rating, "rd": p.rd, "placements": p.placements, "games": p.games,
		"wins": p.wins, "season": p.season, "eligible": p.eligible}


func _terminal_pose(frame: Dictionary) -> void:
	if frame.get("phase") != "match_over":
		return
	# The replica has already finished. Only lift the headless UI guard
	# here, before the next reliable packet. Production code must still
	# validate the saved result and decide whether to open the review.
	var m: DuelMatch = actor.m
	if m.phase != "match_over" or m.rounds.size() != 2 or not m.headless() or m.has_node("DuelReview") \
			or not actor.last_result.is_empty() or m.opts.get("probe", false) or not m.opts.get("replica", false):
		_finish(false, "expected a finished replica before the saved result")
		return
	for bout: Dictionary in m.rounds:
		if not bout.get("winner_slot") is int or bout.winner_slot != m.winner:
			_finish(false, "round winner lost in transit")
			return
	m.opts.headless = false


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		get_viewport().push_input(event)


func _review() -> void:
	if review_step == 2:
		return # The picker defers the callback until after the input event.
	var m: DuelMatch = actor.m
	var view: Variant = m.get_node_or_null("DuelReview/Review")
	if not is_instance_valid(view) or actor.view.visible or not actor.waiting or view._local != actor.local_seat \
			or m.archive == null or not m.archive.complete(2) or actor.last_result.is_empty():
		_finish(false, "expected two complete rounds and an isolated picker")
		return
	if review_step == 0:
		original_result = actor.last_result.duplicate(true)
		review_seat = actor.local_seat
		for reel: Dictionary in m.archive.reels:
			samples.append(reel.frames.size())
		_key(KEY_R)
		if not view.reviewing or not view.stage.playing or view.stage.index != 0:
			_finish(false, "first round did not start")
			return
		_key(KEY_TAB)
		_key(KEY_1)
		if view.stage.index != 1 or view.stage.camera != 0 or not view.stage.playing:
			_finish(false, "second round or camera selection failed")
			return
		review_step = 1
		return
	if view.stage.clock <= 0.0:
		return
	var elapsed: float = view.stage.clock
	_key(KEY_ESCAPE)
	if view.reviewing or actor.state != "review" or actor.view.visible:
		_finish(false, "Esc did not return to the picker")
		return
	print("LEAGUE_REVIEW ", role, " seat=", review_seat, " samples=", samples, " elapsed=", elapsed)
	review_step = 2
	_key(KEY_ENTER)


func _client() -> void:
	if review_only and actor.state == "review":
		_review()
		return
	if actor.state == "result" and completed < played:
		_result()
		return
	if actor.state in ["lobby", "result"] and joined == completed and Time.get_ticks_msec() >= join_at:
		if not _profile_ok(actor.profile, role, completed):
			_finish(false, "pre-queue eligibility")
			return
		if actor.profile.get("arenas") != ["courtyard", "library", "lake", "alchemy_lab", "greenhouse", "graveyard"] \
				or actor.profile.get("ranked_arenas") != ["courtyard", "library"]:
			_finish(false, "wrong lobby pools")
			return
		joined += 1
		if review_only:
			_key(KEY_1)
		elif joined == 5:
			party_before = actor.profile.duplicate(true)
			actor.join(false, true)
		else:
			actor.join(joined == 4)
		return
	if actor.state == "draft" and picked < joined:
		if joined == 5 or actor.party or actor.ranked != (joined == 4) or joined != played + 1 or actor.arena != ROTATION[joined - 1]:
			_finish(false, "queue mismatch")
			return
		picked = joined
		actor.pick(SCHOOLS[PLAYERS.find(role)])
		return
	if actor.state != "play" or actor.waiting or not is_instance_valid(actor.m) or actor.m._building:
		return
	var m: DuelMatch = actor.m
	if played != joined:
		if picked != mini(joined, 4) or actor.local_seat not in [0, 1]:
			_finish(false, "client draft")
			return
		played = joined
		current_round = 0
		forfeited = false
	frame_count = maxi(frame_count, int(actor.frames))
	if current_round != m.round_i and m.phase == "bow":
		if not _verify_round(m):
			return
		current_round = m.round_i
		drawn = false
		fired = false
		actor.commands.press(R)
		actor.commands.unpress(R)
		print("LEAGUE_BOW ", played, " ", current_round)
	if m.phase != "fight" or current_round != m.round_i:
		return
	if played == 3:
		_lake_fight(m)
		return
	if played == 4:
		if role == "alice" and not forfeited and m.clock > 1.2:
			forfeited = true
			print("LEAGUE_FORFEIT during ranked fight")
			actor.forfeit()
		return
	if played == 5:
		_observe_party(m)
		if not done_testing and role == "bob" and not forfeited and m.clock > 5.2:
			forfeited = true
			actor.forfeit()
		return
	if not drawn and m.clock > 0.25:
		drawn = true
		actor.commands.stroke(stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)}))
	elif drawn and actor.commands.charged and not fired:
		fired = true
		sent += 1
		# Clear the opponent. The verdict should come from the scripted
		# round end, not a chance critical hit on either body.
		actor.commands.aim(m.cams[actor.local_seat].yaw, 0.60)
		actor.commands.press(R)
		actor.commands.unpress(R)


func _lake_fight(m: DuelMatch) -> void:
	_observe_ice(m)
	if done_testing:
		return
	if lake_sent == 2:
		if role == "bob" and refrozen and not forfeited and m.clock > 6.0:
			forfeited = true
			actor.forfeit()
		return
	# The two spawns face in opposite directions. Hit separate floes a few
	# metres ahead, then aim back through the same openings with ice.
	if lake_sent == 1 and (holes_at < 0.0 or m.clock < holes_at + 0.75):
		return
	if not drawn and m.clock > 0.25 and not actor.commands.charged:
		var symbol := "M" if lake_sent == 0 else "triangle"
		drawn = actor.commands.stroke(stroke(symbol, "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)}))
		if not drawn:
			_finish(false, "could not start lake stroke")
	elif drawn and actor.commands.charged:
		drawn = false
		lake_sent += 1
		actor.commands.aim(m.cams[actor.local_seat].yaw, -0.64)
		actor.commands.press(R)
		actor.commands.unpress(R)


func _result() -> void:
	var verdict: Dictionary = actor.last_result
	var won := int((played in [1, 3, 5]) == (role == "alice"))
	if verdict.is_empty() or verdict.ranked != (played == 4) or verdict.get("party", false) != (played == 5) \
			or verdict.won != won or not _profile_ok(actor.profile, role, played):
		_finish(false, "incorrect result or profile")
		return
	if played < 3:
		var expected := [2, 0] if won == 1 else [0, 2]
		if verdict.score != expected or verdict.delta != 0 or sent != 2 * played or verdict.reason != "":
			_finish(false, "ordinary score, casts or delta")
			return
	elif played == 3:
		var reason := "You left" if role == "bob" else "Opponent left"
		if forfeited != (role == "bob") or verdict.reason != reason or verdict.score != [0, 0] \
				or verdict.delta != 0 or lake_sent != 2 or not refrozen:
			_finish(false, "lake result, casts or ice state")
			return
	elif played == 4:
		var reason := "You left" if role == "alice" else "Opponent left"
		if forfeited != (role == "alice") or verdict.reason != reason or (verdict.delta > 0.0) != (won == 1) \
				or absf(actor.profile.rating - 1500.0 - verdict.delta) > 0.01:
			_finish(false, "forfeit reason or rating delta")
			return
	else:
		var reason := "You left" if role == "bob" else "Opponent left"
		if forfeited != (role == "bob") or verdict.reason != reason or verdict.score != [0, 0] \
				or verdict.delta != 0 or actor.profile != party_before or pulled.size() != 2:
			_finish(false, "party result, motion or profile changed")
			return
	outcomes.append(won)
	completed = played
	print("LEAGUE_VERDICT ", played, " ", won, " ", verdict.score, " delta ", verdict.delta)
	if review_only:
		if review_step != 2 or not actor.view.visible or actor.view.state != "result" or actor.m != null \
				or actor.last_result != original_result or actor.profile != original_result.profile:
			_finish(false, "missing review or changed verdict")
			return
		_key(KEY_ESCAPE)
		if actor.view.state != "lobby" or actor.state != "result":
			_finish(false, "could not return to the lobby without rejoining")
			return
	elif completed < 5:
		join_at = Time.get_ticks_msec() + 550
		return
	# Keep the server alive until both clients have seen their final result.
	var marker := FileAccess.open(scratch.path_join(role + ".done"), FileAccess.WRITE)
	if marker == null:
		_finish(false, "cannot acknowledge test completion")
		return
	marker.close()
	var fields := {"profile": _safe_profile(actor.profile), "outcomes": outcomes,
		"frames": frame_count, "casts": sent, "lake_casts": lake_sent}
	if review_only:
		fields.merge({"samples": samples, "seat": review_seat, "returned": true})
	_finish(true, "verified", fields)


func _finish(ok: bool, reason: String, fields := {}) -> void:
	if done_testing:
		return
	done_testing = true
	var report := {"role": role, "passed": ok, "reason": reason, "matches": played,
		"rounds": rounds, "thawed": holes, "refrozen": refrozen, "pulled": pulled}
	report.merge(fields)
	print("LEAGUE_RESULT ", JSON.stringify(report))
	if is_instance_valid(actor):
		if actor.has_method("close"):
			actor.close()
		else:
			actor.queue_free()
		await frames(6)
	get_tree().quit(0 if ok else 1)
