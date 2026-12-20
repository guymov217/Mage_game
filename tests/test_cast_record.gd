extends Node
## A live cast crosses recognition, charging, aim and DuelSpells before
## the recorder decides whether the book should show a name or a question.
const Kit := preload("res://tests/duel_c_kit.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Recorder := preload("res://scripts/ordan/book/cast_record.gd")
var t


func _court(logbook: Array) -> DuelMatch:
	var m := Kit.start(self, {"mode": "net", "probe": true, "clear_lane": true, "round_s": 36.0, "final_test_at_s": 30.0})
	var recorder := Recorder.attach(m.court, m.casters)
	recorder.entry.connect(func(row: Dictionary) -> void: logbook.append(row.duplicate(true)))
	await Kit.fight(self, m)
	await Kit.steps(self, 60)
	return m


func _draw(m: DuelMatch, slot: int, symbols: Array, dots := 0) -> bool:
	var ci: CasterInput = m.inputs[slot]
	ci.frame_clock = true
	ci.cam.frame_clock = true
	var hand := BotHand.new(hash([hash([2, 0]), "pen"]))
	var recipe := {"symbols": symbols, "ending": "bolt", "size": 0.23, "dots": dots,
		"noise": 0.25, "speed": 1.2, "comma_s": 0.55, "feint": false, "echo": false}
	if not t.check(hand.start(ci, recipe, get_viewport().get_visible_rect().size, 0.0), "hand starts"):
		return false
	for i in 600:
		await get_tree().physics_frame
		if hand.advance(ci) != "":
			break
	return t.check(ci.charged(), "the host recognized a charged bolt")


func _shoot(m: DuelMatch, slot: int, hit: bool) -> void:
	var ci: CasterInput = m.inputs[slot]
	for i in 40:
		var aim := m.wizard(1 - slot).f.torso.global_position
		BotAim.turn(ci, aim if hit else aim + Vector3.UP * 7.0, Vector2.ZERO, 540.0, 1.0 / 120.0)
		await get_tree().physics_frame
	# A missed bolt can outlive the next shot. Wait for its own verdict.
	var results := []
	var recorder := m.court.get_node("CastRecord") as Recorder
	recorder.resolved.connect(func(data: Dictionary) -> void: results.append(data), CONNECT_ONE_SHOT)
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	for i in 900:
		await get_tree().physics_frame
		if not results.is_empty():
			break
	t.check(results.size() == 1 and results[0].slot == slot, "release resolved before next draw")


func test_miss_then_hit_then_opponent_sighting_survive_reload() -> void:
	var changes := []
	var m := await _court(changes)
	if not await _draw(m, 0, ["M", "wave"]):
		await Kit.close(self, m)
		return
	t.check(Book.entries().is_empty() and changes.is_empty(), "a charged orb has not been fired yet")
	await _shoot(m, 0, false)
	var combo := Book.key_for("fire", "water", "bolt")
	if t.check(changes.size() == 1, "one personal miss notification"):
		var miss: Dictionary = changes[0]
		t.check(miss.key == combo and miss.outcome == "tried" and miss.state == "tried", "identified but missed")
		t.eq(Book.title(miss), "?", "the name stays hidden until a contact")
		t.check(miss.attempts == 1 and miss.hits == 0 and miss.trace.size() >= 2, "actual missed stroke retained")
	if not await _draw(m, 0, ["M", "wave"]):
		await Kit.close(self, m)
		return
	await _shoot(m, 0, true)
	if t.check(changes.size() == 2 and Book.entries().size() == 1, "the second cast updates the same page"):
		var hit: Dictionary = changes[1]
		t.check(hit.key == combo and hit.outcome == "known" and hit.state == "known", "a true hit opens the name")
		t.check(hit.attempts == 2 and hit.hits == 1, "miss and hit counted exactly once")
		t.check(Book.title(hit) != "?" and not Book.effect(hit).is_empty(), "name and result on discovery")
		t.check(Book.rename_spell(combo, "Cloudburst"), "name a real discovery")
	if not await _draw(m, 1, ["wave", "M"]):
		await Kit.close(self, m)
		return
	await _shoot(m, 1, true)
	t.eq(changes.size(), 2, "the opponent does not overwrite the local lab slate")
	await Kit.close(self, m)
	Save.reset()
	Save.load_save()
	var rows := Book.entries()
	if t.check(rows.size() == 2, "the reverse order appears on its own page after loading"):
		var seen: Dictionary = rows[0]
		t.check(seen.key == Book.key_for("water", "fire", "bolt") and seen.state == "seen", "opponent order preserved")
		t.check(seen.trace.size() >= 2 and seen.attempts == 0 and seen.hits == 0 and Book.title(seen) == "?", "sighting grants a drawing only")
		t.check(rows[1].key == combo and Book.title(rows[1]) == "Cloudburst" and rows[1].hits == 1, "local result unchanged")


func test_one_drawn_fan_is_one_attempt_but_dropping_a_charge_is_none() -> void:
	var changes := []
	var m := await _court(changes)
	var released := []
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	spells.released.connect(func(_ev: CastEvent, copies: Array) -> void: released.append(copies.size()))
	if not await _draw(m, 0, ["M"]):
		await Kit.close(self, m)
		return
	m.casters[0].drop_charge("dropped")
	await Kit.steps(self, 80)
	t.check(Book.entries().is_empty() and changes.is_empty(), "discarded orb records no release")
	if not await _draw(m, 0, ["M"], 2):
		await Kit.close(self, m)
		return
	await _shoot(m, 0, true)
	t.check(released.size() == 1 and released[0] > 1, "real fan of multiple projectiles")
	if t.check(Book.entries().size() == 1 and changes.size() == 1, "one fan not one entry per projectile"):
		t.check(changes[0].attempts == 1 and changes[0].hits <= 1, "one paid attempt at most one hit")
	await Kit.close(self, m)


func test_guest_receives_only_valid_personal_results_and_keeps_the_question_mark() -> void:
	var wire := {"slot": 1, "subject": "fire", "payload": "water", "form": "bolt", "inverse": false,
		"trace": PackedVector2Array([Vector2.ZERO, Vector2(0.5, 0.25), Vector2.ONE]), "outcome": "tried", "surface": ""}
	for invalid: Dictionary in [{"slot": 9}, {"subject": "unknown"}, {"form": "made_up"}, {"payload": 3},
			{"outcome": "unlocked"}, {"surface": 3}, {"surface": "body"}, {"outcome": "known"},
			{"trace": "not a path"}, {"trace": PackedVector2Array([Vector2(NAN, 0)])}]:
		var bad := wire.duplicate()
		bad.merge(invalid, true)
		Recorder.receive(bad)
	t.check(Book.entries().is_empty(), "invalid receipts cannot write a page")
	var tried := Recorder.receive(bytes_to_var(var_to_bytes(wire)))
	t.check(tried.get("state") == "tried" and Book.title(tried) == "?", "ordinary network miss")
	wire.outcome = "known"
	wire.surface = "body"
	var hit := Recorder.receive(bytes_to_var(var_to_bytes(wire)))
	t.check(hit.get("state") == "known" and hit.get("attempts") == 2 and hit.get("hits") == 1, "host-confirmed guest discovery")
	t.check(Book.entries().size() == 1 and Book.title(hit) != "?", "one translated guest page")
