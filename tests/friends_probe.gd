extends "res://tests/duel_a_kit.gd"
## Real ENet inputs, poses, gravity, ice, elimination and round transitions.
## Only this isolated test authority scripts knockouts to finish both rounds.
var actor: Variant
var role := ""
var count := 0
var teams := false
var winner := -1
var deadline := 0
var done_testing := false
var rounds := []
var seat := -1
var observed := 0
var bow := false
var drawn := false
var fired := false
var casts := {}
var arena := ""
var dodged := false
var dash_m := 0.0
var holes := 0
var out_seen := false
var movement := 0.0
var warning := ""
var pulse := ""
var start: Vector3
var scratch := ""
var _state := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	role = args[i]
	var port := int(args[i + 1])
	count = OS.get_environment("ORDAN_FRIENDS_PROBE").to_int()
	teams = OS.get_environment("ORDAN_PROBE_TEAMS") == "1"
	winner = (count >> 1) if teams else count - 1
	arena = OS.get_environment("ORDAN_PROBE_ARENA")
	scratch = OS.get_environment("ORDAN_LEAGUE_PROBE_DIR").replace("\\", "/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not scratch.is_absolute_path() or not scratch.get_file().begins_with("run-") or count <= 2 \
			or not DuelMatch.Arenas.valid_room(count, teams) or arena not in DuelMatch.Arenas.GROUP \
			or not user.to_lower().begins_with(scratch.path_join(role).to_lower() + "/") \
			or DisplayServer.get_name() != "headless" or Save.path != "user://test_save_%d.json" % OS.get_process_id():
		_finish(false, "use tools/league_probe.py --friends 3 or 4, or --friends 6 --teams")
		return
	deadline = Time.get_ticks_msec() + 300000
	if role == "server":
		actor = preload("res://scripts/duel/league/league_server.gd").new()
		add_child(actor)
		if not actor.open_server({"probe": true, "port": port, "players": count, "teams": teams, "friends_arena": arena}):
			_finish(false, "server startup")
			return
		actor.net.message.connect(_watch_input)
		print("LEAGUE_READY")
	else:
		actor = preload("res://scripts/duel/league/league_client.gd").new()
		add_child(actor)
		actor.open_client({"probe": true, "port": port, "address": "127.0.0.1"})


## Observe commands after dispatch. Only this isolated probe records them.
func _watch_input(kind: String, data: Variant, peer: int) -> void:
	if kind != "duel_in" or data.get("op") != "input" or actor.state != "play" or actor.m._building:
		return
	var s: int = actor.seats.find(peer)
	if s < 0 or actor.m.round_i != 1 or data.body.ops.is_empty():
		return
	var cmd: Variant = actor._commands[s]
	var ci: CasterInput = actor.m.inputs[s]
	if cmd._last != data.body.seq or data.body.ops[0].x != cmd.PEN or data.body.ops[-1].x != cmd.PEN:
		print("INPUT ", s, " ", actor.m.clock, " seq=", data.body.seq, " accepted=", cmd._last, " ops=",
			data.body.ops[0].x, "..", data.body.ops[-1].x, " state=", ci.state(), " can_draw=", ci.can_begin(R))


func _physics_process(_dt: float) -> void:
	if done_testing or actor == null:
		return
	if Time.get_ticks_msec() >= deadline or actor.state in ["error", "draft", "lobby"]:
		_finish(false, "timeout or wrong state " + str(actor.state))
		return
	if actor.state != _state:
		_state = actor.state
		print("STATE ", role, " ", _state, " ", Time.get_ticks_msec())
	var server := role == "server"
	if server and actor.state == "idle" and observed > 0:
		if DirAccess.get_files_at(scratch).size() >= count:
			_finish(observed == 2 and casts.size() == count and actor.store.server_id.is_empty(), "referee")
		return
	if actor.state == "result":
		var verdict: Dictionary = actor.last_result
		var marker := FileAccess.open(scratch.path_join(role + ".done"), FileAccess.WRITE)
		marker.close()
		_finish(observed == 2 and out_seen and fired and verdict.winner == winner \
			and verdict.teams == teams and not verdict.forfeit \
			and verdict.score == _scores(2) and actor.profile.is_empty(), "standing")
		return
	if actor.state != "play" or (not server and actor.waiting):
		return
	var m: DuelMatch = actor.m
	if not is_instance_valid(m) or m._building:
		return
	if m.opts.arena != arena or actor.arena != arena or not actor.party or actor.ranked or actor.players != count or m.score.size() != count \
			or actor.teams != teams or m.opts.teams != teams or m.opts.party == teams \
			or m.court.wizards.size() != count or m.court.has_node("PartyRules") != (server and not teams):
		_finish(false, "wrong mode")
		return
	if observed != m.round_i:
		observed = m.round_i
		seat = 0 if server else actor.local_seat
		bow = false
		rounds.append(DuelMatch.Arenas.layout(m.court))
		print("FRIENDS ", role, " seat ", seat, " round ", observed, " layout ", rounds.back())
		if server and observed == 1:
			for cs: Caster in m.casters:
				cs.cast.connect(_cast)
				cs.fizzled.connect(func(st: Stroke, _p: Vector3): print("FIZZLE ",cs.wizard.slot," ",st.size()," ",st.duration()))
				cs.charged.connect(func(ev: CastEvent): print("CHARGE ",ev.slot," ",ev.spec.form," ",ev.stroke.duration()))
				cs.cancelled.connect(func(_st: Stroke, info: Dictionary): print("CANCEL ",cs.wizard.slot," ",info.reason))
				cs.refused.connect(func(ev: CastEvent): print("REFUSED ",ev.slot," ",ev.spec.form))
		if observed == 2 and (m.is_out(0) or m.score.back() != 1 or (arena == "lake" and not m.court.ice.snapshot().is_empty())):
			_finish(false, "round not restored")
			return
		if observed == 2 and m.score != _scores(1):
			_finish(false, "first round did not score for every winner")
			return
	if m.phase == "bow" and not server and not bow:
		bow = true
		actor.commands.press(R)
		actor.commands.unpress(R)
	if m.phase != "fight":
		return
	if observed == 1:
		if not teams:
			var next: Dictionary = preload("res://scripts/duel/party_rules.gd").current(m)
			if next.index == 1 and next.due > 0.0 and next.due <= Tuning.f("party.warning_s"):
				warning = next.id
			if next.index == 1 and next.due < -0.1 and pulse.is_empty():
				if server:
					for event in m.round_log:
						if event.what == "party" and event.index == 1:
							pulse = event.id
				else:
					pulse = next.id
		var pos := m.wizard(seat).f.torso.global_position
		if m.clock < 2.0:
			start = pos
		if m.clock > 4.5:
			movement = maxf(movement, Vector2(start.x, start.z).length() - Vector2(pos.x, pos.z).length())
		if arena == "lake":
			holes = maxi(holes, m.court.ice.snapshot().size())
		if m.is_out(0) and not m.is_out(1):
			out_seen = true
		if not server:
			if not drawn and m.clock > 0.6 + 0.1 * seat:
				drawn = actor.commands.stroke(stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)}))
			elif drawn and actor.commands.charged and not fired:
				actor.commands.aim(m.cams[seat].yaw, -0.64 if arena == "lake" else 0.0)
				actor.commands.press(R)
				actor.commands.unpress(R)
				fired = true
				print("FIRE ", seat, " ", m.clock)
	else:
		var origin: Vector3 = m.court.spawns[seat].position
		if not server and not dodged and m.clock > 0.4:
			var axis := origin.normalized() if arena == "lake" else Vector3(0, 0, 1 if origin.z >= 0 else -1)
			if arena == "library" and is_zero_approx(origin.z):
				# The centre member of a trio starts between two dividers.
				axis = -origin.normalized()
			var cam: MagisterCam = m.cams[seat]
			actor.commands.move(Vector2(axis.dot(cam.flat_right()), axis.dot(cam.flat_forward())))
			actor.commands.dodge()
			dodged = true
		elif not server and dodged and m.clock > 0.55:
			actor.commands.move(Vector2.ZERO)
		var here := m.wizard(seat).f.torso.global_position
		dash_m = maxf(dash_m, Vector2(origin.x - here.x, origin.z - here.z).length())
	if server:
		if observed == 1 and m.clock > 5.0 and not m.is_out(0):
			m.court.rules._out(m.wizard(0), "ko")
		if teams and observed == 2 and m.clock > 1.5 and not m.is_out(winner):
			# Only the last member survives to clinch the match.
			for i in range(winner, count - 1):
				m.court.rules._out(m.wizard(i), "ko")
		var first_end := 6.5 if teams else Tuning.f("party.first_s") + Tuning.f("party.interval_s") + 0.9
		if m.clock > (first_end if observed == 1 else 2.0):
			for i in winner:
				m.court.rules._out(m.wizard(i), "ko")


func _scores(points: int) -> Array:
	var scores := []
	for s in count:
		scores.append(points if s >= winner else 0)
	return scores


func _cast(ev: CastEvent) -> void:
	print("RELEASE ", ev.slot, " ", ev.spec.form, " backfire=", ev.spec.backfire, " duration=", ev.stroke.duration())
	if ev.spec.form == "bolt" and not ev.spec.backfire and ev.stroke != null and ev.stroke.size() > 2:
		casts[ev.slot] = true


func _finish(ok: bool, reason: String) -> void:
	if done_testing:
		return
	done_testing = true
	ok = ok and (teams or (movement > 0.4 and warning == pulse and pulse in ["whirl", "leap", "rush"])) \
		and dash_m > 1.0 and (holes >= 2 if arena == "lake" else holes == 0)
	print("LEAGUE_RESULT ", JSON.stringify({"passed": ok, "reason": reason, "role": role, "seat": seat,
		"rounds": rounds, "arena": arena, "teams": teams, "pulse": pulse, "dodge_m": dash_m, "casts": casts.keys(), "holes": holes, "pull_m": movement, "out_seen": out_seen}))
	if is_instance_valid(actor):
		if actor.has_method("close"):
			actor.close()
		else:
			actor.queue_free()
		await frames(6)
	get_tree().quit(0 if ok else 1)
