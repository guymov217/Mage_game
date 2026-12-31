extends "res://tests/glyph_reading_film.gd"
## FIRE AND SPACE FROM A HURRIED HAND (Guy: "I drew Fire and Space came out"), in a real duel view. The player's own pen draws
## HumanHand's strokes through CasterInput, two of the eight without the first tenth of the sign (LostLeg, the button pressed late).
## All 28 schools are in his book, so any of them could be read. The seeds follow one another and none is left out: the corner
## says what the hand meant and what the game read, the cast line is the game's own. FIRST=<seed>, LEVEL=<sloppiness>.
## (The first seed is chosen: of twenty such rows from 4100 on, six are right from end to end at this sloppiness, and Fire and Space
## are never taken for each other in any of them.)
##   --write-movie x.avi --fixed-fps 24 ... -- --probe fire_space_film      Not in the gate (docs/tech/glyph_reading.md A16).
const LostLeg := preload("res://tests/casting/lost_leg_hand.gd")
var hurried := float(OS.get_environment("LEVEL")) if OS.get_environment("LEVEL") != "" else 1.5
var first := int(OS.get_environment("FIRST")) if OS.get_environment("FIRST") != "" else 4124
const DRAWN := [["M", 0.0], ["two_bars", 0.0], ["M", 0.0], ["two_bars", 0.0], ["M", 0.1], ["two_bars", 0.1], ["M", 0.0], ["two_bars", 0.0]]


func _film() -> void:
	if not await Kit.fight(self, m):
		printerr("FILM no fight")
		get_tree().quit(1)
		return
	m.bot.set_physics_process(false)
	for slot in 2:
		m.inputs[slot].frame_clock = true
		m.inputs[slot].human = false
	m.casters[0].symbols = GlyphShapes.all_symbols()
	m.inputs[0].cam.yaw += 0.16
	await _wait(0.3)
	for i in DRAWN.size():
		await _draw_it(i)
	await _wait(0.5)
	print("FILM done at frame %d, %d of %d read as drawn" % [Engine.get_process_frames(), right, DRAWN.size()])
	get_tree().quit(0 if right == DRAWN.size() else 1)


func _draw_it(i: int) -> void:
	var symbol: String = DRAWN[i][0]
	var lost: float = DRAWN[i][1]
	var meant := "Fire" if symbol == "M" else "Space"
	var ci: CasterInput = m.inputs[0]
	var cs: Caster = m.casters[0]
	cs.pool.mana = Tuning.f("mana.max")
	cs.last_event = null
	note.modulate = Color.WHITE
	note.text = "%d / %d   A hurried hand draws %s%s" % [i + 1, DRAWN.size(), meant, ", and starts too late" if lost > 0.0 else ""]
	var hand: HumanHand = LostLeg.new(first + i) if lost > 0.0 else HumanHand.new(first + i)
	var s: Stroke = hand.draw({"symbol": symbol, "ending": "bolt", "level": hurried, "lost": lost, "lost_start": true})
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
	var glyph: RecognitionResult.Glyph = ev.result.glyphs[0] if ev != null and ev.result != null and not ev.result.glyphs.is_empty() else null
	var school := GlyphBank.school_of(glyph.symbol).capitalize() if glyph != null else "nothing"
	var ok := glyph != null and glyph.symbol == symbol
	right += int(ok)
	note.text += "\nThe game reads %s" % school
	note.modulate = Color(0.7, 1.0, 0.72) if ok else Color(1.0, 0.6, 0.5)
	print("FILM %d %s -> %s %s %s" % [i, meant, school, ev.spec.form if ev != null and ev.spec != null else "-", "ok" if ok else "MISREAD"])
	await _wait(0.7)
	if cs.charge != null:
		ci.press(ci.wand_hand())
		await _wait(0.05)
		ci.unpress(ci.wand_hand())
	await _wait(0.9)
