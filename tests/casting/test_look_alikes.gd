extends OrdanTest
## Guy: "Every glyph unmistakable. I drew Fire and Space came out." A hand that is late or early loses a leg of an M, and
## until the stairs that was exactly the Space of the day. Human strokes on seeds of their own, read by the Caster's rules
## with all 28 schools allowed (docs/tech/glyph_reading.md A16). tests/casting/school_confusion_probe.gd is the full table.
const Hand := preload("res://tests/casting/human_hand.gd")
const LostLeg := preload("res://tests/casting/lost_leg_hand.gd")
const OtherWay := preload("res://tests/casting/other_way.gd")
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


## An M without a leg is a stroke with a valley in it, and so is a Y. The Y goes back up the way it came down; the M does not.
func test_fire_without_a_leg_is_not_nature() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(book)
	var nature := 0
	var fire := 0
	var own := 0
	for i in 60:
		var said := _said(rec, book, "M", FORMS[i % 3], 1.5, 15000 + i, 0.08 + 0.02 * (i % 10), i % 2 == 0)
		nature += int(said == "Y")
		fire += int(said == "M")
		own += int(_said(rec, book, "Y", FORMS[i % 3], 1.5, 16000 + i) == "Y")
	check(nature <= 9, "Fire without a leg read as Nature %d of 60" % nature)
	check(fire >= 33, "and as itself %d of 60" % fire)
	check(own >= 50, "Nature read as itself %d of 60" % own)


## The steep seven of Animation and the wave of Water, from a hurried hand.
func test_a_hurried_seven_is_not_a_wave() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(book)
	var water := 0
	var seven := 0
	var wave := 0
	for i in 60:
		var said := _said(rec, book, "T", FORMS[i % 3], 1.5, 17000 + i)
		water += int(said == "wave")
		seven += int(said == "T")
		wave += int(_said(rec, book, "wave", FORMS[i % 3], 1.5, 18000 + i) == "wave")
	check(water <= 6, "Animation read as Water %d of 60" % water)
	check(seven >= 44, "Animation read as itself %d of 60" % seven)
	check(wave >= 52, "Water read as itself %d of 60" % wave)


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


## The head of the beast may be rounded back against the way the horn came, as the book draws it, or on the way the hand already
## moves, and from either horn. The finished sign looks the same, so all four are Beasts, whole casts, and only the horn the hand
## began with says which way round it was drawn.
func test_beasts_whichever_way_the_head_is_rounded() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(book)
	for flowing: bool in [false, true]:
		for left_handed: bool in [false, true]:
			var right := 0
			var clean := 0
			var way := 0
			var lost := 0
			for i in 45:
				var hand := Hand.new(4200 + i)
				if flowing:
					hand.synth = OtherWay.new(9300 + i)
				var read := rec.recognize(hand.draw({"symbol": "claws", "ending": FORMS[i % 3], "level": 1.0, "beam_cue": true, "mirror": left_handed}), {"symbols": book})
				lost += int(read.quality == RecognitionResult.Quality.BACKFIRE)
				if read.subject() == null or read.subject().symbol != "claws":
					continue
				right += 1
				clean += int(read.quality == RecognitionResult.Quality.CLEAN)
				way += int(read.subject().polarity == (RecognitionResult.Polarity.REVERSED if left_handed else RecognitionResult.Polarity.NORMAL))
			var what := "head %s, from the %s horn" % ["flowing" if flowing else "turned back", "right" if left_handed else "left"]
			check(right >= 42, "%s: Beasts %d of 45" % [what, right])
			check(clean >= 38, "%s: %d of 45 whole" % [what, clean])
			check(lost <= 1, "%s: %d backfired" % [what, lost])
			check(way == right, "%s: the way round %d of %d" % [what, way, right])
