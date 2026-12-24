extends Node
## A SHAKY HAND'S RAYS AND BOLTS, filmed in a real duel view (main.gd -- --probe glyph_reading_film;
## docs/tech/glyph_reading.md 6.4). Not in the gate. The player's own pen draws HumanHand's sloppy strokes (level 1.0:
## the size of the probe's "ordinary" errors) through CasterInput, so the hold ring, the reading and the cast line are the
## game's. The strokes come from one seed in order, none is left out: the corner line says what the hand meant, the cast
## line what the game read, and the log both. Then the foe draws two (practice: his spell's name stands by his glyph).
## Render: --write-movie, --fixed-fps 30.

const Kit := preload("res://tests/duel_c_kit.gd")
const HumanHand := preload("res://tests/casting/human_hand.gd")
const LEVEL := 1.0
const SEED := 71
const MINE := [["M", "beam"], ["M", "bolt"], ["wave", "early"], ["wave", "beam"], ["spiral", "bolt"], ["triangle", "beam"],
	["triangle", "bolt"]]   # ("early": a Ray's hold let go before the ring closes: a Bolt, and the ring breaks)
const HIS := [["M", "bolt"], ["C", "wall"]]
const NOUN := {"beam": "a Ray", "early": "a Ray, and lets go too early: a Bolt", "bolt": "a Bolt", "wall": "a Wall"}

var m: DuelMatch
var note: Label
var right := 0


func _ready() -> void:
	m = Kit.start(self, {"mode": "bot", "foe": "bot", "bot_tier": 1, "practice": true, "probe": true, "headless": false,
		"clear_lane": true, "round_s": 160.0, "final_test_at_s": 150.0, "seed": 7})
	get_viewport().scaling_3d_scale = 0.6   # (a software renderer on a shared machine; the HUD stays at full size)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	note = Label.new()
	note.position = Vector2(36, 28)
	note.add_theme_font_size_override("font_size", 26)
	note.add_theme_constant_override("outline_size", 6)
	note.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.09, 0.9))
	layer.add_child(note)
	_film()


func _film() -> void:
	if not await Kit.fight(self, m):
		printerr("FILM no fight")
		get_tree().quit(1)
		return
	m.bot.set_physics_process(false)
	for slot in 2:
		m.inputs[slot].frame_clock = true
		m.inputs[slot].human = false
	m.inputs[0].cam.yaw += 0.16   # (past him: the round goes on)
	await _wait(0.4)
	var hand = HumanHand.new(SEED)
	for spell: Array in MINE:
		await _cast(0, hand, spell[0], spell[1], "A shaky hand draws ")
	m.inputs[0].cam.yaw -= 0.16
	for spell: Array in HIS:
		await _cast(1, hand, spell[0], spell[1], "Practice: the foe draws ")
	note.text = ""
	await _wait(0.6)
	print("FILM done, %d of %d read as drawn" % [right, MINE.size() + HIS.size()])
	get_tree().quit()


func _wait(s: float) -> void:
	await Kit.steps(self, int(round(s * Engine.physics_ticks_per_second)))


func _cast(slot: int, hand, symbol: String, ending: String, who: String) -> void:
	var ci: CasterInput = m.inputs[slot]
	var cs: Caster = m.casters[slot]
	cs.pool.mana = Tuning.f("mana.max")
	note.text = who + String(NOUN[ending])
	var spec := {"symbol": symbol, "ending": ending, "level": LEVEL if slot == 0 else 0.5, "beam_cue": true}
	if ending == "early":
		ending = "bolt"
		spec.merge({"ending": "beam", "beam_cue": false, "dwell_s": Tuning.f("casting.beam_hold_s") * 0.8}, true)
	var s: Stroke = hand.draw(spec)
	ci.begin(ci.wand_hand())
	var origin := ci.pen
	var unit := ci.stroke.screen_height() / s.screen_height()
	var j := 1
	while ci.drawing and ci.stroke_time() < s.released_at:
		while j < s.size() and s.times[j] <= ci.stroke_time():
			ci.pen_to(origin + (s.points[j] - s.points[0]) * unit)
			j += 1
		await get_tree().physics_frame
	ci.release()
	var ev: CastEvent = cs.last_event if cs.last_event != null else (cs.charge.ev if cs.charge != null else null)
	var got: String = ev.spec.form if ev != null and ev.spec != null else "nothing"
	var glyph: RecognitionResult.Glyph = ev.result.glyphs[0] if ev != null and not ev.result.glyphs.is_empty() else null
	var ok := got == ending and glyph != null and glyph.symbol == symbol
	right += 1 if ok else 0
	print("FILM %s %s -> %s (%s, polarity %d) %s" % [symbol, ending, ev.name_local if ev != null else "-", glyph.symbol if glyph != null else "-",
		ev.spec.polarity if ev != null else -1, "ok" if ok else "MISREAD"])
	await _wait(0.55)
	if cs.charge != null:
		ci.press(ci.wand_hand())
		await _wait(0.9 if ending == "beam" else 0.05)
		ci.unpress(ci.wand_hand())
	await _wait(1.0 if slot == 0 else 1.6)
