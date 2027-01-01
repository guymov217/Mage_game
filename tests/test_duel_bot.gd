extends Node
## Package D. Read the decisions, buttons and emitted spells of real duellists
## under a DuelMatch, including its actual clock, bow and body verdict.

const Kit := preload("res://tests/duel_c_kit.gd")
const Duel := preload("res://tests/duel_bot_kit.gd")
const BODY := ["brain", "heart", "decap", "bisect", "wounds", "bleed", "ko", "hands"]

var t


# Put just one point behind cover without depending on the court layout.
class ScreenedEyes extends BotEyes:
	var hidden := Vector3.INF

	func visible(_cam: MagisterCam, p: Vector3, _rival: Fighter = null) -> bool:
		return not hidden.is_equal_approx(p)


func test_only_what_a_player_can_see() -> void:
	var path := "res://scripts/duel/bot/"
	var files := DirAccess.get_files_at(path)
	t.check(files.has("bot_brain.gd") and files.has("bot_eyes.gd"), "bot sources found")
	for file in files:
		if not file.ends_with(".gd"):
			continue
		var src := FileAccess.get_file_as_string(path + file)
		for forbidden: String in ["RecognitionResult", "SpellSpec", ".samples", "charge.ev"]:
			t.check(not src.contains(forbidden), "%s reads %s" % [file, forbidden])
		if file == "bot_brain.gd":
			for forbidden: String in ["Node", "Wizard", "Caster", "Duel", "Fighter", "Input", "Tuning", "load(", "get_tree(", "get_node("]:
				t.check(not src.contains(forbidden), "world dependency in BotBrain: " + forbidden)

	var m := Kit.start(self)
	await Kit.fight(self, m)
	var foe: CasterInput = m.inputs[1]
	var eyes := ScreenedEyes.new(0.0)
	eyes.reaction_s = 0.0   # inspect each snapshot before the next physics tick
	eyes.enemy_input = foe
	foe.trace = WandTrace.new()
	foe.add_child(foe.trace)
	foe.trace.global_position = foe.wizard.tip() + Vector3.UP
	foe.trace.part_colors.append(Color.RED)
	foe.caster.charge = ChargedSpell.new()
	foe.caster.charge.school = "fire"
	eyes.hidden = foe.trace.global_position
	var seen: Dictionary = eyes.see(m.court, m.inputs[0], 0.0).foe
	t.check(not seen.drawing and seen.colors.is_empty() and seen.orb.get("school") == "fire", "a hidden trace reveals no colors")
	eyes.hidden = foe.wizard.tip()
	seen = eyes.see(m.court, m.inputs[0], 1.0).foe
	t.check(seen.drawing and seen.colors == [Color.RED] and seen.orb.is_empty(), "a hidden tip reveals no charge")
	foe.caster.charge = null
	foe.trace.queue_free()
	foe.trace = null
	await Kit.close(self, m)


func _solo(tier: int, sd: int) -> DuelMatch:
	var m := DuelMatch.start(self, {"foe": "bot", "seed": sd, "bot_tier": tier, "max_rounds": 1, "headless": true})
	var ci: CasterInput = m.inputs[0]
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", int(Engine.physics_ticks_per_second * Tuning.f("duel.bow_timeout_s"))), "both bow")
	t.check(m.bowed[1], "bowed without timing out")
	return m


func test_the_pen_the_recognizer_and_the_turn_limit() -> void:
	var m := await _solo(3, 82)
	var b := m.bot
	t.check(not b.input.human and not b.cam.current and b.caster.draw_then_aim, "the bot has its own controller")
	var releases: Array[Stroke] = []
	var spells: Array[CastEvent] = []
	var oracle := Recognizer.new()
	var readings := {}
	b.input.stroke_released.connect(func(s: Stroke, _p: Vector3) -> void:
		releases.append(s)
		readings[s] = oracle.recognize(s, b.caster.read_opts()).to_dict())
	b.caster.cast.connect(func(ev: CastEvent) -> void: spells.append(ev))
	var hz := Engine.physics_ticks_per_second
	var limit := deg_to_rad(float(b.brain.rank.turn_deg_s)) / float(hz)
	var max_turn := 0.0
	for i in 12 * hz:
		var prev := Vector2(b.cam.yaw, b.cam.pitch)
		await get_tree().physics_frame
		var d := Vector2(wrapf(b.cam.yaw - prev.x, -PI, PI), b.cam.pitch - prev.y)
		max_turn = maxf(max_turn, d.length())
		if spells.size() >= 3 or m.phase == "over":
			break
	t.check(max_turn > 0.0 and max_turn <= limit + 1e-5, "largest camera step %.5f, limit %.5f" % [max_turn, limit])
	t.check(spells.size() >= 2, "the real bot cast at least twice")
	t.eq(spells.size(), releases.size(), "one cast per released stroke")
	for s in releases:
		t.check(s.duration() + 1e-6 >= Tuning.f("casting.cast_time_min_s"), "stroke duration %.4f" % s.duration())
	for ev in spells:
		t.check(ev.spec != null and releases.has(ev.stroke), "each spell has its own actual stroke")
		t.eq(ev.result.to_dict(), readings.get(ev.stroke), "the reading from that exact stroke")
		releases.erase(ev.stroke)
	await Kit.close(self, m)


func test_sees_a_bolt_then_defends() -> void:
	var m := await _solo(5, 31)
	var b := m.bot
	b._next_attack = INF  # keep his hands free to answer
	var p := b.wizard.f.torso.global_position
	var dir := m.wizard(0).f.torso.global_position.direction_to(p)
	# The fountain at centre court is cover. Start on the near side of it.
	var from := p - dir * 3.0
	t.check(b.eyes.visible(b.cam, from), "the incoming Bolt is in view")
	m.court.solid.spawn({"school": "earth", "form": "bolt", "caster": m.wizard(0).f, "pos": from,
		"vel": dir * 5.0, "g": 0.0})
	var dt := 1.0 / Engine.physics_ticks_per_second
	var shown := b.clock + dt
	var delay := maxf(Tuning.f("bot.read_floor_s"), float(b.brain.rank.reaction_s))
	await Kit.steps(self, int(ceil(delay / dt)) + 3)
	var answers := b.history.filter(func(e: Dictionary) -> bool: return e.what in ["ward", "dodge"])
	t.eq(answers.size(), 1, "one answer to one incoming Bolt")
	if not answers.is_empty():
		var response: Dictionary = answers[0]
		t.check(float(response.t) + 1e-6 >= shown + delay, "no action before the visible snapshot aged")
		t.check(float(response.t) <= shown + delay + dt + 1e-6, "answered within one physics step of seeing it")
		t.check(DuelWard.held(b.wizard) or DuelDodge.passing(b.wizard.f), "Ward or dash through the controller")
	await Kit.close(self, m)


## Each match in a space of its own: then the seed is all there is, to the last bit. Measured with a recorder of every body, piece in the air and
## pair cast on every step: in one shared space the men part on step 1 (before any spell, on fe3025bc as well, where the decisions then part at
## 5.2 s of a 12 s round), in spaces of their own nothing parts in 3709 steps, 30 s with pairs. So a difference here is state that one match
## leaves to the next, or chance that is not the seed's.
func test_history_is_seeded() -> void:
	# Apprentices can both attempt pairs and fumble. Check that exact
	# history, then replay a pair release with more practiced hands.
	await _same_history(2, 2, 105, false)
	await _same_history(5, 4, 1, true)


func _same_history(left: int, right: int, sd: int, require_launch: bool) -> void:
	var runs := []
	for i in 2:
		await get_tree().process_frame     # (begun between two steps, both of them: begun inside one, the first step is another)
		var home := Duel.own_space(self)
		runs.append(await Duel.play(home, left, right, sd, 12.0))
		home.queue_free()
	var a: Dictionary = runs[0]
	var b: Dictionary = runs[1]
	t.check(a.ended and b.ended and a.history[0].size() > 4 and a.history[1].size() > 4, "both rounds ran with decisions")
	var attempted := false
	for side: Array in a.history:
		attempted = attempted or side.any(func(e): return e.what == "pair")
	t.check(attempted, "both replays exercise planning a unique pair, seed %d" % sd)
	if require_launch:
		var launched := false
		for side: Dictionary in a.pairs:
			launched = launched or side.keys().any(func(k): return "+" in k and " " not in k and int(side[k]) > 0)
		t.check(launched, "paid unique pair actually launched, seed %d" % sd)
	for k: String in ["history", "hits", "mana", "wards", "pairs", "voxels_lost"]:
		t.eq(a.get(k), b.get(k), "same seed, same %s" % k)


func test_scholars_trade_hits() -> void:
	var r := await Duel.play(self, 3, 3, 17, 30.0)
	t.check(r.ended and r.cause in BODY + ["time", "draw", "ring_out"], "legal verdict")
	t.check(r.hits[0] + r.hits[1] >= 3, "real body hits: %s" % [r.hits])


func test_archmage_beats_initiate_by_the_body() -> void:
	# (Each round in a space of its own, so it is the same every run. Every new batch of pairs reshuffles the seeds, so the sample is twelve:
	# five of them held 5, 5 and 2 body wins while the twelve held 9, 10 and 9. Measured 25 December, twelve seeds, rank 5 against rank 1:
	# no pairs drawn 11 wins, 9 by the body; batch A 12 and 10; batches A and B 11 and 9. The rest are won on time.)
	var victories := 0
	for sd in range(1, 13):
		await get_tree().process_frame
		var home := Duel.own_space(self)
		var r := await Duel.play(home, 5, 1, sd, 45.0)
		home.queue_free()
		t.check(r.ended, "round ended, seed %d" % sd)
		if r.ended and r.winner_slot == 0 and r.cause in BODY:
			victories += 1
	t.check(victories >= 7, "body victories in twelve rounds: %d" % victories)
