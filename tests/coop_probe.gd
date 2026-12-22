extends "res://tests/duel_a_kit.gd"
## Real loopback clients use the private lobby, bow, spectate and move again.
## Only this isolated referee shortens countdowns and supplies knockouts.
const Kit := preload("res://tests/coop_kit.gd")
const MothBeasts := preload("res://scripts/duel/coop_creatures.gd")
const BOSSES := {5: "forgotten_lecturer", 10: "moth_mother"}
const LAKE_BOSSES := {5: "forgotten_lecturer", 10: "devouring_cloud"}
const LIBRARY_BOSSES := {5: "forgotten_lecturer", 10: "open_tome"}
var printed_page := false
var page_cells := 0
var page_frame := []

var actor: Variant
var role := ""
var server := false
var count := 0
var difficulty := 0
var arena := ""
var scratch := ""
var deadline := 0
var finished := false
var session := 0
var layouts := []
var seats := []
var outcomes := []
var waves := []
var bosses := {}
var out_seen := false
var returned := false
var moved := false
const MOVE_METRES := 0.12
var move_origin := Vector3.ZERO
var move_right := Vector3.ZERO
var travel := 0.0
var press_seq := -1
var release_seq := -1
var released := false
var move_deadline := 0
var bow := false
var knockouts := false
var earliest_kill := 0.0
var last_serial := 0
## Opt-in two-client trial. Only the isolated probe owns the lane fixture.
var _moth := false
var _placed := false
var _pen := -1
var _warning := []
var _guard_seen := false
var _blocked := false
var _mana_before := 0.0
var _proof_until := 0.0
var _gallery := false
var _sample_seen := 0
var _observed := []
var _ring := []
var _cleared := false
var _largest := 0
var _floe: Variant


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	if i + 1 >= args.size():
		_finish(false, "use tools/league_probe.py --friends N --coop LEVEL")
		return
	role = args[i]
	server = role == "server"
	var port := int(args[i + 1])
	count = OS.get_environment("ORDAN_FRIENDS_PROBE").to_int()
	difficulty = OS.get_environment("ORDAN_PROBE_COOP").to_int()
	arena = OS.get_environment("ORDAN_PROBE_ARENA")
	_moth = OS.get_environment("ORDAN_MOTH_PROOF") == "1"
	_gallery = OS.get_environment("ORDAN_PROBE_GALLERY") == "1"
	var observer := _gallery and role in ["viewer", "viewer2"]
	scratch = OS.get_environment("ORDAN_LEAGUE_PROBE_DIR").replace("\\", "/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if (not observer and role not in ["server", "alice", "bob", "cara", "dan"]) or not scratch.is_absolute_path() or not scratch.get_file().begins_with("run-") \
			or (_gallery and (arena != "courtyard" or not Save._scratch)) \
			or not user.to_lower().begins_with(scratch.path_join(role).to_lower() + "/") \
			or DisplayServer.get_name() != "headless" or Save.path != "user://test_save_%d.json" % OS.get_process_id() \
			or count not in [2, 3, 4] or difficulty not in [1, 2, 3] or arena not in DuelMatch.Arenas.CASUAL:
		_finish(false, "expected isolated co-op test profiles")
		return
	if _moth and (count != 2 or difficulty != 2 or arena != "courtyard"):
		_finish(false, "ORDAN_MOTH_PROOF needs --friends 2 --coop 2 --arena courtyard")
		return
	if args.has("--floe-proof"):
		if count != 4 or difficulty != 2 or arena != "lake" or _gallery or _moth or not Save._scratch or not args.has("--friend"):
			_finish(false, "the lake proof needs four isolated peers and normal difficulty")
			return
		_floe = load("res://tests/coop_floe_probe.gd").new()
	deadline = Time.get_ticks_msec() + 300000
	if observer:
		# Subscribe after the actual gallery, so only accepted samples
		# can count. This peer never joins a team or sends input.
		set_physics_process(false)
		actor = preload("res://scripts/duel/league/gallery_client.gd").new()
		add_child(actor)
		actor.watch("127.0.0.1", port)
		actor.net.message.connect(_accepted)
	elif server:
		actor = preload("res://scripts/duel/league/league_server.gd").new()
		add_child(actor)
		if not actor.open_server({"probe": true, "port": port, "players": count, "friends_arena": arena,
				"coop": true, "difficulty": difficulty, "gallery": _gallery}):
			_finish(false, "private server startup")
			return
		print("LEAGUE_READY")
	else:
		actor = preload("res://scripts/duel/league/league_client.gd").new()
		add_child(actor)
		actor.received.connect(_received)
		actor.open_client({"probe": true, "port": port, "address": "127.0.0.1"})


func _accepted(kind: String, packet: Variant, sender: int) -> void:
	if sender != 1 or kind != "duel_out" or not packet is Dictionary or packet.get("op") != "gallery" \
			or actor.last != packet.get("seq") or actor.last <= _sample_seen:
		return
	_sample_seen = actor.last
	var board = actor.board
	_largest = maxi(_largest, var_to_bytes(packet).size())
	if not packet.coop or packet.teams or packet.score.size() != count or _largest > 1200:
		print("GALLERY_ERROR wrong room or size")
		return
	if packet.has("winner"):
		if board.stage != null or board.wave_view != null or not board.wave.is_empty():
			print("GALLERY_ERROR retained wave at verdict")
		print("COOP_WATCH ", JSON.stringify({"session":packet.session, "waves":_observed,
			"circle":_ring, "cleared":_cleared, "bytes":_largest}))
		_observed = []
		_ring = []
		_cleared = false
		_largest = 0
		return
	if board.sheet.get("seq") != _sample_seen or board.sheet.arena != arena or board.sheet.figures.size() != count:
		print("GALLERY_ERROR wrong board")
		return
	if board.wave.is_empty():
		return
	if board.stage == null:
		board.toggle_stage()
	var view = board.wave_view
	var wave: Dictionary = board.wave
	if view == null or view.visible_rows.size() != wave.enemies.size() or board.stage.actors.size() != count:
		print("GALLERY_ERROR missing miniature")
		return
	if _observed.is_empty() or _observed.back() != wave.wave:
		_observed.append(wave.wave)
	for i in wave.enemies.size():
		var enemy: Dictionary = wave.enemies[i]
		var model: Dictionary = view.visible_rows[i]
		if model.kind != enemy.kind or model.ring.visible != (enemy.radius > 0):
			print("GALLERY_ERROR mismatched creature")
			return
		if not _moth or wave.wave != 10 or enemy.kind != 5:
			continue
		if not model.ring.visible:
			if not _ring.is_empty():
				_cleared = true
			continue
		var centre: Vector3 = model.ring.position
		var mesh := model.ring.mesh as TorusMesh
		var circle := [roundi(centre.x * 100), roundi(centre.z * 100), roundi((mesh.inner_radius + mesh.outer_radius) * 50)]
		if (not _ring.is_empty() and _ring != circle) or _cleared:
			print("GALLERY_ERROR changed or repeated Mother circle")
		_ring = circle


func _physics_process(_dt: float) -> void:
	if finished or actor == null:
		return
	if Time.get_ticks_msec() >= deadline or actor.state in ["error", "draft", "lobby"]:
		_finish(false, "timeout or wrong state " + str(actor.state))
		return
	if server and actor.state == "idle" and session == 2:
		if DirAccess.get_files_at(scratch).size() >= count:
			if _moth and not _matching_receipts():
				return
			_finish(actor.store.server_id.is_empty() and actor.ids.is_empty() and moved and released, "private referee")
		return
	if not server and actor.state == "result":
		_result()
		return
	if actor.state != "play" or (not server and actor.waiting):
		return
	var m: DuelMatch = actor.m
	if not is_instance_valid(m) or m._building:
		return
	if server:
		_observe(m)
		if not finished and m.phase == "fight":
			_drive(m)
	elif m.phase == "bow" and not bow:
		bow = true
		actor.commands.press(R)
		actor.commands.unpress(R)


## A short-lived boss or terminal pose can arrive between physics ticks.
func _received(frame: Dictionary) -> void:
	if not finished:
		_observe(actor.m, frame)


func _observe(m: DuelMatch, frame := {}) -> void:
	var rules: Variant = m.coop_rules
	if rules == null or not actor.coop or not m.opts.coop or actor.difficulty != difficulty or m.opts.difficulty != difficulty \
			or actor.players != count or m.court.wizards.size() != count or m.score.size() != count or m.opts.arena != arena \
			or actor.ranked or actor.teams or actor.open_arena or actor.party or m.opts.party or m.opts.has("bans") \
			or m.bot != null or m.round_i != 1 or m.phase == "final_test" or m.court.has_node("PartyRules"):
		_finish(false, "wrong match mode")
		return
	if session != actor._session:
		session = actor._session
		if session != layouts.size() + 1 or session not in [1, 2] or m.life[0] != 0 or rules.cleared != 0 or m.is_out(0):
			_finish(false, "unclean session")
			return
		layouts.append(DuelMatch.Arenas.layout(m.court))
		seats.append(-1 if server else actor.local_seat)
		bow = false
		knockouts = false
		print("COOP ", role, " session ", session, " seat ", seats.back(), " layout ", layouts.back())
		if _floe != null and session == 1:
			_floe.bind(m, actor.net, server)
	if _floe != null and session == 1:
		_floe.observe(m)
		if not _floe.error.is_empty():
			_finish(false, _floe.error)
			return
	for value in m.score:
		if value != rules.cleared:
			_finish(false, "divergent wave counters")
			return
	if rules.stage in ["won", "lost"] and outcomes.size() < session:
		if rules.stage != ("won" if session == 1 else "lost"):
			_finish(false, "unexpected shared verdict")
			return
		outcomes.append(rules.cleared)
	if session != 1:
		return
	if m.is_out(0) and not m.is_out(1) and m.life[0] == 0:
		out_seen = true
	if out_seen and not m.is_out(0) and m.life[0] == 1 and rules.cleared >= 1:
		_watch_return(m)
		if finished:
			return
	if rules.stage != "battle":
		return
	for enemy: Creature in rules.beasts.active:
		if not enemy.pos().is_finite() or (not server and not enemy.torso.freeze):
			_finish(false, "invalid creature replica")
			return
		if not waves.has(rules.wave):
			waves.append(rules.wave)
			print("COOP ", role, " wave ", rules.wave, " ", enemy.cid)
		if enemy.boss:
			if _moth and enemy.cid == "moth_mother":
				_watch_moth(m, enemy, frame)
				if finished:
					return
			if enemy.cid == "devouring_cloud" and (rules.wave != 10 or arena != "lake" or not enemy.memory.get("charge") is int or enemy.memory.charge not in [0, 1, 2, 3]):
				_finish(false, "invalid storm replica")
				return
			if enemy.cid == "open_tome":
				var mem := enemy.memory
				if rules.wave != 10 or arena != "library" or not mem.get("page") is int or mem.page not in [0,1,2] \
						or not mem.get("quill") is Vector3 or not mem.quill.is_normalized() \
						or not mem.get("singe_until") is float or not mem.get("rebinding") is bool:
					_finish(false, "invalid Library boss state")
					return
				_check_page(m, enemy)
				if finished:
					return
			bosses[rules.wave] = enemy.cid


func _watch_moth(m: DuelMatch, a: Creature, frame: Dictionary) -> void:
	if _blocked:
		return
	if m.coop_rules.wave != 10 or m.coop_rules.beasts.active.size() != 1:
		_finish(false, "unexpected Mother wave")
		return
	var s := a.memory
	if server and not _placed:
		# The ordinary gate can be on either side of a wall. Stage the
		# three bodies once in the court's unobstructed lane. Never set
		# attack time, target, warning, motion, defense or damage.
		_placed = true
		m.wizard(0).f.teleport(Vector3(6, 0, 1), true)
		m.wizard(1).f.teleport(Vector3(6, 0, 5.2), true)
		a.set_pose(Transform3D(Basis.IDENTITY, Vector3(6, a.cfg.lift, -3)))
		_proof_until = m.clock + 8.0
		print("COOP Mother lane fixture, seat A closer, B drawing")
	if server and m.clock > _proof_until:
		_finish(false, "no natural Mother attack and Ward response")
		return
	var writer: bool = not server and actor.local_seat == 1
	if s.impact_time >= 0.0:
		var strikes: int = DuelWard.of(m.wizard(1)).strikes.size() if server else frame.fighters[1].ward_strikes
		if _warning.is_empty() or not _guard_seen or strikes != 1 or s.impact_at != s.aim \
				or absf(float(s.impact_time) - float(_warning[6]) / 1000.0) > 0.01:
			_finish(false, "missing protected Mother impact")
			return
		if server:
			var strike: Dictionary = DuelWard.of(m.wizard(1)).strikes.back()
			if strike.school != "air" or strike.cost <= 0.0 or m.casters[1].pool.mana < _mana_before - 0.001:
				_finish(false, "incorrect Ward cost or vortex drain through Ward")
				return
			# Leave the impact on the ordinary lossy stream for several frames.
			earliest_kill = m.clock + 0.65
		if writer:
			actor.commands.unpress(1 - _pen)
		_warning.append(roundi(s.impact_time * 1000))
		_warning.append(strikes)
		_blocked = true
		print("MOTH_PROOF ", role, " ", JSON.stringify(_warning))
		return
	if s.warn_until <= m.clock:
		if not _warning.is_empty():
			_finish(false, "warning vanished before impact")
			return
		if writer:
			if _pen < 0:
				if _gallery:
					# Face the fixture before drawing so one ordinary camera
					# can see the Mother and the ground warning together.
					actor.commands.aim(3.05, 0.0)
				_pen = actor.commands.wand
				actor.commands.press(_pen)
			# Send actual input with each accepted pose. Only the server
			# timestamps it and decides whether one glyph lasted long enough.
			actor.commands.look(Vector2(4.0, 5.0 * sin(m.clock * 12.0)))
		return
	var mark := [a.serial, s.target_slot, roundi(s.aim.x * 100), roundi(s.aim.y * 100),
		roundi(s.aim.z * 100), roundi(s.started * 1000), roundi(s.warn_until * 1000)]
	if not _warning.is_empty():
		if _warning != mark:
			_finish(false, "locked Mother warning moved")
			return
		var guarding: bool = DuelWard.of(m.wizard(1)).up if server else frame.fighters[1].up
		if guarding:
			if not _guard_seen and server:
				_mana_before = m.casters[1].pool.mana
			_guard_seen = true
		return
	if s.target_slot != 1 or s.warn_until - m.clock < 0.4 \
			or absf((s.warn_until - s.started) - (a.cfg.windup + MothBeasts.FLIGHT_S)) > 0.001:
		_finish(false, "wrong target or insufficient warning")
		return
	_warning = mark
	if server:
		var beasts = m.coop_rules.beasts
		if beasts.nearest(a.pos()) != 0 or not beasts._visible(a.pos(), m.wizard(0).f.torso.global_position) \
				or not MothBeasts._long_line(m.inputs[1]) or s.started < s.born + Tuning.f("open.creature_grace_s") - 0.001 \
				or s.aim.distance_to(m.wizard(1).f.torso.global_position) > 0.12:
			_finish(false, "failed to distinguish a long pen from nearest targeting")
		return
	var view: Variant = preload("res://scripts/duel/beast_view.gd").attach(m)
	var marks := preload("res://scripts/duel/beast_marks.gd").new()
	m.court.add_child(marks)
	view._marks = marks
	view._process(0.0)
	if not marks.visible or marks.count == 0 or view.targeting != writer \
			or (writer and (_pen < 0 or view.cid != a.cid or view.due <= 0.0)):
		_finish(false, "missing shared circle or wrong personal warning")
		return
	if writer:
		actor.commands.cancel()
		actor.commands.unpress(_pen)
		actor.commands.aim(3.05, 0.0)
		actor.commands.press(1 - _pen)


# Compare after both verdicts using the existing scratch completion files.
# They never coordinate a cast, shorten the tell or supply a client target.
func _matching_receipts() -> bool:
	for peer in ["alice", "bob"]:
		var path := scratch.path_join(peer + ".done")
		if not FileAccess.file_exists(path):
			return false
		var record := FileAccess.get_file_as_string(path)
		if record.is_empty():
			return false
		if record != JSON.stringify(_warning):
			_finish(false, "Mother warning or impact disagrees")
			return false
	return true


## Guest movement uses the actual key path and the ordinary 30 Hz sender.
## Waiting on a replicated position, rather than a short timer on the guest's
## snapshot clock, keeps both input edges observable under frame batching.
func _return_key(m: DuelMatch, down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = down
	if not actor.commands.input(key, m.inputs[0]):
		_finish(false, "return key was not accepted")
		return
	if down:
		press_seq = int(actor.commands._seq) + 1
	else:
		release_seq = int(actor.commands._seq) + 1
		released = true
	print("COOP ", role, " return key ", down, " life ", m.life[0], " next input ", int(actor.commands._seq) + 1)


func _watch_return(m: DuelMatch) -> void:
	if not returned:
		returned = true
		move_origin = m.wizard(0).f.torso.global_position
		move_right = m.inputs[0].cam.flat_right()
		move_deadline = Time.get_ticks_msec() + 20000
	if released or (not server and actor.local_seat != 0):
		return
	if Time.get_ticks_msec() >= move_deadline:
		_finish(false, "no returned movement or release (press %d, distance %.3f)" % [press_seq, travel])
		return
	var pos := m.wizard(0).f.torso.global_position
	if server:
		# A stale packet must neither move the replacement body nor
		# consume the new sequence. Keep checking until a real press.
		var seq := int(actor._commands[0]._last)
		var axis: Vector2 = m.inputs[0].move_axis
		if press_seq < 0:
			var stale := {"seq": seq + 1000, "round": 1, "move": Vector2.LEFT, "ops": PackedVector3Array()}
			actor._message("duel_in", {"op": "input", "session": session, "body": stale, "life": 0}, actor.seats[0])
			if actor._commands[0]._last != seq or m.inputs[0].move_axis != axis:
				_finish(false, "accepted prior-life input")
				return
			if seq <= 0 or axis.x <= 0.5:
				return
			press_seq = seq
			move_origin = pos
			print("COOP host return press ", seq, " life ", m.life[0])
		travel = maxf(travel, move_right.dot(pos - move_origin))
		moved = moved or (axis.x > 0.5 and travel >= MOVE_METRES)
		if moved and seq > press_seq and axis.is_zero_approx():
			release_seq = seq
			released = true
			print("COOP host return release ", seq, " displacement ", travel)
		return
	# Called after DuelPair installed the replacement command stream and
	# applied the pose, even when several snapshots arrive on one frame.
	if press_seq < 0:
		_return_key(m, true)
		return
	travel = maxf(travel, move_right.dot(pos - move_origin))
	if travel >= MOVE_METRES * 1.5 and actor.commands._seq >= press_seq + 1:
		moved = true
		_return_key(m, false)


## Headless guests normally skip presentation. Give each a real BeastView
## and its normal mark mesh once, driven entirely by the received boss.
func _check_page(m: DuelMatch, a: Creature) -> void:
	var mem := a.memory
	if printed_page or mem.page != 0 or mem.warn_until <= m.clock or mem.target_slot != 1:
		return
	page_frame = [roundi(mem.aim.x * 100), roundi(mem.aim.z * 100),
		roundi(mem.quill.x * 1000), roundi(mem.quill.z * 1000), mem.phase]
	if not server:
		var hud: Variant = preload("res://scripts/duel/coop_view.gd").attach(m)
		var view: Variant = preload("res://scripts/duel/beast_view.gd").attach(m)
		var marks := preload("res://scripts/duel/beast_marks.gd").new()
		m.court.add_child(marks)
		view._marks = marks
		hud._process(0.0)
		view._process(0.0)
		# Four dark corners surround the luminous page. A bare arrival
		# portal and a wizard HUD without the boss cannot pass this check.
		page_cells = marks.count
		var tip: String = view._tips.get(a.cid, "")
		if not marks.visible or page_cells < 100 or marks.matter_count < 4 or marks.light_count < 96 \
				or not hud.visible or hud._wave != 10 or hud._boss_hp <= 0.0 or hud._tome_name.is_empty() \
				or hud._tome_hint.is_empty() or tip.is_empty() \
				or (actor.local_seat == 1 and (not view.targeting or view.cid != a.cid or view.due <= 0.0)):
			_finish(false, "Library page presentation missing")
			return
	printed_page = true
	print("COOP ", role, " committed page ", page_frame, " cells ", page_cells)


func _drive(m: DuelMatch) -> void:
	var rules: Variant = m.coop_rules
	if _gallery and session == 2 and m.clock < 0.65:
		# Keep the existing second entry on screen for several gallery
		# ticks before accelerating the gate and scripting the wipe.
		return
	# Keep the first intermission quiet until the host has accepted
	# both command edges and seen real motion on the replacement body.
	if session == 1 and returned and not released and rules.stage == "rest":
		rules.due = maxf(float(rules.due), m.clock + 0.25)
		return
	if _floe != null and session == 1 and rules.stage == "rest" and rules.cleared == 9:
		if _floe.flood(m):
			return
	# Leave the actual final gate timers and placement retries intact.
	if _floe == null or session != 1 or rules.wave != 10:
		Kit.accelerate(m)
	if session == 2:
		if not knockouts and rules.stage == "battle" and not rules.beasts.active.is_empty():
			knockouts = true
			for s in count:
				m.court.rules._out(m.wizard(s), "ko")
		return
	if not knockouts:
		knockouts = true
		m.court.rules._out(m.wizard(0), "ko")
		earliest_kill = m.clock + 0.5
	if rules.stage != "battle" or rules.beasts.active.is_empty():
		return
	# Leave several normal snapshots on the wire for every spawn.
	for enemy: Creature in rules.beasts.active:
		if _moth and enemy.cid == "moth_mother" and not _blocked:
			return
		if enemy.serial > last_serial:
			last_serial = enemy.serial
			if enemy.cid == "open_tome":
				# Exercise the real first locked page through ENet before
				# the probe's ordinary scripted wave clear.
				var flight: float = rules.beasts._lock_attack(enemy, m.wizard(1).f.torso.global_position)
				enemy.memory.started = m.clock
				enemy.memory.warn_until = m.clock + float(enemy.cfg.windup) + flight
				enemy.memory.target_slot = 1
				earliest_kill = maxf(earliest_kill, m.clock + 0.65)
			earliest_kill = maxf(earliest_kill, m.clock + (0.4 if enemy.boss else 0.2))
			if _floe != null and rules.wave == 10:
				earliest_kill = maxf(earliest_kill, m.clock + 0.5)
	if m.clock >= earliest_kill:
		Kit.defeat(m)


func _result() -> void:
	var verdict: Dictionary = actor.last_result
	if not verdict.coop or verdict.difficulty != difficulty or verdict.forfeit or not actor.profile.is_empty() \
			or verdict.winner != (0 if session == 1 else -1) or outcomes.size() != session \
			or verdict.score.size() != count or verdict.score.count(outcomes.back()) != count:
		_finish(false, "bad standings")
		return
	if session == 1:
		actor.join(false, true)
		return
	var marker := FileAccess.open(scratch.path_join(role + ".done"), FileAccess.WRITE)
	if marker == null:
		_finish(false, "failed to record verdict")
		return
	if _moth:
		marker.store_string(JSON.stringify(_warning))
	marker.close()
	_finish(true, "shared verdicts")


func _finish(ok: bool, reason: String) -> void:
	if finished:
		return
	finished = true
	var expected := LAKE_BOSSES if arena == "lake" else (LIBRARY_BOSSES if arena == "library" else BOSSES)
	ok = ok and waves == range(1, 11) and bosses == expected and outcomes == [10, 0] and returned and out_seen
	ok = ok and (arena != "library" or printed_page)
	ok = ok and (not _moth or (_blocked and _warning.size() == 9))
	if server or (not seats.is_empty() and seats[0] == 0):
		ok = ok and moved and released and press_seq > 0 and release_seq > press_seq and travel >= MOVE_METRES
	var result := {"passed": ok, "reason": reason, "role": role, "arena": arena,
		"layouts": layouts, "seats": seats, "difficulty": difficulty, "waves": waves, "bosses": bosses,
		"out_seen": out_seen, "returned": returned, "moved": moved, "outcomes": outcomes,
		"released": released, "press_seq": press_seq, "release_seq": release_seq, "travel": travel,
		"page_frame": page_frame, "page_cells": page_cells, "printed_page": printed_page}
	if _floe != null:
		result.floe = _floe.receipt()
		if ok and result.floe.is_empty():
			result.reason = "missing ice wire evidence"
			ok = false
			result.passed = false
	print("LEAGUE_RESULT ", JSON.stringify(result))
	if is_instance_valid(actor):
		if server:
			actor.queue_free()
		else:
			actor.close()
		await frames(6)
	get_tree().quit(0 if ok else 1)
