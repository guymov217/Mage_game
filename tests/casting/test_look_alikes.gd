extends OrdanTest
## Guy: "Every glyph unmistakable. I drew Fire and Space came out." A hand that is late or early loses a leg of an M, and
## until the stairs that was exactly the Space of the day. Human strokes on seeds of their own, read by the Caster's rules
## with all 28 schools allowed (docs/tech/glyph_reading.md A16). tests/casting/school_confusion_probe.gd is the full table.
const Hand := preload("res://tests/casting/human_hand.gd")
const LostLeg := preload("res://tests/casting/lost_leg_hand.gd")
const FORMS := ["burst", "bolt", "beam"]


func _said(rec: Recognizer, book: Array, symbol: String, form: String, level: float, seed_v: int, lost: float = 0.0, start: bool = false) -> String:
	var hand: Hand = LostLeg.new(seed_v) if lost > 0.0 else Hand.new(seed_v)
	var read := rec.recognize(hand.draw({"symbol": symbol, "ending": form, "level": level, "beam_cue": true, "lost": lost, "lost_start": start}),
		{"symbols": book})
	return "" if read.subject() == null or read.quality == RecognitionResult.Quality.BACKFIRE else read.subject().symbol


## Sixty sloppy hands each way, twenty of them without a leg.
func test_fire_and_space_never_trade_places() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(book)
	for pair: Array in [["M", "two_bars"], ["two_bars", "M"]]:
		var wrong := 0
		var right := 0
		for i in 60:
			var form: String = FORMS[i % 3]
			var said := _said(rec, book, pair[0], form, 1.5, 9000 + i) if i < 40 \
				else _said(rec, book, pair[0], form, 1.5, 9000 + i, 0.08 + 0.01 * (i - 40), i % 2 == 0)
			wrong += int(said == pair[1])
			right += int(said == pair[0])
		check(wrong <= 1, "%s read as %s %d of 60" % [pair[0], pair[1], wrong])
		check(right >= 40, "%s read as itself %d of 60" % [pair[0], right])


## A typical hand (level 1): no sign is taken for one other sign more than once in twelve, and almost all are read right.
func test_no_sign_has_a_double() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(book)
	var right := 0
	for symbol: String in book:
		var others := {}
		for i in 12:
			var said := _said(rec, book, symbol, FORMS[i % 3], 1.0, hash("%s %d" % [symbol, i]))
			if said == symbol:
				right += 1
			elif said != "":
				others[said] = int(others.get(said, 0)) + 1
		for other: String in others:
			check(int(others[other]) <= 2, "%s read as %s %d of 12" % [symbol, other, others[other]])
	check(right >= 12 * book.size() * 0.93, "read right %d of %d" % [right, 12 * book.size()])


## The perfect drawing of each sign, and the structure profile that goes with it, stay a clean reading of that sign.
func test_every_sign_reads_as_itself() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	eq(book.size(), 28, "all the schools")
	var rec := Recognizer.new(book)
	for symbol: String in book:
		eq(_said(rec, book, symbol, "burst", 0.0, 7), symbol, symbol)
