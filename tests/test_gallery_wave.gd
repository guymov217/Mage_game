extends Node
## Local public-feed, wire budget and spectator presentation. The real
## two-session loopback path is tools/league_probe.py --coop 2 --gallery.
const Feed := preload("res://scripts/duel/league/gallery_feed.gd")
const Frame := Feed.Frame
const Wave := Feed.Wave
const Board := preload("res://scripts/duel/league/gallery_board.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
var t


class Mail extends RefCounted:
	var packet := {}
	var count := 0
	func send_to(_peer: int, _kind: String, data: Dictionary, _reliable := true) -> void:
		count += 1
		packet = bytes_to_var(var_to_bytes(data))


func _packet(seats: int, rows: int) -> Dictionary:
	var p := {"op":"gallery","seq":10,"session":1,"arena":"courtyard","round":1,"clock":32,
		"score":[],"figures":[],"area":Wave.AREA,"teams":false,"coop":true}
	for i in seats:
		p.score.append(9)
		p.figures.append([Vector2(i,0),false,false,"telekinesis"])
	var scene := PackedByteArray()
	var off := Frame.HEADER + seats * Frame.POSE
	scene.resize(off + Frame.MAX_COVER * Frame.PROP + Frame.MAX_SHOTS * Frame.SHOT)
	scene.fill(0)
	scene[0] = Frame.MAX_COVER
	scene[1] = Frame.MAX_SHOTS
	for i in Frame.MAX_COVER:
		scene[off + 6] = 20
		scene[off + 7] = 10
		off += Frame.PROP
	p.scene = scene
	var wave := PackedByteArray()
	wave.resize(Wave.HEADER + rows * Wave.ROW)
	wave.fill(0)
	wave[0] = 10
	for i in rows:
		var at := Wave.HEADER + i * Wave.ROW
		wave[at] = 5 if i == 0 else i-1
		wave[at+1] = 31
		wave.encode_s16(at+2, i*110)
		wave.encode_s16(at+4, -200)
	if rows > 0:
		wave.encode_u16(Wave.HEADER+6, 340)
		wave.encode_s16(Wave.HEADER+8, 601)
		wave.encode_s16(Wave.HEADER+10, -350)
	p.wave = wave
	return p


func test_wave_packet_budget_validation_and_older_hosts() -> void:
	for n in [2,3,4]:
		var p := _packet(n, 4)
		var bytes := var_to_bytes(p)
		t.check(Feed.valid(bytes_to_var(bytes), 9) and bytes.size() <= 1200, "%d seats, max props, spells and four creatures in %d bytes" % [n, bytes.size()])
		t.eq(p.wave.size(), 50, "bounded optional overlay")
	var full := _packet(4, 4)
	for patch: Dictionary in [{"wave":null},{"wave":[]},{"wave":PackedByteArray()},{"wave":full.wave.slice(0,-1)},
			{"wave":_packet(4,5).wave},{"coop":false},{"arena":"lake"},{"arena":"library"},{"teams":true},
			{"winner":0},{"score":[9,9,9,8]},{"round":2},{"area":Rect2(-11,-10,22,20)}]:
		var bad := full.duplicate(true)
		bad.merge(patch, true)
		t.check(not Feed.valid(bad, 9), "reject malformed or misdirected wave")
	for pair in [[0,0],[0,11],[1,3],[1,1],[2,6],[2,4],[3,121],[5,18],[8,1],[11,24],[14,5],[22,19]]:
		var bad := full.duplicate(true)
		bad.wave[pair[0]] = pair[1]
		t.check(not Feed.valid(bad, 9), "reject bad kind, location, radius or concealed centre %s" % str(pair))
	full.erase("scene")
	t.check(not Feed.valid(full, 9), "no detached overlay")
	full.erase("wave")
	t.check(Feed.valid(full, 9), "map-only host remains valid")
	var rest := _packet(2,0)
	rest.wave = PackedByteArray([9,1])
	t.check(Feed.valid(rest, 0), "rest shows the number of waves already won")
	rest.score = [0,0]
	rest.wave = PackedByteArray([1,2])
	t.check(Feed.valid(rest, 0), "before the first gate, no unspawned coordinates")


func test_wave_model_has_no_physics_and_forgets_old_warnings() -> void:
	var board := Board.new()
	add_child(board)
	var p := _packet(4, 4)
	board.accept(p)
	t.eq(board.wave.enemies.size(), 4, "map uses only current public rows")
	board.toggle_stage()
	board.choose(1)
	var view := board.wave_view
	t.check(board.stage.selected == 0 and view.visible_rows.size() == 4, "follow keeps all visible models")
	t.check(view.find_children("*","CollisionObject3D",true,false).is_empty(), "no physics actors")
	var model: Dictionary = view.visible_rows[0]
	var mesh := model.ring.mesh as TorusMesh
	t.check(model.ring.visible and model.ring.position.is_equal_approx(Vector3(6.01,0.12,-3.5)) \
		and is_equal_approx((mesh.inner_radius + mesh.outer_radius) * 0.5, 3.4), "actual locked centre and radius")
	var after := _packet(4,1)
	after.wave.fill(0)
	after.wave[0] = 10
	after.wave[2] = 5
	board.accept(after)
	t.check(view.visible_rows.size() == 1 and view.visible_rows[0].model == model.model and not model.ring.visible, "clear the circle while retaining the visible boss")
	board.accept(p)
	board.last = Time.get_ticks_msec() - 501
	board._process(0.05)
	t.check(board.wave.is_empty() and view.visible_rows.is_empty(), "stalled stream forgets threats")
	board.toggle_stage()
	board.toggle_stage()
	t.check(board.stage != null and board.wave_view == null, "C never revives stale markers")
	board.accept(p)
	var old := p.duplicate(true)
	old.erase("wave")
	board.accept(old)
	t.check(board.wave.is_empty() and board.wave_view.visible_rows.is_empty(), "older host clears both views")
	board.accept(p)
	board.verdict({"winner":0,"score":[10,10,10,10],"session":1,"coop":true,"teams":false})
	t.check(board.wave.is_empty() and board.stage == null and board.wave_view == null and board.status == "Victory", "verdict clears local stage")
	board.free()


func test_only_visible_live_threats_no_private_aim_or_replication_side_effects() -> void:
	var m := Kit.start(self, {"mode":"net","coop":true,"arena":"courtyard","difficulty":2,
		"players":2,"dedicated":true,"seed":16,"probe":true,"clear_lane":true})
	var feed := Feed.new()
	var box := Mail.new()
	feed.audience[44] = true
	feed.update(box, m, "courtyard", 100, 1)
	t.check(not box.packet.has("wave"), "bow has no wave")
	m._fight()
	await Kit.steps(self, 42)
	var rules: Variant = m.coop_rules
	t.eq(Wave.capture(m, Wave.AREA), PackedByteArray([1,2]), "entry shows no roster")
	rules.stage = "battle"
	rules.wave = 10
	rules.cleared = 9
	m.score.fill(9)
	var index: int = rules._plan.find("moth_mother")
	rules._sent = index + 1
	var a: Creature = rules.beasts._spawn(index+1,"moth_mother",Vector3(6,3.2,0),0.0,false)
	for cam: MagisterCam in m.cams:
		cam.yaw = PI
		cam.pitch = 0.0
		cam.place(0.0)
	var before: Dictionary = rules.beasts._pages.duplicate(true)
	var quiet := Wave.capture(m, Wave.AREA)
	if not t.eq(quiet.size(), Wave.HEADER + Wave.ROW, "live A has a clear sightline in the east lane"):
		await Kit.close(self, m)
		return
	a.memory.aim = Vector3(6.01,1.24,4.47)
	a.memory.target_slot = 0
	a.memory.channels = {0: {"start":m.clock}}
	t.eq(Wave.capture(m, Wave.AREA), quiet, "private aim, target and beam history cannot alter the payload")
	a.memory.channels.clear()
	a.memory.started = m.clock
	a.memory.warn_until = m.clock + 1.0
	feed.update(box, m, "courtyard", 200, 1)
	feed.update(box, m, "courtyard", 201, 1)
	t.eq(box.count, 2, "one sample per gallery period")
	var p := box.packet
	t.check(Feed.valid(p, 1) and p.has("wave"), "real host round-trips the public optional field")
	if p.has("wave"):
		var row: Dictionary = Wave.read(p.wave).enemies[0]
		t.check(row.at.is_equal_approx(Vector2(6.01,4.47)) and is_equal_approx(row.radius,3.4), "only an active, visible ring appears")
		a.memory.target_slot = 1
		a.memory.aim.y = 2.1
		a.memory.warn_until += 0.5
		t.eq(Wave.capture(m, Wave.AREA), p.wave, "no personal targeting, elevation or countdown on the wire")
	m.court.matter.clouds.append({"centre":Vector3(6.01,0.075,4.47),"radius":0.8,"density":1.0})
	t.eq(Wave.capture(m, Wave.AREA), quiet, "obscured centre cannot be published even if the boss remains visible")
	m.court.matter.clouds.pop_back()
	m.court.matter.clouds.append({"centre":a.pos(),"radius":1.0,"density":1.0})
	t.eq(Wave.capture(m, Wave.AREA), PackedByteArray([10,0]), "smoke hides the boss and its circle")
	m.court.matter.clouds.pop_back()
	a.memory.warn_until = m.clock
	t.eq(Wave.capture(m, Wave.AREA), quiet, "expiry immediately zeros every marker byte")
	m.cams[0].yaw = 0.0
	m.cams[0].place(0.0)
	t.eq(Wave.capture(m, Wave.AREA), PackedByteArray([10,0]), "neither live camera faces the creature")
	t.eq(rules.beasts._pages, before, "no consumption of scar pages")
	t.eq(m.score, [9,9], "no score change")
	await Kit.close(self, m)
