extends "res://tests/glyph_reading_film.gd"
## FIRE AND SPACE FROM A HURRIED HAND (Guy: "I drew Fire and Space came out"), in a real duel view. The player's own pen draws
## HumanHand's strokes through CasterInput, two of the eight without the first tenth of the sign (LostLeg, the button pressed late).
## All 28 schools are in his book, so any of them could be read. The seeds follow one another and none is left out: the corner
## says what the hand meant and what the game read, the cast line is the game's own. FIRST=<seed>, LEVEL=<sloppiness>.
## Both wizards are on their feet: the foe is the bot, walking and dodging (he only never casts), and the spells are aimed at him.
## Every drawing also appears on the board at the right as the hand makes it, and stays there with what the game read under it.
## The row is not chosen: it is the first of the twenty rows (from FIRST on) that the last card counts, right and wrong.
##   --write-movie x.avi --fixed-fps 24 ... -- --probe fire_space_film      Not in the gate (docs/tech/glyph_reading.md A16).
const LostLeg := preload("res://tests/casting/lost_leg_hand.gd")
var hurried := float(OS.get_environment("LEVEL")) if OS.get_environment("LEVEL") != "" else 1.5
var first := int(OS.get_environment("FIRST")) if OS.get_environment("FIRST") != "" else 4100
const ROWS := 20
const DRAWN := [["M", 0.0], ["two_bars", 0.0], ["M", 0.0], ["two_bars", 0.0], ["M", 0.1], ["two_bars", 0.1], ["M", 0.0], ["two_bars", 0.0]]


const CELL := Vector2(176, 150)
const FIRE := Color(1.0, 0.62, 0.3)
const SPACE := Color(0.72, 0.6, 1.0)
var board: Control


## The board: two columns under the clean signs, four drawings down each.
func _board() -> void:
	board = Control.new()
	board.position = Vector2(get_viewport().get_visible_rect().size.x - CELL.x * 2.0 - 34.0, 28)
	note.get_parent().add_child(board)
	var back := ColorRect.new()
	back.color = Color(0.02, 0.025, 0.06, 0.72)
	back.position = Vector2(-14, -12)
	back.size = Vector2(CELL.x * 2.0 + 28.0, 104.0 + CELL.y * 4.0 + 24.0)
	board.add_child(back)
	for c in 2:
		_ink(GlyphShapes.build(["M", "two_bars"][c]), Rect2(CELL.x * c + 62.0, 4, 52, 46), [FIRE, SPACE][c], 4.0)
		_words(["Fire", "Space"][c], Vector2(CELL.x * c, 56), [FIRE, SPACE][c])


## A line that fits `box`, with its own proportions.
func _ink(pts: PackedVector2Array, box: Rect2, tint: Color, wide: float) -> Line2D:
	var l := Line2D.new()
	l.width = wide
	l.default_color = tint
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.antialiased = true
	l.points = _fit(pts, box)
	board.add_child(l)
	return l


func _fit(pts: PackedVector2Array, box: Rect2) -> PackedVector2Array:
	var b := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		b = b.expand(q)
	var k := minf(box.size.x / maxf(b.size.x, 1.0e-3), box.size.y / maxf(b.size.y, 1.0e-3))
	var out := PackedVector2Array()
	for q in pts:
		out.append(box.get_center() + (q - b.get_center()) * k)
	return out


func _words(text: String, at: Vector2, tint: Color) -> void:
	var l := Label.new()
	l.text = text
	l.position = at
	l.size = Vector2(CELL.x, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", tint)
	board.add_child(l)


## The strokes of all the rows, read as the Caster reads: [drawn, right, taken for the other of the two] of Fire and of Space.
func _count() -> Array:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(book)
	var out := [[0, 0, 0], [0, 0, 0]]
	for i in ROWS * DRAWN.size():
		var c := i % 2
		var g := rec.recognize(Stroke.from_net(_stroke(i).to_net(), Recognizer.READ_H), {"symbols": book}).subject()
		out[c][0] += 1
		out[c][1] += int(g != null and g.symbol == DRAWN[c][0])
		out[c][2] += int(g != null and g.symbol == DRAWN[1 - c][0])
	return out


func _stroke(i: int) -> Stroke:
	var row: Array = DRAWN[i % DRAWN.size()]
	var hand: HumanHand = LostLeg.new(first + i) if row[1] > 0.0 else HumanHand.new(first + i)
	return hand.draw({"symbol": row[0], "ending": "bolt", "level": hurried, "lost": row[1], "lost_start": true})


## Steps while the player walks to one side and keeps the foe in his sight.
func _live(s: float) -> void:
	for i in int(round(s * Engine.physics_ticks_per_second)):
		_aim()
		await get_tree().physics_frame


func _aim() -> void:
	var cam: MagisterCam = m.inputs[0].cam
	var to: Vector3 = m.inputs[1].wizard.f.torso.global_position - cam.global_position
	var off := Vector2(wrapf(atan2(to.x, to.z) - cam.yaw, -PI, PI), atan2(to.y, Vector2(to.x, to.z).length()) - cam.pitch)
	off *= 0.05
	cam.yaw += off.x
	cam.pitch += off.y


func _physics_process(_dt: float) -> void:
	if m != null and is_instance_valid(m.bot):
		m.bot._next_attack = INF


func _film() -> void:
	var sum := _count()
	print("FILM of %d rows: Fire %s, Space %s [drawn, right, taken for the other]" % [ROWS, sum[0], sum[1]])
	_board()
	if not await Kit.fight(self, m):
		printerr("FILM no fight")
		get_tree().quit(1)
		return
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.casters[0].symbols = GlyphShapes.all_symbols()
	await _live(0.3)
	for i in DRAWN.size():
		m.inputs[0].move_axis = Vector2.LEFT if i / 2 % 2 == 0 else Vector2.RIGHT
		await _draw_it(i)
	m.inputs[0].move_axis = Vector2.ZERO
	note.modulate = Color.WHITE
	note.text = "%d drawings like these, this row the first of them\nFire read right %d of %d,  Space %d of %d\nTaken for each other: %d" % [ROWS * DRAWN.size(),
		sum[0][1], sum[0][0], sum[1][1], sum[1][0], sum[0][2] + sum[1][2]]
	await _live(3.0)
	print("FILM done at frame %d, %d of %d read as drawn" % [Engine.get_process_frames(), right, DRAWN.size()])
	get_tree().quit()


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
	var s := _stroke(i)
	var at := Vector2(CELL.x * (i % 2), 104.0 + CELL.y * (i / 2))
	var whole := _fit(s.points, Rect2(at + Vector2(28, 6), CELL - Vector2(56, 48)))
	var line := _ink(s.points, Rect2(at, CELL), Color(0.95, 0.96, 1.0), 3.0)
	line.points = PackedVector2Array()
	ci.begin(ci.wand_hand())
	var origin := ci.pen
	var unit := ci.stroke.screen_height() / s.screen_height()
	var j := 1
	while ci.drawing and ci.stroke_time() < s.released_at:
		while j < s.size() and s.times[j] <= ci.stroke_time():
			ci.pen_to(origin + (s.points[j] - s.points[0]) * unit)
			j += 1
		line.points = whole.slice(0, j)
		_aim()
		await get_tree().physics_frame
	ci.release()
	var ev: CastEvent = cs.last_event if cs.last_event != null else (cs.charge.ev if cs.charge != null else null)
	var glyph: RecognitionResult.Glyph = ev.result.glyphs[0] if ev != null and ev.result != null and not ev.result.glyphs.is_empty() else null
	var school := GlyphBank.school_of(glyph.symbol).capitalize() if glyph != null else "nothing"
	var ok := glyph != null and glyph.symbol == symbol
	right += int(ok)
	note.text += "\nThe game reads %s" % school
	note.modulate = Color(0.7, 1.0, 0.72) if ok else Color(1.0, 0.6, 0.5)
	line.points = whole
	_words("read: " + school, at + Vector2(0, CELL.y - 38.0), Color(0.6, 1.0, 0.66) if ok else Color(1.0, 0.5, 0.42))
	print("FILM %d %s -> %s %s %s %s" % [i, meant, school, RecognitionResult.Quality.keys()[ev.result.quality] if ev != null else "-", ev.spec.form if ev != null and ev.spec != null else "-", "ok" if ok else "MISREAD"])
	await _live(0.45)
	if cs.charge != null:
		ci.press(ci.wand_hand())
		await _live(0.05)
		ci.unpress(ci.wand_hand())
	await _live(0.75)
